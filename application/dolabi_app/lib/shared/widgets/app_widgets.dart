import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/assets/app_assets.dart';
import '../../core/l10n/generated/app_localizations.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../models/models.dart';
import 'photo_preview.dart';

String categoryLabel(AppLocalizations strings, ClothingCategory category) =>
    switch (category) {
      ClothingCategory.tops => strings.tops,
      ClothingCategory.bottoms => strings.bottoms,
      ClothingCategory.dresses => strings.dresses,
      ClothingCategory.outerwear => strings.outerwear,
      ClothingCategory.shoes => strings.shoes,
      ClothingCategory.bags => strings.bags,
      ClothingCategory.accessories => strings.accessories,
    };

String seasonLabel(AppLocalizations strings, Season season) => switch (season) {
  Season.spring => strings.spring,
  Season.summer => strings.summer,
  Season.autumn => strings.autumn,
  Season.winter => strings.winter,
};

String occasionLabel(AppLocalizations strings, Occasion occasion) =>
    switch (occasion) {
      Occasion.casual => strings.casual,
      Occasion.university => strings.university,
      Occasion.work => strings.work,
      Occasion.business => strings.business,
      Occasion.formal => strings.formal,
      Occasion.wedding => strings.wedding,
      Occasion.sport => strings.sport,
      Occasion.party => strings.party,
      Occasion.date => strings.date,
      Occasion.travel => strings.travel,
      Occasion.prayer => strings.prayer,
      Occasion.dinner => strings.dinner,
      Occasion.familyGathering => strings.familyGathering,
      Occasion.interview => strings.interview,
      Occasion.graduation => strings.graduation,
    };

String recommendationLocationLabel(
  AppLocalizations strings,
  RecommendationLocation location,
) => switch (location) {
  RecommendationLocation.universityCampus =>
    strings.locationUniversityCampus,
  RecommendationLocation.office => strings.locationOffice,
  RecommendationLocation.restaurant => strings.locationRestaurant,
  RecommendationLocation.cafe => strings.locationCafe,
  RecommendationLocation.shoppingMall => strings.locationShoppingMall,
  RecommendationLocation.weddingHall => strings.locationWeddingHall,
  RecommendationLocation.beach => strings.locationBeach,
  RecommendationLocation.gym => strings.locationGym,
  RecommendationLocation.home => strings.locationHome,
  RecommendationLocation.outdoorEvent => strings.locationOutdoorEvent,
  RecommendationLocation.travelDestination =>
    strings.locationTravelDestination,
  RecommendationLocation.conferenceVenue =>
    strings.locationConferenceVenue,
  RecommendationLocation.school => strings.locationSchool,
  RecommendationLocation.hospital => strings.locationHospital,
};

String outfitEnvironmentLabel(
  AppLocalizations strings,
  OutfitEnvironment environment,
) => switch (environment) {
  OutfitEnvironment.indoor => strings.indoor,
  OutfitEnvironment.outdoor => strings.outdoor,
  OutfitEnvironment.both => strings.both,
};

String styleLabel(AppLocalizations strings, String style) => switch (style) {
  'casual' => strings.casual,
  'smart' => strings.smart,
  'sporty' => strings.sporty,
  'modest' => strings.modest,
  'streetwear' => strings.streetwear,
  'formal' => strings.formal,
  _ => style,
};

String colorLabel(AppLocalizations strings, String color) => switch (color) {
  'Ivory' => strings.colorIvory,
  'Black' => strings.colorBlack,
  'Sage' => strings.colorSage,
  'Blue' => strings.colorBlue,
  'Rose' => strings.colorRose,
  'Camel' => strings.colorCamel,
  'Lilac' => strings.colorLilac,
  'White' => strings.colorWhite,
  'Sand' => strings.colorSand,
  'Ink' => strings.colorInk,
  'Denim' => strings.colorDenim,
  'Chestnut' => strings.colorChestnut,
  'Olive' => strings.colorOlive,
  _ => color,
};

String materialLabel(AppLocalizations strings, String material) =>
    switch (material) {
      'Linen' => strings.materialLinen,
      'Cotton' => strings.materialCotton,
      'Linen blend' => strings.materialLinenBlend,
      'Denim' => strings.materialDenim,
      'Cotton knit' => strings.materialCottonKnit,
      'Canvas' => strings.materialCanvas,
      'Leather' => strings.materialLeather,
      'Vegan leather' => strings.materialVeganLeather,
      'Viscose' => strings.materialViscose,
      _ => material,
    };

String itemNameLabel(AppLocalizations strings, String name) => switch (name) {
  'Linen shirt' => strings.demoLinenShirt,
  'Everyday tee' => strings.demoEverydayTee,
  'Relaxed blazer' => strings.demoRelaxedBlazer,
  'Wide-leg trousers' => strings.demoWideLegTrousers,
  'Straight jeans' => strings.demoStraightJeans,
  'Soft knit dress' => strings.demoSoftKnitDress,
  'Classic sneakers' => strings.demoClassicSneakers,
  'Leather loafers' => strings.demoLeatherLoafers,
  'Crossbody bag' => strings.demoCrossbodyBag,
  'Light trench' => strings.demoLightTrench,
  'Everyday scarf' => strings.demoEverydayScarf,
  'Striped shirt' => strings.demoStripedShirt,
  _ => name,
};

String outfitNameLabel(AppLocalizations strings, String name) {
  final suggestion = RegExp(r'^(?:Look|إطلالة)\s+(\d+)$').firstMatch(name);
  if (suggestion != null) {
    return strings.suggestedLookNumber(int.parse(suggestion.group(1)!));
  }
  return switch (name) {
    'Soft Sunday' => strings.demoSoftSunday,
    'City Polished' => strings.demoCityPolished,
    _ => name,
  };
}

class WeatherAttribution extends StatelessWidget {
  const WeatherAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return TextButton(
      style: TextButton.styleFrom(
        alignment: AlignmentDirectional.centerStart,
        minimumSize: const Size(0, 44),
        padding: EdgeInsets.zero,
      ),
      onPressed: () async {
        final opened = await launchUrl(Uri.https('open-meteo.com'));
        if (!opened && context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(strings.errorGeneric)));
        }
      },
      child: Text(strings.weatherAttribution),
    );
  }
}

class PageHeading extends StatelessWidget {
  const PageHeading({
    required this.title,
    this.subtitle,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.lg),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineMedium),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  subtitle!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading({
    required this.title,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      ),
      if (actionLabel != null)
        TextButton(onPressed: onAction, child: Text(actionLabel!)),
    ],
  );
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    required this.label,
    required this.onPressed,
    this.icon,
    this.expanded = true,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final button = FilledButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 18),
      label: Text(label),
      style: FilledButton.styleFrom(
        minimumSize: const Size(44, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
    return expanded ? SizedBox(width: double.infinity, child: button) : button;
  }
}

class ItemArtwork extends StatelessWidget {
  const ItemArtwork({
    required this.item,
    this.borderRadius = AppSpacing.cardRadius,
    this.iconSize = 42,
    this.heroTag,
    super.key,
  });

  final ClothingItem item;
  final double borderRadius;
  final double iconSize;
  final Object? heroTag;

  @override
  Widget build(BuildContext context) {
    final color = Color(item.colorValue);
    final path = item.photoPath;
    return Hero(
      tag: heroTag ?? 'wardrobe-item-${item.id}',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: ColoredBox(
          color: color.withValues(alpha: 0.22),
          child: path != null
              ? buildPhotoPreview(
                  path,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      _illustration(color),
                )
              : _illustration(color),
        ),
      ),
    );
  }

  Widget _illustration(Color color) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 10,
          right: 12,
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: 0.13),
            ),
          ),
        ),
        Icon(
          _categoryIcon(item.category),
          size: iconSize,
          color: Color.alphaBlend(color.withValues(alpha: 0.8), AppColors.ink),
          semanticLabel: item.name,
        ),
      ],
    ),
  );

  static IconData _categoryIcon(ClothingCategory category) =>
      switch (category) {
        ClothingCategory.tops => Icons.checkroom_rounded,
        ClothingCategory.bottoms => Icons.straighten_rounded,
        ClothingCategory.dresses => Icons.dry_cleaning_rounded,
        ClothingCategory.outerwear => Icons.ac_unit_rounded,
        ClothingCategory.shoes => Icons.directions_walk_rounded,
        ClothingCategory.bags => Icons.shopping_bag_outlined,
        ClothingCategory.accessories => Icons.diamond_outlined,
      };
}

class WardrobeItemCard extends StatelessWidget {
  const WardrobeItemCard({
    required this.item,
    this.compact = false,
    this.selected = false,
    this.onTap,
    this.onLongPress,
    this.onFavorite,
    super.key,
  });

  final ClothingItem item;
  final bool compact;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onFavorite;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    if (compact) {
      return InkWell(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        onTap: onTap ?? () => context.push('/item/${item.id}'),
        onLongPress: onLongPress,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: Row(
              children: [
                SizedBox(
                  width: 76,
                  height: 82,
                  child: ItemArtwork(item: item, borderRadius: 16),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        itemNameLabel(strings, item.name),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${categoryLabel(strings, item.category)} · ${colorLabel(strings, item.color)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                selected
                    ? const Icon(Icons.check_circle, color: AppColors.primary)
                    : IconButton(
                        onPressed: onFavorite,
                        tooltip: item.isFavorite
                            ? strings.unmarkFavorite
                            : strings.markFavorite,
                        icon: Icon(
                          item.isFavorite
                              ? Icons.favorite
                              : Icons.favorite_border,
                          color: item.isFavorite ? AppColors.favorite : null,
                        ),
                      ),
              ],
            ),
          ),
        ),
      );
    }

    return GestureDetector(
      onLongPress: onLongPress,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          onTap: onTap ?? () => context.push('/item/${item.id}'),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: ItemArtwork(item: item, borderRadius: 0)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          itemNameLabel(strings, item.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          categoryLabel(strings, item.category),
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 8,
                right: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface
                        .withValues(alpha: 0.9),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    onPressed: onFavorite,
                    tooltip: item.isFavorite
                        ? strings.unmarkFavorite
                        : strings.markFavorite,
                    icon: Icon(
                      item.isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: item.isFavorite ? AppColors.favorite : null,
                      size: 19,
                    ),
                  ),
                ),
              ),
              if (selected)
                const Positioned.fill(
                  child: ColoredBox(
                    color: AppColors.selectedOverlay,
                    child: Icon(
                      Icons.check_circle,
                      color: AppColors.white,
                      size: 34,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.subtitle,
    this.action,
    super.key,
  });

  final String title;
  final String subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
            child: SizedBox(
              width: AppSpacing.emptyStatePhotoWidth,
              height: AppSpacing.emptyStatePhotoHeight,
              child: Image.asset(
                AppAssets.emptyCloset,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) => ColoredBox(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  child: Icon(
                    Icons.checkroom_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    size: 48,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.lg),
            action!,
          ],
        ],
      ),
    ),
  );
}

class AsyncContent<T> extends StatelessWidget {
  const AsyncContent({required this.value, required this.data, super.key});

  final AsyncSnapshot<T> value;
  final Widget Function(T data) data;

  @override
  Widget build(BuildContext context) {
    if (value.connectionState == ConnectionState.waiting) {
      return const Center(child: CircularProgressIndicator());
    }
    if (value.hasError) {
      return Center(child: Text(AppLocalizations.of(context)!.errorGeneric));
    }
    if (!value.hasData) {
      return Center(child: Text(AppLocalizations.of(context)!.errorGeneric));
    }
    return data(value.data as T);
  }
}
