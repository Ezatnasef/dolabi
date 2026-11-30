import 'package:dolabi/core/services/outfit_recommender.dart';
import 'package:dolabi/features/outfits/domain/recommendation_rules.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const warm = WeatherInfo(
    city: 'Cairo',
    temperature: 30,
    feelsLike: 32,
    condition: 'Sunny',
    windSpeed: 4,
    forecast: [],
  );
  const coldRain = WeatherInfo(
    city: 'London',
    temperature: 10,
    feelsLike: 12,
    condition: 'Rain showers',
    windSpeed: 24,
    forecast: [],
  );

  test('weather rules identify warmth and rain', () {
    expect(RecommendationRules.isHotWeather(warm), isTrue);
    expect(RecommendationRules.needsWarmLayers(coldRain), isTrue);
    expect(RecommendationRules.isRainy(coldRain), isTrue);
  });

  test('occasion rules prefer the appropriate style family', () {
    expect(RecommendationRules.stylesFor(Occasion.work), contains('smart'));
    expect(
      RecommendationRules.stylesFor(Occasion.university),
      contains('streetwear'),
    );
    expect(RecommendationRules.stylesFor(Occasion.wedding), contains('formal'));
    expect(RecommendationRules.stylesFor(Occasion.prayer), contains('modest'));
    expect(RecommendationRules.stylesFor(Occasion.sport), contains('sporty'));
  });

  test('weather styles identify rain, wind, and heat', () {
    expect(
      RecommendationRules.weatherStylesFor(coldRain),
      contains('practical'),
    );
    expect(
      RecommendationRules.weatherStylesFor(
        const WeatherInfo(
          city: 'Alexandria',
          temperature: 24,
          feelsLike: 22,
          condition: 'Cloudy',
          windSpeed: 30,
          forecast: [],
        ),
      ),
      contains('layered'),
    );
    expect(RecommendationRules.weatherStylesFor(warm), contains('light'));
  });

  test(
    'strong wind recommends outerwear in otherwise moderate weather',
    () async {
      const windy = WeatherInfo(
        city: 'Alexandria',
        temperature: 24,
        feelsLike: 23,
        condition: 'Cloudy',
        windSpeed: 30,
        forecast: [],
      );
      final suggestions = await RuleBasedOutfitRecommender().recommend(
        items: [
          _item(1, ClothingCategory.tops),
          _item(2, ClothingCategory.bottoms),
          _item(3, ClothingCategory.outerwear),
        ],
        weather: windy,
        occasion: Occasion.casual,
        stylePreferences: const ['casual'],
      );

      expect(suggestions, isNotEmpty);
      expect(suggestions.first.itemIds, contains(3));
    },
  );

  test('strong wind does not add outerwear in hot weather', () async {
    const hotWind = WeatherInfo(
      city: 'Cairo',
      temperature: 34,
      feelsLike: 36,
      condition: 'Sunny',
      windSpeed: 30,
      forecast: [],
    );
    final suggestions = await RuleBasedOutfitRecommender().recommend(
      items: [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.bottoms),
        _item(3, ClothingCategory.outerwear),
      ],
      weather: hotWind,
      occasion: Occasion.casual,
      stylePreferences: const ['casual'],
    );

    expect(suggestions, isNotEmpty);
    expect(suggestions.first.itemIds, isNot(contains(3)));
  });

  test('weather seasons prefer suitable pieces when available', () async {
    const warmDay = WeatherInfo(
      city: 'Cairo',
      temperature: 31,
      feelsLike: 32,
      condition: 'Sunny',
      windSpeed: 3,
      forecast: [],
    );
    final suggestions = await RuleBasedOutfitRecommender().recommend(
      items: [
        _item(1, ClothingCategory.tops, season: Season.winter),
        _item(2, ClothingCategory.tops, season: Season.summer),
        _item(3, ClothingCategory.bottoms, season: Season.summer),
        _item(4, ClothingCategory.shoes, season: Season.summer),
      ],
      weather: warmDay,
      occasion: Occasion.casual,
      stylePreferences: const ['casual'],
    );

    expect(suggestions, isNotEmpty);
    expect(suggestions.first.itemIds, contains(2));
    expect(suggestions.first.itemIds, isNot(contains(1)));
  });

  test(
    'recommendations fall back to wardrobe when weather is unavailable',
    () async {
      final suggestions = await RuleBasedOutfitRecommender().recommend(
        items: [
          _item(1, ClothingCategory.tops),
          _item(2, ClothingCategory.bottoms),
        ],
        weather: null,
        occasion: Occasion.casual,
        stylePreferences: const ['casual'],
      );

      expect(suggestions, isNotEmpty);
      expect(suggestions.first.itemIds, [1, 2]);
      expect(suggestions.first.season, Season.spring);
      expect(suggestions.first.reason, isEmpty);
    },
  );

  test(
    'recommendations exclude laundry and add layers for rainy weather',
    () async {
      final items = [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.bottoms),
        _item(3, ClothingCategory.shoes),
        _item(4, ClothingCategory.outerwear),
        _item(5, ClothingCategory.accessories, dirty: true),
      ];
      final suggestions = await RuleBasedOutfitRecommender().recommend(
        items: items,
        weather: coldRain,
        occasion: Occasion.casual,
        stylePreferences: const ['casual'],
      );
      expect(suggestions, isNotEmpty);
      expect(suggestions, hasLength(1));
      expect(suggestions.first.itemIds, [1, 2, 3, 4]);
      expect(suggestions.first.occasion, Occasion.casual);
      expect(suggestions.first.season, Season.winter);
      expect(suggestions.first.reason, 'rain');
    },
  );

  test(
    'rule-based recommendations preserve fixed ranked outfit outputs',
    () async {
      final suggestions = await RuleBasedOutfitRecommender().recommend(
        items: [
          _item(1, ClothingCategory.tops, favorite: true),
          _item(2, ClothingCategory.tops, worn: 4),
          _item(3, ClothingCategory.bottoms),
          _item(4, ClothingCategory.bottoms, worn: 3),
          _item(5, ClothingCategory.bottoms, worn: 2),
          _item(6, ClothingCategory.shoes),
        ],
        weather: warm,
        occasion: Occasion.casual,
        stylePreferences: const ['casual'],
      );

      expect(suggestions, hasLength(3));
      expect(suggestions.map((outfit) => outfit.itemIds).toList(), [
        [1, 3, 6],
        [2, 5, 6],
        [1, 4, 6],
      ]);
      expect(
        suggestions.map((outfit) => outfit.occasion).toList(),
        List<Occasion>.filled(3, Occasion.casual),
      );
      expect(
        suggestions.map((outfit) => outfit.season).toList(),
        List<Season>.filled(3, Season.summer),
      );
      expect(
        suggestions.map((outfit) => outfit.reason).toList(),
        List<String>.filled(3, 'warm'),
      );
    },
  );

  test(
    'recommendations include optional bags separately from accessories',
    () async {
      final items = [
        _item(1, ClothingCategory.tops),
        _item(2, ClothingCategory.bottoms),
        _item(3, ClothingCategory.shoes),
        _item(4, ClothingCategory.accessories),
        _item(5, ClothingCategory.bags),
        _item(6, ClothingCategory.bags, worn: 2),
      ];
      final suggestions = await RuleBasedOutfitRecommender().recommend(
        items: items,
        weather: warm,
        occasion: Occasion.casual,
        stylePreferences: const ['casual'],
      );

      expect(suggestions, hasLength(3));
      expect(suggestions.first.itemIds, [1, 2, 3, 4, 5]);
      for (final outfit in suggestions) {
        expect(outfit.itemIds.toSet(), hasLength(outfit.itemIds.length));
        final selected = items
            .where((item) => outfit.itemIds.contains(item.id))
            .toList();
        expect(
          selected.where((item) => item.category == ClothingCategory.bags),
          isNotEmpty,
        );
      }
      final firstItems = items
          .where((item) => suggestions.first.itemIds.contains(item.id))
          .toList();
      expect(
        firstItems.where(
          (item) => item.category == ClothingCategory.accessories,
        ),
        hasLength(1),
      );
    },
  );

  test(
    'recommendations omit the optional bag slot when no bag is available',
    () async {
      final suggestions = await RuleBasedOutfitRecommender().recommend(
        items: [
          _item(1, ClothingCategory.tops),
          _item(2, ClothingCategory.bottoms),
          _item(3, ClothingCategory.accessories),
        ],
        weather: warm,
        occasion: Occasion.casual,
        stylePreferences: const ['casual'],
      );

      expect(suggestions, isNotEmpty);
      expect(suggestions.first.itemIds, [1, 2, 3]);
      expect(
        suggestions.every((outfit) => !outfit.itemIds.contains(4)),
        isTrue,
      );
    },
  );

  test(
    'location and environment context alter ranked style preferences',
    () async {
      final suggestions = await RuleBasedOutfitRecommender().recommend(
        items: [
          _item(1, ClothingCategory.tops, style: 'sporty'),
          _item(2, ClothingCategory.tops, style: 'formal'),
          _item(3, ClothingCategory.bottoms),
          _item(4, ClothingCategory.shoes),
        ],
        weather: warm,
        occasion: Occasion.sport,
        stylePreferences: const [],
        context: const RecommendationContext(
          location: RecommendationLocation.gym,
          environment: OutfitEnvironment.indoor,
        ),
      );

      expect(suggestions, isNotEmpty);
      expect(suggestions.first.itemIds, contains(1));
    },
  );

  test(
    'laundry items are excluded through the central eligibility path',
    () async {
      final suggestions = await RuleBasedOutfitRecommender().recommend(
        items: [
          _item(1, ClothingCategory.tops),
          _item(2, ClothingCategory.bottoms),
          _item(3, ClothingCategory.shoes),
          _item(4, ClothingCategory.tops, dirty: true),
        ],
        weather: warm,
        occasion: Occasion.casual,
        stylePreferences: const ['casual'],
      );

      expect(suggestions, isNotEmpty);
      expect(
        suggestions.every((outfit) => !outfit.itemIds.contains(4)),
        isTrue,
      );
    },
  );
}

ClothingItem _item(
  int id,
  ClothingCategory category, {
  bool dirty = false,
  Season season = Season.spring,
  bool favorite = false,
  int worn = 0,
  String style = 'casual',
}) => ClothingItem(
  id: id,
  name: 'Piece $id',
  category: category,
  color: 'Blue',
  colorValue: 0xFF657D9D,
  seasons: [season],
  styles: [style],
  material: 'Cotton',
  createdAt: DateTime(2026, 1, id),
  isFavorite: favorite,
  timesWorn: worn,
  inLaundry: dirty,
);
