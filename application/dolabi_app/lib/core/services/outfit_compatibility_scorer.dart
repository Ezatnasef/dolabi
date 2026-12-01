import 'dart:math' as math;

import '../../features/outfits/domain/recommendation_rules.dart';
import '../../shared/models/models.dart';

enum OutfitCompatibilityComponent {
  color,
  style,
  occasion,
  seasonWeather,
  pattern,
  personalization,
}

enum CompatibilityEvidenceStatus { available, unavailable, proxy }

class OutfitStructureException implements Exception {
  const OutfitStructureException(this.violations);

  final List<String> violations;

  @override
  String toString() => 'Invalid outfit structure: ${violations.join('; ')}';
}

class OutfitCompatibilityComponentResult {
  OutfitCompatibilityComponentResult({
    required this.component,
    required this.status,
    required this.weight,
    required this.score,
    required List<String> evidence,
    required List<String> missingDataNotes,
    required this.explanation,
  }) : evidence = List.unmodifiable(evidence),
       missingDataNotes = List.unmodifiable(missingDataNotes);

  final OutfitCompatibilityComponent component;
  final CompatibilityEvidenceStatus status;
  final double weight;
  final double? score;
  final List<String> evidence;
  final List<String> missingDataNotes;
  final String explanation;
}

class OutfitCompatibilityResult {
  OutfitCompatibilityResult({
    required this.score,
    required this.evidenceCoveragePercent,
    required Map<
      OutfitCompatibilityComponent,
      OutfitCompatibilityComponentResult
    >
    components,
    required this.scorerVersion,
  }) : components = Map.unmodifiable(components);

  final double? score;
  final double evidenceCoveragePercent;
  final Map<OutfitCompatibilityComponent, OutfitCompatibilityComponentResult>
  components;
  final String scorerVersion;

  bool get hasSufficientEvidence => score != null;
}

class OutfitCompatibilityScorer {
  const OutfitCompatibilityScorer();

  static const scorerVersion = 'compatibility_v1';

  // Provisional design weights; they are not empirically tuned.
  static const componentWeights = <OutfitCompatibilityComponent, double>{
    OutfitCompatibilityComponent.color: 22,
    OutfitCompatibilityComponent.style: 20,
    OutfitCompatibilityComponent.occasion: 14,
    OutfitCompatibilityComponent.seasonWeather: 16,
    OutfitCompatibilityComponent.pattern: 8,
    OutfitCompatibilityComponent.personalization: 10,
  };

  static const totalSemanticWeight = 90.0;

  static List<String> validateStructure(List<ClothingItem> items) {
    final violations = <String>[];
    if (items.isEmpty) return const ['An outfit must contain clothing items.'];

    final ids = <int>{};
    for (final item in items) {
      if (!ids.add(item.id)) {
        violations.add('Item IDs must be unique.');
        break;
      }
    }

    final categoryCounts = <ClothingCategory, int>{};
    for (final item in items) {
      categoryCounts.update(
        item.category,
        (count) => count + 1,
        ifAbsent: () => 1,
      );
    }
    if (categoryCounts.values.any((count) => count > 1)) {
      violations.add(
        'An outfit may contain at most one item per category slot.',
      );
    }

    final hasDress = categoryCounts.containsKey(ClothingCategory.dresses);
    final hasTop = categoryCounts.containsKey(ClothingCategory.tops);
    final hasBottom = categoryCounts.containsKey(ClothingCategory.bottoms);
    if (hasDress && (hasTop || hasBottom)) {
      violations.add('A dress cannot be combined with a top or bottom base.');
    } else if (!hasDress && !(hasTop && hasBottom)) {
      violations.add(
        'The outfit needs either a dress or both a top and bottom.',
      );
    }

    return List.unmodifiable(violations);
  }

  OutfitCompatibilityResult score({
    required List<ClothingItem> items,
    List<String> stylePreferences = const [],
    WeatherInfo? weather,
    Season? season,
    Occasion? occasion,
    bool weatherIsCurrent = false,
  }) {
    if (weather != null && season != null) {
      throw ArgumentError(
        'Provide either weather or season context, not both.',
      );
    }
    if (weatherIsCurrent && weather == null) {
      throw ArgumentError('weatherIsCurrent requires a weather context.');
    }
    final violations = validateStructure(items);
    if (violations.isNotEmpty) {
      throw OutfitStructureException(violations);
    }

    final orderedItems = [...items]
      ..sort((left, right) => left.id.compareTo(right.id));
    final results =
        <OutfitCompatibilityComponent, OutfitCompatibilityComponentResult>{
          OutfitCompatibilityComponent.color: _scoreColor(orderedItems),
          OutfitCompatibilityComponent.style: _scoreStyle(orderedItems),
          OutfitCompatibilityComponent.occasion: _unavailable(
            OutfitCompatibilityComponent.occasion,
            occasion == null
                ? 'No occasion context was provided.'
                : 'No item-level occasion metadata is available for ${occasion.name}.',
            'Occasion suitability is unavailable without item-level occasion data.',
          ),
          OutfitCompatibilityComponent.seasonWeather: _scoreSeason(
            orderedItems,
            season: season,
            weather: weather,
            weatherIsCurrent: weatherIsCurrent,
          ),
          OutfitCompatibilityComponent.pattern: _unavailable(
            OutfitCompatibilityComponent.pattern,
            'Pattern metadata is not collected.',
            'Pattern compatibility is unavailable because pattern metadata is not collected.',
          ),
          OutfitCompatibilityComponent.personalization: _scorePersonalization(
            orderedItems,
            stylePreferences,
          ),
        };

    var availableWeight = 0.0;
    var weightedScore = 0.0;
    for (final result in results.values) {
      if (result.score == null) continue;
      availableWeight += result.weight;
      weightedScore += result.weight * result.score!;
    }

    return OutfitCompatibilityResult(
      score: availableWeight == 0 ? null : weightedScore / availableWeight,
      evidenceCoveragePercent: availableWeight / totalSemanticWeight * 100,
      components: results,
      scorerVersion: scorerVersion,
    );
  }

  OutfitCompatibilityComponentResult _scoreColor(List<ClothingItem> items) {
    final colors = items
        .map((item) => _rgbFromColorValue(item.colorValue))
        .toList();
    final validPairScores = <double>[];
    final pairEvidence = <String>[];
    for (var left = 0; left < items.length; left++) {
      for (var right = left + 1; right < items.length; right++) {
        final leftColor = colors[left];
        final rightColor = colors[right];
        if (leftColor == null || rightColor == null) continue;
        final distance = _deltaE76(_toLab(leftColor), _toLab(rightColor));
        // A deliberately simple heuristic: closer Lab colors score higher,
        // with large distances clipped at 100. This is not a fashion rule.
        final pairScore = (100 - distance.clamp(0, 100)).toDouble();
        validPairScores.add(pairScore);
        pairEvidence.add(
          'Items ${items[left].id} and ${items[right].id}: CIE76 distance '
          '${distance.toStringAsFixed(1)}, heuristic score '
          '${pairScore.toStringAsFixed(1)}.',
        );
      }
    }
    final possiblePairs = items.length * (items.length - 1) ~/ 2;
    if (validPairScores.isEmpty) {
      return _unavailable(
        OutfitCompatibilityComponent.color,
        'Not enough valid color values to compare an item pair.',
        'Color compatibility is unavailable because valid colors were not provided for enough items.',
      );
    }
    final score =
        validPairScores.reduce((sum, value) => sum + value) /
        validPairScores.length;
    final skippedPairs = possiblePairs - validPairScores.length;
    return _available(
      OutfitCompatibilityComponent.color,
      score,
      [
        'Compared ${_pairCount(validPairScores.length)} using average pairwise CIE76 Lab distance.',
        'colorValue is interpreted as 24-bit RGB or opaque 32-bit ARGB.',
        ...pairEvidence,
      ],
      [
        if (skippedPairs > 0)
          '$skippedPairs item pairs were omitted because at least one colorValue was invalid.',
        'Only one stored colorValue per item is available; secondary colors are not evaluated.',
        'Color distance is a heuristic; similarity is not universally preferred in fashion.',
      ],
      'The score averages valid pairwise color-distance heuristics.',
    );
  }

  OutfitCompatibilityComponentResult _scoreStyle(List<ClothingItem> items) {
    final usable = <(ClothingItem, Set<String>)>[];
    for (final item in items) {
      final tags = _normalizedTags(item.styles);
      if (tags.isNotEmpty) usable.add((item, tags));
    }

    final pairScores = <double>[];
    final pairEvidence = <String>[];
    final sharedTags = <String>{};
    for (var left = 0; left < usable.length; left++) {
      for (var right = left + 1; right < usable.length; right++) {
        final leftTags = usable[left].$2;
        final rightTags = usable[right].$2;
        final intersection = leftTags.intersection(rightTags);
        final union = leftTags.union(rightTags);
        final pairScore = intersection.length / union.length * 100;
        pairScores.add(pairScore);
        sharedTags.addAll(intersection);
        final shared = intersection.toList()..sort();
        pairEvidence.add(
          'Items ${usable[left].$1.id} and ${usable[right].$1.id}: '
          'shared tags [${shared.join(', ')}], Jaccard '
          '${pairScore.toStringAsFixed(1)}.',
        );
      }
    }
    if (pairScores.isEmpty) {
      return _unavailable(
        OutfitCompatibilityComponent.style,
        'At least two items with non-empty style tags are required for comparison.',
        'Style consistency is unavailable because there are not enough usable item style tags.',
      );
    }

    final score =
        pairScores.reduce((sum, value) => sum + value) / pairScores.length;
    final missingItems = items.length - usable.length;
    final shared = sharedTags.toList()..sort();
    return _available(
      OutfitCompatibilityComponent.style,
      score,
      [
        'Averaged pairwise Jaccard overlap across ${_pairCount(pairScores.length)}.',
        if (shared.isNotEmpty)
          'Shared style tags in compared pairs: ${shared.join(', ')}.'
        else
          'No style tags overlap between the compared item pairs.',
        ...pairEvidence,
      ],
      [
        if (missingItems > 0)
          '$missingItems items had no usable style tags and were excluded.',
        'Style-tag overlap is a coarse heuristic; disjoint tags are not a hard incompatibility.',
      ],
      shared.isEmpty
          ? 'No selected style tags overlapped in the compared pairs.'
          : 'Some compared item pairs share the listed style tags.',
    );
  }

  OutfitCompatibilityComponentResult _scoreSeason(
    List<ClothingItem> items, {
    required Season? season,
    required WeatherInfo? weather,
    required bool weatherIsCurrent,
  }) {
    if (season == null && (weather == null || !weatherIsCurrent)) {
      return _unavailable(
        OutfitCompatibilityComponent.seasonWeather,
        weather == null ? 'No season or weather context was provided.' : 'Weather freshness was not confirmed; WeatherInfo has no timestamp.',
        'Season suitability is unavailable without a season context confirmed as current.',
      );
    }

    final targetSeasons = season != null
        ? {season}
        : RecommendationRules.seasonsFor(weather!);
    final knownItems = items.where((item) => item.seasons.isNotEmpty).toList();
    if (knownItems.isEmpty) {
      return _unavailable(
        OutfitCompatibilityComponent.seasonWeather,
        'No outfit items have season tags.',
        'Season suitability is unavailable because item season tags are missing.',
      );
    }

    final matchingItems = knownItems
        .where((item) => item.seasons.any(targetSeasons.contains))
        .length;
    final score = matchingItems / knownItems.length * 100;
    final targetNames = targetSeasons.map((value) => value.name).toList()
      ..sort();
    return _available(
      OutfitCompatibilityComponent.seasonWeather,
      score,
      [
        'Season tags matched for $matchingItems of ${knownItems.length} tagged items.',
        if (season != null)
          'Compared with the explicit ${season.name} season.'
        else
          'Used RecommendationRules.seasonsFor from current feelsLike weather context.',
        for (final item in knownItems)
          'Item ${item.id}: season tags [${(item.seasons.map((value) => value.name).toList()..sort()).join(', ')}], '
              '${item.seasons.any(targetSeasons.contains) ? 'matches' : 'does not match'} '
              '[${targetNames.join(', ')}].',
      ],
      [
        if (knownItems.length < items.length)
          '${items.length - knownItems.length} items had no season tags and were excluded.',
        if (weather != null) 'WeatherInfo freshness is caller-attested; this model has no timestamp.',
        if (weather != null) 'No item-level insulation, rainproofing, or wind-protection evidence was used.',
      ],
      weather == null
          ? 'The available item season tags were compared with the explicit season.'
          : 'The available item season tags were compared with a weather-derived season proxy.',
      status: weather == null
          ? CompatibilityEvidenceStatus.available
          : CompatibilityEvidenceStatus.proxy,
    );
  }

  OutfitCompatibilityComponentResult _scorePersonalization(
    List<ClothingItem> items,
    List<String> stylePreferences,
  ) {
    final preferences = _normalizedTags(stylePreferences);
    if (preferences.isEmpty) {
      return _unavailable(
        OutfitCompatibilityComponent.personalization,
        'No profile style preferences were provided.',
        'Personalization is unavailable because no profile style preferences were provided.',
      );
    }

    final itemScores = <double>[];
    for (final item in items) {
      final tags = _normalizedTags(item.styles);
      if (tags.isEmpty) continue;
      final union = tags.union(preferences);
      final intersection = tags.intersection(preferences);
      itemScores.add(intersection.length / union.length * 100);
    }
    if (itemScores.isEmpty) {
      return _unavailable(
        OutfitCompatibilityComponent.personalization,
        'No outfit items have usable style tags to compare with profile preferences.',
        'Personalization is unavailable because item style tags are missing.',
      );
    }

    final score =
        itemScores.reduce((sum, value) => sum + value) / itemScores.length;
    final omittedItems = items.length - itemScores.length;
    final itemEvidence = <String>[];
    for (final item in items) {
      final tags = _normalizedTags(item.styles);
      if (tags.isEmpty) continue;
      final matches = tags.intersection(preferences).toList()..sort();
      final itemScore = matches.length / tags.union(preferences).length * 100;
      itemEvidence.add(
        'Item ${item.id}: matching tags [${matches.join(', ')}], '
        'Jaccard ${itemScore.toStringAsFixed(1)}.',
      );
    }
    return _available(
      OutfitCompatibilityComponent.personalization,
      score,
      [
        'Averaged per-item Jaccard overlap with profile style preferences.',
        'Profile preferences: ${(preferences.toList()..sort()).join(', ')}.',
        ...itemEvidence,
      ],
      [
        if (omittedItems > 0)
          '$omittedItems items had no usable style tags and were excluded.',
        'Favorites and wear history are not used as compatibility evidence.',
      ],
      'The available item style tags were compared with the selected profile preferences.',
    );
  }

  OutfitCompatibilityComponentResult _available(
    OutfitCompatibilityComponent component,
    double score,
    List<String> evidence,
    List<String> missingDataNotes,
    String explanation, {
    CompatibilityEvidenceStatus status = CompatibilityEvidenceStatus.available,
  }) => OutfitCompatibilityComponentResult(
    component: component,
    status: status,
    weight: componentWeights[component]!,
    score: score.clamp(0, 100).toDouble(),
    evidence: evidence,
    missingDataNotes: missingDataNotes,
    explanation: explanation,
  );

  OutfitCompatibilityComponentResult _unavailable(
    OutfitCompatibilityComponent component,
    String missingDataNote,
    String explanation,
  ) => OutfitCompatibilityComponentResult(
    component: component,
    status: CompatibilityEvidenceStatus.unavailable,
    weight: componentWeights[component]!,
    score: null,
    evidence: const [],
    missingDataNotes: [missingDataNote],
    explanation: explanation,
  );

  static Set<String> _normalizedTags(Iterable<String> tags) => tags
      .map((tag) => tag.trim().toLowerCase())
      .where((tag) => tag.isNotEmpty)
      .toSet();

  static String _pairCount(int count) =>
      count == 1 ? '1 item pair' : '$count item pairs';

  static _Rgb? _rgbFromColorValue(int value) {
    if (value >= 0 && value <= 0x00ffffff) {
      return _Rgb(
        red: (value >> 16) & 0xff,
        green: (value >> 8) & 0xff,
        blue: value & 0xff,
      );
    }
    if (value >= 0xff000000 && value <= 0xffffffff) {
      return _Rgb(
        red: (value >> 16) & 0xff,
        green: (value >> 8) & 0xff,
        blue: value & 0xff,
      );
    }
    return null;
  }

  static _Lab _toLab(_Rgb color) {
    double linearize(int channel) {
      final value = channel / 255;
      return value <= 0.04045
          ? value / 12.92
          : math.pow((value + 0.055) / 1.055, 2.4).toDouble();
    }

    final red = linearize(color.red);
    final green = linearize(color.green);
    final blue = linearize(color.blue);
    final x = (red * 0.4124 + green * 0.3576 + blue * 0.1805) * 100 / 95.047;
    final y = (red * 0.2126 + green * 0.7152 + blue * 0.0722) * 100 / 100;
    final z = (red * 0.0193 + green * 0.1192 + blue * 0.9505) * 100 / 108.883;

    double pivot(double value) => value > 0.008856
        ? math.pow(value, 1 / 3).toDouble()
        : 7.787 * value + 16 / 116;

    final fx = pivot(x);
    final fy = pivot(y);
    final fz = pivot(z);
    return _Lab(
      lightness: 116 * fy - 16,
      a: 500 * (fx - fy),
      b: 200 * (fy - fz),
    );
  }

  static double _deltaE76(_Lab left, _Lab right) {
    final lightness = left.lightness - right.lightness;
    final a = left.a - right.a;
    final b = left.b - right.b;
    return math.sqrt(lightness * lightness + a * a + b * b);
  }
}

class _Rgb {
  const _Rgb({required this.red, required this.green, required this.blue});

  final int red;
  final int green;
  final int blue;
}

class _Lab {
  const _Lab({required this.lightness, required this.a, required this.b});

  final double lightness;
  final double a;
  final double b;
}
