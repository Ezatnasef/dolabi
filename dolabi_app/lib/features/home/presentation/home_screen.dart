import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/assets/app_assets.dart';
import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context)!;
    final profile = ref.watch(profileProvider);
    final weather = ref.watch(weatherProvider);
    final items = ref.watch(itemsProvider);
    final settings = ref.watch(settingsProvider);
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? strings.goodMorning
        : hour < 17
        ? strings.goodAfternoon
        : strings.goodEvening;
    final name = profile.valueOrNull?.name;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(profileProvider);
            ref.invalidate(weatherProvider);
            ref.invalidate(itemsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.page,
              AppSpacing.md,
              AppSpacing.page,
              AppSpacing.xxl,
            ),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.todaysEdit,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                                letterSpacing: 1.2,
                              ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          '$greeting${name == null || name.isEmpty ? '' : ', $name'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                  IconButton.filledTonal(
                    tooltip: strings.profile,
                    onPressed: () => context.go('/profile'),
                    icon: const Icon(Icons.person_outline_rounded),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              weather.when(
                loading: () => const _WeatherLoading(),
                error: (error, stack) => _WeatherCard(
                  city: profile.valueOrNull?.city ?? '',
                  temperature: '--',
                  condition: strings.weatherFallback,
                  icon: Icons.wb_cloudy_outlined,
                ),
                data: (value) => _WeatherCard(
                  city: value.city,
                  temperature: formatTemperature(
                    value.temperature,
                    settings.temperatureUnit,
                  ),
                  condition: weatherConditionLabel(strings, value.condition),
                  icon: weatherIcon(value.condition),
                ),
              ),
              if (weather.hasValue) const WeatherAttribution(),
              const SizedBox(height: AppSpacing.lg),
              _OutfitHero(onTap: () => context.go('/outfits')),
              const SizedBox(height: AppSpacing.lg),
              SectionHeading(
                title: strings.quickActions,
                actionLabel: strings.planOutfit,
                onAction: () => context.go('/planner'),
              ),
              Row(
                children: [
                  Expanded(
                    child: _QuickAction(
                      title: strings.addItem,
                      icon: Icons.add_rounded,
                      color: AppColors.lavender,
                      onTap: () => context.push('/add-item'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickAction(
                      title: strings.outfits,
                      icon: Icons.style_outlined,
                      color: AppColors.peach,
                      onTap: () => context.go('/outfits'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: _QuickAction(
                      title: strings.tryOn,
                      icon: Icons.person_pin_circle_outlined,
                      color: AppColors.sage,
                      onTap: () => context.push('/try-on'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              SectionHeading(
                title: strings.recentlyAdded,
                actionLabel: strings.seeAll,
                onAction: () => context.go('/closet'),
              ),
              items.when(
                loading: () => const SizedBox(
                  height: 140,
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (error, stack) => Text(strings.errorGeneric),
                data: (list) => list.isEmpty
                    ? EmptyState(
                        title: strings.noItems,
                        subtitle: strings.noItemsSubtitle,
                        action: PrimaryButton(
                          expanded: false,
                          label: strings.addItem,
                          onPressed: () => context.push('/add-item'),
                        ),
                      )
                    : SizedBox(
                        height: 190,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: list.take(5).length,
                          separatorBuilder: (context, index) =>
                              const SizedBox(width: AppSpacing.sm),
                          itemBuilder: (context, index) => SizedBox(
                            width: 142,
                            child: WardrobeItemCard(item: list[index]),
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _WardrobeHealth(items: items.valueOrNull ?? const []),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeatherCard extends StatelessWidget {
  const _WeatherCard({
    required this.city,
    required this.temperature,
    required this.condition,
    required this.icon,
  });

  final String city;
  final String temperature;
  final String condition;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
      child: Row(
        children: [
          Container(
            width: AppSpacing.quickActionIcon,
            height: AppSpacing.quickActionIcon,
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              color: Theme.of(context).colorScheme.primary,
              size: 27,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  city.isEmpty ? strings.cityHint : city,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(condition, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          Text(temperature, style: Theme.of(context).textTheme.headlineMedium),
        ],
      ),
    );
  }
}

class _WeatherLoading extends StatelessWidget {
  const _WeatherLoading();

  @override
  Widget build(BuildContext context) => const SizedBox(
    height: 84,
    child: Center(child: LinearProgressIndicator()),
  );
}

class _OutfitHero extends StatelessWidget {
  const _OutfitHero({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
        child: SizedBox(
          height: AppSpacing.dashboardHeroHeight,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                AppAssets.homeEditorial,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.2),
                errorBuilder: (context, error, stackTrace) =>
                    ColoredBox(color: Theme.of(context).colorScheme.primary),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: [
                      AppColors.photoCaptionScrim,
                      AppColors.welcomeMiddleShade,
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.white20,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.pillRadius,
                        ),
                      ),
                      child: Text(
                        strings.outfitOfDay,
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(color: AppColors.white),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      strings.discoverLook,
                      style: Theme.of(context).textTheme.headlineMedium
                          ?.copyWith(color: AppColors.white),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      strings.weatherFallback,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: AppColors.white86),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          child: Column(
            children: [
              Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark
                      ? colors.surfaceContainerHighest
                      : color,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: colors.primary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _WardrobeHealth extends StatelessWidget {
  const _WardrobeHealth({required this.items});

  final List<ClothingItem> items;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final threshold = DateTime.now().subtract(const Duration(days: 30));
    final unworn = items
        .where(
          (item) =>
              item.lastWornAt == null && item.createdAt.isBefore(threshold),
        )
        .length;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
      ),
      child: Row(
        children: [
          Icon(
            Icons.eco_outlined,
            color: Theme.of(context).colorScheme.primary,
            size: 28,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.wardrobeHealth,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  unworn == 0
                      ? strings.unwornInsight
                      : '$unworn ${strings.pieces} · ${strings.unwornInsight}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Text(
            '${items.length}',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
        ],
      ),
    );
  }
}
