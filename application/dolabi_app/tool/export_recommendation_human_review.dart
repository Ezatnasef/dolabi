import 'dart:convert';
import 'dart:io';

import 'package:dolabi/core/services/outfit_candidate_generator.dart';
import 'package:dolabi/core/services/outfit_compatibility_scorer.dart';
import 'package:dolabi/core/services/outfit_recommender.dart';
import 'package:dolabi/core/services/recommendation_history_service.dart';
import 'package:dolabi/shared/models/models.dart';

const _columns = [
  'scenario_id',
  'scenario_name',
  'engine',
  'rank',
  'candidate_id',
  'candidate_item_ids',
  'candidate_items',
  'user_context',
  'weather_context',
  'occasion',
  'wardrobe_fixture',
  'explanation',
  'compatibility_score',
  'eligibility',
  'repeated',
  'validity_violations',
  'human_relevance_0_3',
  'human_notes',
];

Future<void> main(List<String> arguments) async {
  final output = File(
    arguments.isEmpty
        ? '../DOLABI_RECOMMENDATION_HUMAN_REVIEW.csv'
        : arguments.first,
  );
  final scenarios = _scenarios();
  final rows = <List<String>>[_columns];
  final candidateGenerator = OutfitCandidateGenerator();

  for (final scenario in scenarios) {
    final wardrobeFixture = jsonEncode(
      scenario.items.map(_itemFixture).toList(growable: false),
    );
    final weatherContext = scenario.weather == null
        ? 'unavailable'
        : jsonEncode({
            'temperature_c': scenario.weather!.temperature,
            'feels_like_c': scenario.weather!.feelsLike,
            'condition': scenario.weather!.condition,
            'wind_speed_kmh': scenario.weather!.windSpeed,
          });
    final userContext =
        'styles=${scenario.stylePreferences.join('|')};'
        'location=${scenario.context.location?.name ?? 'none'};'
        'environment=${scenario.context.environment.name};'
        'history_signatures=${scenario.previouslyShownSignatures.join('|')}';

    final legacyResults =
        await RuleBasedOutfitRecommender(
          history: _ScenarioHistory(scenario.previouslyShownSignatures),
        ).recommend(
          items: scenario.items,
          weather: scenario.weather,
          occasion: scenario.occasion,
          stylePreferences: scenario.stylePreferences,
          context: scenario.context,
        );
    _appendLegacyRows(
      rows,
      scenario: scenario,
      results: legacyResults,
      userContext: userContext,
      weatherContext: weatherContext,
      wardrobeFixture: wardrobeFixture,
    );

    final generated = candidateGenerator.generate(
      items: scenario.items,
      stylePreferences: scenario.stylePreferences,
      weather: scenario.weather,
      occasion: scenario.occasion,
      weatherIsCurrent: scenario.weather != null,
      previouslyShownSignatures: scenario.previouslyShownSignatures,
    );
    _appendCandidateRows(
      rows,
      scenario: scenario,
      candidates: generated.eligibleCandidates,
      userContext: userContext,
      weatherContext: weatherContext,
      wardrobeFixture: wardrobeFixture,
    );
  }

  await output.parent.create(recursive: true);
  await output.writeAsString(
    '${rows.map((row) => row.map(_csv).join(',')).join('\r\n')}\r\n',
    encoding: utf8,
  );
  stdout.writeln(
    'Wrote ${rows.length - 1} review rows across ${scenarios.length} scenarios to ${output.path}.',
  );
}

void _appendLegacyRows(
  List<List<String>> rows, {
  required _Scenario scenario,
  required List<Outfit> results,
  required String userContext,
  required String weatherContext,
  required String wardrobeFixture,
}) {
  if (results.isEmpty) {
    rows.add(
      _row(
        scenario: scenario,
        engine: 'production_rule_based',
        rank: '',
        candidateId: '',
        itemIds: const [],
        items: scenario.items,
        userContext: userContext,
        weatherContext: weatherContext,
        wardrobeFixture: wardrobeFixture,
        explanation: '',
        compatibilityScore: '',
        eligibility: 'no_candidate_returned',
        repeated: false,
        violations: const [],
      ),
    );
    return;
  }

  for (var index = 0; index < results.length; index++) {
    final outfit = results[index];
    final selected = _itemsForIds(scenario.items, outfit.itemIds);
    final violations = OutfitCompatibilityScorer.validateStructure(selected);
    rows.add(
      _row(
        scenario: scenario,
        engine: 'production_rule_based',
        rank: '${index + 1}',
        candidateId:
            '${scenario.id}_production_${RecommendationHistoryService.signatureFor(outfit.itemIds)}',
        itemIds: outfit.itemIds,
        items: selected,
        userContext: userContext,
        weatherContext: weatherContext,
        wardrobeFixture: wardrobeFixture,
        explanation: outfit.reason.isEmpty
            ? 'No localized weather reason was generated.'
            : 'Legacy reason key: ${outfit.reason}.',
        compatibilityScore: '',
        eligibility: 'structurally_valid',
        repeated: scenario.previouslyShownSignatures.contains(
          RecommendationHistoryService.signatureFor(outfit.itemIds),
        ),
        violations: violations,
      ),
    );
  }
}

void _appendCandidateRows(
  List<List<String>> rows, {
  required _Scenario scenario,
  required List<OutfitCandidate> candidates,
  required String userContext,
  required String weatherContext,
  required String wardrobeFixture,
}) {
  if (candidates.isEmpty) {
    rows.add(
      _row(
        scenario: scenario,
        engine: 'experimental_candidate_generator',
        rank: '',
        candidateId: '',
        itemIds: const [],
        items: scenario.items,
        userContext: userContext,
        weatherContext: weatherContext,
        wardrobeFixture: wardrobeFixture,
        explanation:
            'No candidate met the current evidence eligibility policy.',
        compatibilityScore: '',
        eligibility: 'no_eligible_candidate',
        repeated: false,
        violations: const [],
      ),
    );
    return;
  }

  for (var index = 0; index < candidates.length && index < 3; index++) {
    final candidate = candidates[index];
    final explanations = candidate.compatibility.components.values
        .where(
          (component) =>
              component.status == CompatibilityEvidenceStatus.available,
        )
        .map(
          (component) =>
              '${component.component.name}: ${component.explanation}',
        )
        .toList(growable: false);
    rows.add(
      _row(
        scenario: scenario,
        engine: 'experimental_candidate_generator',
        rank: '${index + 1}',
        candidateId: '${scenario.id}_experimental_${candidate.signature}',
        itemIds: candidate.itemIds,
        items: candidate.items,
        userContext: userContext,
        weatherContext: weatherContext,
        wardrobeFixture: wardrobeFixture,
        explanation: explanations.join(' '),
        compatibilityScore:
            candidate.compatibility.score?.toStringAsFixed(3) ?? '',
        eligibility: candidate.eligibility.reason,
        repeated: scenario.previouslyShownSignatures.contains(
          candidate.signature,
        ),
        violations: OutfitCompatibilityScorer.validateStructure(
          candidate.items,
        ),
      ),
    );
  }
}

List<String> _row({
  required _Scenario scenario,
  required String engine,
  required String rank,
  required String candidateId,
  required List<int> itemIds,
  required List<ClothingItem> items,
  required String userContext,
  required String weatherContext,
  required String wardrobeFixture,
  required String explanation,
  required String compatibilityScore,
  required String eligibility,
  required bool repeated,
  required List<String> violations,
}) => [
  scenario.id,
  scenario.name,
  engine,
  rank,
  candidateId,
  jsonEncode(itemIds),
  jsonEncode(items.map(_itemFixture).toList(growable: false)),
  userContext,
  weatherContext,
  scenario.occasion.name,
  wardrobeFixture,
  explanation,
  compatibilityScore,
  eligibility,
  repeated.toString(),
  jsonEncode(violations),
  '',
  '',
];

Map<String, Object?> _itemFixture(ClothingItem item) => {
  'id': item.id,
  'name': item.name,
  'category': item.category.name,
  'seasons': item.seasons.map((value) => value.name).toList(),
  'styles': item.styles,
  'favorite': item.isFavorite,
  'wear_count': item.timesWorn,
  'in_laundry': item.inLaundry,
};

List<ClothingItem> _itemsForIds(List<ClothingItem> items, List<int> ids) =>
    items.where((item) => ids.contains(item.id)).toList(growable: false);

String _csv(String value) {
  final escaped = value.replaceAll('"', '""');
  return '"$escaped"';
}

List<_Scenario> _scenarios() {
  final hot = _weather(temperature: 34, feelsLike: 36, condition: 'Sunny');
  final cold = _weather(
    temperature: 4,
    feelsLike: 2,
    condition: 'Cloudy',
    windSpeed: 12,
  );
  final windy = _weather(
    temperature: 24,
    feelsLike: 23,
    condition: 'Cloudy',
    windSpeed: 34,
  );
  final rainy = _weather(
    temperature: 12,
    feelsLike: 11,
    condition: 'Rain',
    windSpeed: 8,
  );
  final mild = _weather(temperature: 21, feelsLike: 21, condition: 'Cloudy');

  return [
    _Scenario(
      id: 'hot_casual_day',
      name: 'Hot casual day',
      occasion: Occasion.casual,
      weather: hot,
      items: [
        _item(1, ClothingCategory.tops, style: 'light'),
        _item(2, ClothingCategory.bottoms, style: 'casual'),
        _item(3, ClothingCategory.shoes, style: 'casual'),
        _item(4, ClothingCategory.outerwear, style: 'layered'),
      ],
    ),
    _Scenario(
      id: 'cold_business_day',
      name: 'Cold business day',
      occasion: Occasion.business,
      weather: cold,
      stylePreferences: const ['formal', 'smart'],
      items: [
        _item(1, ClothingCategory.tops, style: 'formal', season: Season.winter),
        _item(
          2,
          ClothingCategory.bottoms,
          style: 'smart',
          season: Season.winter,
        ),
        _item(
          3,
          ClothingCategory.shoes,
          style: 'formal',
          season: Season.winter,
        ),
        _item(
          4,
          ClothingCategory.outerwear,
          style: 'layered',
          season: Season.winter,
        ),
      ],
    ),
    _Scenario(
      id: 'moderate_strong_wind',
      name: 'Moderate weather with strong wind',
      occasion: Occasion.casual,
      weather: windy,
      items: [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.bottoms),
        _item(3, ClothingCategory.shoes),
        _item(4, ClothingCategory.outerwear, style: 'layered'),
      ],
    ),
    _Scenario(
      id: 'rainy_university_day',
      name: 'Rainy university day',
      occasion: Occasion.university,
      weather: rainy,
      items: [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.bottoms),
        _item(3, ClothingCategory.shoes),
        _item(4, ClothingCategory.outerwear, style: 'practical'),
        _item(5, ClothingCategory.accessories, inLaundry: true),
      ],
    ),
    _Scenario(
      id: 'indoor_wedding',
      name: 'Indoor wedding',
      occasion: Occasion.wedding,
      weather: mild,
      stylePreferences: const ['formal', 'smart'],
      context: const RecommendationContext(
        location: RecommendationLocation.weddingHall,
        environment: OutfitEnvironment.indoor,
      ),
      items: [
        _item(1, ClothingCategory.dresses, style: 'formal'),
        _item(2, ClothingCategory.tops, style: 'formal'),
        _item(3, ClothingCategory.bottoms, style: 'formal'),
        _item(4, ClothingCategory.shoes, style: 'smart'),
      ],
    ),
    _Scenario(
      id: 'no_weather_data',
      name: 'Weather data unavailable',
      occasion: Occasion.travel,
      weather: null,
      items: [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.bottoms),
        _item(3, ClothingCategory.shoes),
      ],
    ),
    _Scenario(
      id: 'limited_wardrobe',
      name: 'Limited wardrobe',
      occasion: Occasion.casual,
      weather: mild,
      items: [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.bottoms),
      ],
    ),
    _Scenario(
      id: 'large_wardrobe',
      name: 'Large wardrobe',
      occasion: Occasion.university,
      weather: mild,
      items: [
        for (var id = 1; id <= 5; id++)
          _item(
            id,
            ClothingCategory.tops,
            style: id.isEven ? 'smart' : 'casual',
          ),
        for (var id = 6; id <= 10; id++)
          _item(
            id,
            ClothingCategory.bottoms,
            style: id.isEven ? 'smart' : 'casual',
          ),
        for (var id = 11; id <= 13; id++) _item(id, ClothingCategory.shoes),
        _item(14, ClothingCategory.outerwear, style: 'layered'),
      ],
    ),
    _Scenario(
      id: 'laundry_heavy_wardrobe',
      name: 'Laundry-heavy wardrobe',
      occasion: Occasion.casual,
      weather: mild,
      items: [
        _item(1, ClothingCategory.tops, inLaundry: true),
        _item(2, ClothingCategory.tops),
        _item(3, ClothingCategory.bottoms, inLaundry: true),
        _item(4, ClothingCategory.bottoms),
        _item(5, ClothingCategory.shoes, inLaundry: true),
        _item(6, ClothingCategory.outerwear, inLaundry: true),
      ],
    ),
    _Scenario(
      id: 'favorite_heavy_wardrobe',
      name: 'Favorite-heavy wardrobe',
      occasion: Occasion.casual,
      weather: mild,
      items: [
        _item(1, ClothingCategory.tops, favorite: true, worn: 8),
        _item(2, ClothingCategory.tops, worn: 0),
        _item(3, ClothingCategory.bottoms, favorite: true, worn: 6),
        _item(4, ClothingCategory.bottoms, worn: 0),
        _item(5, ClothingCategory.shoes, favorite: true),
      ],
    ),
    _Scenario(
      id: 'repeated_recommendation_history',
      name: 'Previously shown outfit in history',
      occasion: Occasion.casual,
      weather: mild,
      previouslyShownSignatures: const {'1,3'},
      items: [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.tops),
        _item(3, ClothingCategory.bottoms),
        _item(4, ClothingCategory.bottoms),
      ],
    ),
  ];
}

WeatherInfo _weather({
  required double temperature,
  required double feelsLike,
  required String condition,
  double windSpeed = 5,
}) => WeatherInfo(
  city: 'fixture',
  temperature: temperature,
  feelsLike: feelsLike,
  condition: condition,
  windSpeed: windSpeed,
  forecast: const [],
);

ClothingItem _item(
  int id,
  ClothingCategory category, {
  String style = 'casual',
  Season season = Season.spring,
  bool favorite = false,
  int worn = 0,
  bool inLaundry = false,
}) => ClothingItem(
  id: id,
  name: '${category.name}_$id',
  category: category,
  color: 'fixture_color_$id',
  colorValue: switch (id % 4) {
    0 => 0xffece6d8,
    1 => 0xff20242c,
    2 => 0xff657d9d,
    _ => 0xffb7c8b1,
  },
  seasons: [season],
  styles: [style],
  material: 'fixture-only',
  createdAt: DateTime.utc(2026, 1, 1),
  isFavorite: favorite,
  timesWorn: worn,
  inLaundry: inLaundry,
);

class _Scenario {
  const _Scenario({
    required this.id,
    required this.name,
    required this.occasion,
    required this.weather,
    required this.items,
    this.stylePreferences = const ['casual'],
    this.context = const RecommendationContext(),
    this.previouslyShownSignatures = const {},
  });

  final String id;
  final String name;
  final Occasion occasion;
  final WeatherInfo? weather;
  final List<ClothingItem> items;
  final List<String> stylePreferences;
  final RecommendationContext context;
  final Set<String> previouslyShownSignatures;
}

class _ScenarioHistory implements RecommendationHistoryService {
  const _ScenarioHistory(this.avoidedSignatures);

  final Set<String> avoidedSignatures;

  @override
  bool shouldAvoid(
    String signature, {
    Duration window = const Duration(days: 3),
  }) => avoidedSignatures.contains(signature);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
