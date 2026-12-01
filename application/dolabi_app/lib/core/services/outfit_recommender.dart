import 'dart:async';

import '../../features/outfits/domain/recommendation_rules.dart';
import '../../shared/models/models.dart';
import 'recommendation_history_service.dart';

abstract interface class OutfitRecommender {
  Future<List<Outfit>> recommend({
    required List<ClothingItem> items,
    required WeatherInfo? weather,
    required Occasion occasion,
    required List<String> stylePreferences,
    RecommendationContext context = const RecommendationContext(),
  });
}

class RuleBasedOutfitRecommender implements OutfitRecommender {
  RuleBasedOutfitRecommender({this.history});

  final RecommendationHistoryService? history;

  @override
  Future<List<Outfit>> recommend({
    required List<ClothingItem> items,
    required WeatherInfo? weather,
    required Occasion occasion,
    required List<String> stylePreferences,
    RecommendationContext context = const RecommendationContext(),
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 450));
    final available = items.where((item) => item.isAvailable).toList();
    if (available.isEmpty) return const [];

    final weatherSeasons = weather == null
        ? const <Season>{}
        : RecommendationRules.seasonsFor(weather);
    final seasonal = weather == null
        ? available
        : available
              .where(
                (item) =>
                    item.seasons.isEmpty ||
                    item.seasons.any(weatherSeasons.contains),
              )
              .toList();
    final weatherCompatible = seasonal.isEmpty ? available : seasonal;
    final preferred = {
      ...RecommendationRules.stylesFor(occasion),
      if (weather != null) ...RecommendationRules.weatherStylesFor(weather),
      ...RecommendationRules.locationStyles(context.location),
      ...RecommendationRules.environmentStyles(context.environment),
      ...stylePreferences,
    };
    final compatible = weatherCompatible
        .where(
          (item) =>
              item.styles.isEmpty ||
              item.styles.any((style) => preferred.contains(style)),
        )
        .toList();
    final pool = compatible.isEmpty ? available : compatible;
    final tops = _rank(
      _category(pool, ClothingCategory.tops),
      weatherSeasons,
      preferred,
    );
    final bottoms = _rank(
      _category(pool, ClothingCategory.bottoms),
      weatherSeasons,
      preferred,
    );
    final dresses = _rank(
      _category(pool, ClothingCategory.dresses),
      weatherSeasons,
      preferred,
    );
    final shoes = _rank(
      _category(pool, ClothingCategory.shoes),
      weatherSeasons,
      preferred,
    );
    if ((tops.isEmpty || bottoms.isEmpty) && dresses.isEmpty) return const [];

    final outerwear = _rank(
      _category(pool, ClothingCategory.outerwear),
      weatherSeasons,
      preferred,
    );
    final extras = _rank(
      _category(pool, ClothingCategory.accessories),
      weatherSeasons,
      preferred,
    );
    final bags = _rank(
      _category(pool, ClothingCategory.bags),
      weatherSeasons,
      preferred,
    );
    final needsLayers =
        weather != null &&
        (RecommendationRules.needsWarmLayers(weather) ||
            (RecommendationRules.isWindy(weather) &&
                !RecommendationRules.isHotWeather(weather)) ||
            RecommendationRules.isRainy(weather));
    final season = weather == null
        ? Season.spring
        : RecommendationRules.isHotWeather(weather)
        ? Season.summer
        : RecommendationRules.needsWarmLayers(weather)
        ? Season.winter
        : Season.spring;
    final reason = weather == null
        ? ''
        : RecommendationRules.isRainy(weather)
        ? 'rain'
        : RecommendationRules.isHotWeather(weather)
        ? 'warm'
        : RecommendationRules.needsWarmLayers(weather)
        ? 'cool'
        : 'mild';

    final suggestions = <Outfit>[];
    final usedSignatures = <String>{};
    for (var index = 0; index < 3; index++) {
      final top = _at(tops, index);
      final bottom = _at(bottoms, index);
      final dress = _at(dresses, index);
      final outfitItems = <int>{
        if (dress != null)
          dress.id
        else ...[
          if (top != null) top.id,
          if (bottom != null) bottom.id,
        ],
        if (shoes.isNotEmpty) _at(shoes, index)!.id,
        if (needsLayers && outerwear.isNotEmpty) _at(outerwear, index)!.id,
        if (extras.isNotEmpty && index == 0) extras.first.id,
        if (bags.isNotEmpty) _at(bags, index)!.id,
      }.toList();
      if (outfitItems.isEmpty) continue;
      final signature = (outfitItems.toList()..sort()).join(',');
      if (!usedSignatures.add(signature)) continue;
      if (history?.shouldAvoid(signature) == true && index < 2) continue;
      suggestions.add(
        Outfit(
          id: 0,
          name: 'Look ${index + 1}',
          itemIds: outfitItems,
          occasion: occasion,
          season: season,
          reason: reason,
          createdAt: DateTime.now(),
        ),
      );
    }
    return suggestions;
  }

  static List<ClothingItem> _category(
    List<ClothingItem> items,
    ClothingCategory category,
  ) => items.where((item) => item.category == category).toList();

  static List<ClothingItem> _rank(
    List<ClothingItem> items,
    Set<Season> weatherSeasons,
    Set<String> preferredStyles,
  ) {
    final ranked = [...items];
    ranked.sort((left, right) {
      final scoreDifference =
          _score(right, weatherSeasons, preferredStyles) -
          _score(left, weatherSeasons, preferredStyles);
      if (scoreDifference != 0) return scoreDifference;
      final wearDifference = left.timesWorn.compareTo(right.timesWorn);
      if (wearDifference != 0) return wearDifference;
      final favoriteDifference = (right.isFavorite ? 1 : 0).compareTo(
        left.isFavorite ? 1 : 0,
      );
      if (favoriteDifference != 0) return favoriteDifference;
      return left.id.compareTo(right.id);
    });
    return ranked;
  }

  static int _score(
    ClothingItem item,
    Set<Season> weatherSeasons,
    Set<String> preferredStyles,
  ) {
    var score = 0;
    if (item.seasons.any(weatherSeasons.contains)) score += 4;
    if (item.styles.any(preferredStyles.contains)) score += 3;
    if (item.isFavorite) score += 2;
    if (item.timesWorn == 0) score += 1;
    return score;
  }

  static ClothingItem? _at(List<ClothingItem> items, int index) =>
      items.isEmpty ? null : items[index % items.length];
}
