import '../../../shared/models/models.dart';

abstract final class RecommendationRules {
  static bool isRainy(WeatherInfo weather) =>
      weather.condition.toLowerCase().contains('rain');

  static bool needsWarmLayers(WeatherInfo weather) => weather.feelsLike < 16;

  static bool isHotWeather(WeatherInfo weather) => weather.feelsLike >= 27;

  static bool isWindy(WeatherInfo weather) => weather.windSpeed >= 25;

  static bool isColdWeather(WeatherInfo weather) => weather.feelsLike < 10;

  static Set<Season> seasonsFor(WeatherInfo weather) =>
      switch ((needsWarmLayers(weather), isHotWeather(weather))) {
        (true, _) => {Season.winter},
        (_, true) => {Season.summer},
        _ => {Season.spring, Season.autumn},
      };

  static Set<String> stylesFor(Occasion occasion) => switch (occasion) {
    Occasion.work ||
    Occasion.business ||
    Occasion.formal ||
    Occasion.wedding => {'smart', 'formal'},
    Occasion.dinner ||
    Occasion.familyGathering ||
    Occasion.interview => {'smart', 'formal', 'modest'},
    Occasion.graduation => {'formal', 'smart'},
    Occasion.university => {'casual', 'smart', 'streetwear'},
    Occasion.sport => {'sporty'},
    Occasion.prayer => {'modest'},
    Occasion.party || Occasion.date => {'smart', 'casual'},
    _ => {'casual', 'streetwear'},
  };

  static Set<String> weatherStylesFor(WeatherInfo weather) {
    if (isRainy(weather)) return {'practical', 'smart', 'casual'};
    if (isColdWeather(weather)) return {'warm', 'layered', 'casual'};
    if (isWindy(weather)) return {'layered', 'smart', 'casual'};
    if (isHotWeather(weather)) return {'light', 'casual', 'smart'};
    return {'casual', 'smart'};
  }

  static Set<String> locationStyles(RecommendationLocation? location) =>
      switch (location) {
        RecommendationLocation.universityCampus => const {
          'casual',
          'streetwear',
          'practical',
        },
        RecommendationLocation.office ||
        RecommendationLocation.conferenceVenue => const {'smart', 'formal'},
        RecommendationLocation.restaurant ||
        RecommendationLocation.cafe => const {'smart', 'casual'},
        RecommendationLocation.shoppingMall ||
        RecommendationLocation.travelDestination => const {
          'casual',
          'comfortable',
          'practical',
        },
        RecommendationLocation.weddingHall => const {'formal', 'smart'},
        RecommendationLocation.beach => const {'light', 'casual'},
        RecommendationLocation.gym ||
        RecommendationLocation.outdoorEvent ||
        RecommendationLocation.school => const {
          'sporty',
          'casual',
          'practical',
        },
        RecommendationLocation.home => const {'casual', 'comfortable'},
        RecommendationLocation.hospital => const {
          'modest',
          'comfortable',
          'practical',
        },
        null => const <String>{},
      };

  static Set<String> environmentStyles(OutfitEnvironment environment) =>
      switch (environment) {
        OutfitEnvironment.indoor => const {'smart', 'casual'},
        OutfitEnvironment.outdoor => const {'practical', 'layered', 'casual'},
        OutfitEnvironment.both => const <String>{},
      };
}
