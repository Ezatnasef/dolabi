import 'package:dolabi/core/services/outfit_recommender.dart';
import 'package:dolabi/core/services/weather_service.dart';
import 'package:dolabi/features/outfits/presentation/outfits_screen.dart';
import 'package:dolabi/providers/app_providers.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'empty city skips weather and recommendations are still generated',
    () async {
      final weatherService = _FakeWeatherService();
      final container = _container(
        city: '  ',
        weatherService: weatherService,
        recommender: RuleBasedOutfitRecommender(),
        items: _baseItems,
      );
      addTearDown(container.dispose);

      final suggestions = await container.read(
        suggestionsProvider((
          occasion: Occasion.casual,
          location: null,
          environment: OutfitEnvironment.both,
        )).future,
      );

      expect(weatherService.requestedCities, isEmpty);
      expect(suggestions, isNotEmpty);
      expect(suggestions.first.itemIds, [1, 2]);
      expect(suggestions.first.reason, isEmpty);
    },
  );

  test('weather service failure does not block recommendations', () async {
    final weatherService = _FakeWeatherService(
      error: const WeatherServiceException('Weather is unavailable.'),
    );
    final container = _container(
      city: 'Cairo',
      weatherService: weatherService,
      recommender: RuleBasedOutfitRecommender(),
      items: _baseItems,
    );
    addTearDown(container.dispose);

    final suggestions = await container.read(
      suggestionsProvider((
        occasion: Occasion.casual,
        location: null,
        environment: OutfitEnvironment.both,
      )).future,
    );

    expect(weatherService.requestedCities, ['Cairo']);
    expect(suggestions, isNotEmpty);
    expect(suggestions.first.reason, isEmpty);
  });

  test(
    'successful weather is passed through to weather-aware recommendations',
    () async {
      final weatherService = _FakeWeatherService(weather: _rainyWeather);
      final container = _container(
        city: 'Cairo',
        weatherService: weatherService,
        recommender: RuleBasedOutfitRecommender(),
        items: [
          _item(1, ClothingCategory.tops),
          _item(2, ClothingCategory.bottoms),
          _item(3, ClothingCategory.outerwear),
        ],
      );
      addTearDown(container.dispose);

      final suggestions = await container.read(
        suggestionsProvider((
          occasion: Occasion.casual,
          location: null,
          environment: OutfitEnvironment.both,
        )).future,
      );

      expect(weatherService.requestedCities, ['Cairo']);
      expect(suggestions, isNotEmpty);
      expect(suggestions.first.itemIds, [1, 2, 3]);
      expect(suggestions.first.reason, 'rain');
      expect(suggestions.first.season, Season.winter);
    },
  );

  test(
    'empty wardrobe continues to produce the existing empty result',
    () async {
      final weatherService = _FakeWeatherService();
      final container = _container(
        city: '',
        weatherService: weatherService,
        recommender: RuleBasedOutfitRecommender(),
        items: const [],
      );
      addTearDown(container.dispose);

      final suggestions = await container.read(
        suggestionsProvider((
          occasion: Occasion.casual,
          location: null,
          environment: OutfitEnvironment.both,
        )).future,
      );

      expect(weatherService.requestedCities, isEmpty);
      expect(suggestions, isEmpty);
    },
  );

  test('recommendation failures still propagate to the error state', () async {
    final container = _container(
      city: '',
      weatherService: _FakeWeatherService(),
      recommender: _FailingRecommender(),
      items: _baseItems,
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(
        suggestionsProvider((
          occasion: Occasion.casual,
          location: null,
          environment: OutfitEnvironment.both,
        )).future,
      ),
      throwsA(isA<StateError>()),
    );
  });
}

ProviderContainer _container({
  required String city,
  required WeatherService weatherService,
  required OutfitRecommender recommender,
  required List<ClothingItem> items,
}) => ProviderContainer(
  overrides: [
    profileProvider.overrideWith((ref) async => UserProfile(city: city)),
    itemsProvider.overrideWith((ref) async => items),
    weatherServiceProvider.overrideWith((ref) => weatherService),
    outfitRecommenderProvider.overrideWith((ref) => recommender),
  ],
);

class _FakeWeatherService implements WeatherService {
  _FakeWeatherService({this.weather, this.error});

  final WeatherInfo? weather;
  final Exception? error;
  final requestedCities = <String>[];

  @override
  Future<WeatherInfo> getWeather(String city) async {
    requestedCities.add(city);
    if (error != null) throw error!;
    return weather!;
  }
}

class _FailingRecommender implements OutfitRecommender {
  @override
  Future<List<Outfit>> recommend({
    required List<ClothingItem> items,
    required WeatherInfo? weather,
    required Occasion occasion,
    required List<String> stylePreferences,
    RecommendationContext context = const RecommendationContext(),
  }) async {
    throw StateError('Recommendation generation failed.');
  }
}

final _baseItems = [
  ClothingItem(
    id: 1,
    name: 'Top',
    category: ClothingCategory.tops,
    color: 'Blue',
    colorValue: 0xff657d9d,
    seasons: [Season.spring],
    styles: ['casual'],
    material: 'Cotton',
    createdAt: DateTime(2026, 1, 1),
  ),
  ClothingItem(
    id: 2,
    name: 'Bottom',
    category: ClothingCategory.bottoms,
    color: 'Black',
    colorValue: 0xff000000,
    seasons: [Season.spring],
    styles: ['casual'],
    material: 'Cotton',
    createdAt: DateTime(2026, 1, 2),
  ),
];

const _rainyWeather = WeatherInfo(
  city: 'Cairo',
  temperature: 12,
  feelsLike: 12,
  condition: 'Rain',
  windSpeed: 3,
  forecast: [],
);

ClothingItem _item(int id, ClothingCategory category) => ClothingItem(
  id: id,
  name: 'Piece $id',
  category: category,
  color: 'Blue',
  colorValue: 0xff657d9d,
  seasons: const [Season.winter],
  styles: const ['casual'],
  material: 'Cotton',
  createdAt: DateTime(2026, 1, 3),
);
