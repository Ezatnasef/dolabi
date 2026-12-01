import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:visibility_detector/visibility_detector.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/router/app_route_observer.dart';
import '../../../core/services/recommendation_history_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';

typedef SuggestionRequest = ({
  Occasion occasion,
  RecommendationLocation? location,
  OutfitEnvironment environment,
});

final suggestionsProvider =
    FutureProvider.family<List<Outfit>, SuggestionRequest>((
      ref,
      request,
    ) async {
      final items = await ref.watch(itemsProvider.future);
      final profile = await ref.watch(profileProvider.future);
      final weather = await ref.watch(outfitWeatherProvider.future);
      final context = RecommendationContext(
        location: request.location,
        environment: request.environment,
      );
      return ref
          .watch(outfitRecommenderProvider)
          .recommend(
            items: items,
            weather: weather,
            occasion: request.occasion,
            stylePreferences: profile.stylePreferences,
            context: context,
          );
    });

class OutfitsScreen extends ConsumerStatefulWidget {
  const OutfitsScreen({super.key});

  @override
  ConsumerState<OutfitsScreen> createState() => _OutfitsScreenState();
}

class _OutfitsScreenState extends ConsumerState<OutfitsScreen>
    with RouteAware, WidgetsBindingObserver {
  SuggestionRequest get _suggestionRequest =>
      (occasion: _occasion, location: _location, environment: _environment);
  // UX heuristics: substantial visibility and a dwell filter out brief scroll-by.
  static const _impressionVisibilityThreshold = 0.5;
  static const _impressionDwellDuration = Duration(seconds: 1);

  Occasion _occasion = Occasion.casual;
  RecommendationLocation? _location;
  OutfitEnvironment _environment = OutfitEnvironment.both;
  var _tab = 0;
  final _presentationKey = UniqueKey();
  // This State's lifetime defines one presentation; a fresh route entry resets it.
  final _recordedImpressions = <String>{};
  final _visibleFractions = <String, double>{};
  final _impressionTimers = <String, Timer>{};
  ModalRoute<dynamic>? _observedRoute;
  GoRouter? _observedRouter;
  var _routeIsCurrent = true;
  var _appIsForeground = true;

  @override
  void initState() {
    super.initState();
    final lifecycleState = WidgetsBinding.instance.lifecycleState;
    _appIsForeground =
        lifecycleState == null || lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route == _observedRoute) return;
    if (_observedRoute != null) appRouteObserver.unsubscribe(this);
    _observedRoute = route;
    if (route != null) appRouteObserver.subscribe(this, route);
    final router = GoRouter.maybeOf(context);
    if (router != _observedRouter) {
      _observedRouter?.routerDelegate.removeListener(_onRouterChanged);
      _observedRouter = router;
      router?.routerDelegate.addListener(_onRouterChanged);
      _onRouterChanged();
    }
  }

  void _onRouterChanged() {
    final isCurrent =
        _observedRouter?.routerDelegate.currentConfiguration.uri.path ==
        '/outfits';
    if (isCurrent == _routeIsCurrent) return;
    _routeIsCurrent = isCurrent;
    if (isCurrent) {
      VisibilityDetectorController.instance.notifyNow();
    } else {
      _cancelPendingImpressions();
    }
  }

  @override
  void didPush() {
    _routeIsCurrent = true;
  }

  @override
  void didPushNext() {
    _routeIsCurrent = false;
    _cancelPendingImpressions();
  }

  @override
  void didPopNext() {
    _routeIsCurrent = true;
    VisibilityDetectorController.instance.notifyNow();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsForeground = state == AppLifecycleState.resumed;
    if (_appIsForeground) {
      VisibilityDetectorController.instance.notifyNow();
    } else {
      _cancelPendingImpressions();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    appRouteObserver.unsubscribe(this);
    _observedRouter?.routerDelegate.removeListener(_onRouterChanged);
    _cancelPendingImpressions();
    super.dispose();
  }

  Future<void> _save(Outfit outfit) async {
    await ref.read(wardrobeRepositoryProvider).saveOutfit(outfit);
    ref.invalidate(outfitsProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.saveSuccess)),
    );
  }

  Future<void> _wear(Outfit outfit) async {
    final repo = ref.read(wardrobeRepositoryProvider);
    final items = await repo.getItems();
    final selected = items
        .where((value) => outfit.itemIds.contains(value.id))
        .toList();
    if (selected.any((item) => item.inLaundry)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.laundryUnavailableMessage,
          ),
        ),
      );
      return;
    }
    await ref
        .read(recommendationHistoryProvider)
        .recordFeedback(outfit.itemIds, RecommendationFeedback.worn);
    for (final item in selected) {
      await repo.saveItem(
        item.copyWith(
          timesWorn: item.timesWorn + 1,
          lastWornAt: DateTime.now(),
          inLaundry: false,
          clearLaundry: true,
        ),
      );
    }

    ref.invalidate(itemsProvider);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.wearToday)),
    );
  }

  Future<void> _select(Outfit outfit) async {
    await ref
        .read(recommendationHistoryProvider)
        .recordFeedback(outfit.itemIds, RecommendationFeedback.selected);
    if (!mounted) return;
    context.push('/try-on?outfitId=${outfit.itemIds.join(',')}');
  }

  void _onVisibilityChanged(Outfit outfit, VisibilityInfo info) {
    final signature = RecommendationHistoryService.signatureFor(outfit.itemIds);
    _visibleFractions[signature] = info.visibleFraction;
    if (_recordedImpressions.contains(signature)) return;

    if (!_routeIsCurrent ||
        !_appIsForeground ||
        info.visibleFraction < _impressionVisibilityThreshold) {
      _cancelImpressionTimer(signature);
      return;
    }

    if (_impressionTimers.containsKey(signature)) return;
    _impressionTimers[signature] = Timer(_impressionDwellDuration, () {
      _impressionTimers.remove(signature);
      if (!_routeIsCurrent ||
          !_appIsForeground ||
          (_visibleFractions[signature] ?? 0) <
              _impressionVisibilityThreshold ||
          !_recordedImpressions.add(signature)) {
        return;
      }
      unawaited(_recordShown(outfit));
    });
  }

  void _cancelImpressionTimer(String signature) {
    _impressionTimers.remove(signature)?.cancel();
  }

  void _cancelPendingImpressions() {
    for (final timer in _impressionTimers.values) {
      timer.cancel();
    }
    _impressionTimers.clear();
    _visibleFractions.clear();
  }

  Future<void> _recordShown(Outfit outfit) async {
    try {
      await ref
          .read(recommendationHistoryProvider)
          .recordShown(
            itemIds: outfit.itemIds,
            occasion: outfit.occasion.name,
            reason: outfit.reason,
          );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'outfit recommendations',
          context: ErrorDescription('while recording a visible impression'),
        ),
      );
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.errorGeneric)),
      );
    }
  }

  Future<void> _feedback(
    Outfit outfit,
    RecommendationFeedback feedback, {
    int? rating,
  }) async {
    await ref
        .read(recommendationHistoryProvider)
        .recordFeedback(outfit.itemIds, feedback, rating: rating);
    ref.invalidate(suggestionsProvider(_suggestionRequest));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.feedbackThanks)),
    );
  }

  Future<void> _rate(Outfit outfit) async {
    final rating = await showDialog<int>(
      context: context,
      builder: (context) => const _RatingDialog(),
    );
    if (rating != null) {
      await _feedback(outfit, RecommendationFeedback.selected, rating: rating);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final suggestionAsync = ref.watch(suggestionsProvider(_suggestionRequest));
    final savedAsync = ref.watch(outfitsProvider);
    final weather = ref.watch(outfitWeatherProvider);
    final settings = ref.watch(settingsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.outfits),
        actions: [
          IconButton(
            tooltip: strings.buildLook,
            onPressed: () => context.push('/builder'),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.page),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(strings.suggestedLooks)),
                ButtonSegment(value: 1, label: Text(strings.savedLooks)),
              ],
              selected: {_tab},
              onSelectionChanged: (value) => setState(() => _tab = value.first),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Expanded(
            child: _tab == 0
                ? _suggestions(
                    context,
                    strings,
                    suggestionAsync,
                    weather.valueOrNull,
                    settings.temperatureUnit,
                  )
                : _saved(context, strings, savedAsync),
          ),
        ],
      ),
    );
  }

  Widget _suggestions(
    BuildContext context,
    AppLocalizations strings,
    AsyncValue<List<Outfit>> state,
    WeatherInfo? weather,
    TemperatureUnit temperatureUnit,
  ) => ListView(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.page,
      0,
      AppSpacing.page,
      AppSpacing.xxl,
    ),
    children: [
      if (weather != null)
        Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
          ),
          child: Row(
            children: [
              Icon(
                weatherIcon(weather.condition),
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text('${weather.city} · ${weather.condition}')),
              Text(formatTemperature(weather.temperature, temperatureUnit)),
            ],
          ),
        ),
      if (weather != null) const WeatherAttribution(),
      const SizedBox(height: AppSpacing.md),
      SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: Occasion.values.map((occasion) {
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
              child: ChoiceChip(
                label: Text(occasionLabel(strings, occasion)),
                selected: occasion == _occasion,
                onSelected: (_) => setState(() => _occasion = occasion),
              ),
            );
          }).toList(),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Row(
        children: [
          Expanded(
            child: DropdownButtonFormField<RecommendationLocation>(
              initialValue: _location,
              isExpanded: true,
              decoration: InputDecoration(labelText: strings.location),
              items: [
                for (final location in RecommendationLocation.values)
                  DropdownMenuItem(
                    value: location,
                    child: Text(recommendationLocationLabel(strings, location)),
                  ),
              ],
              onChanged: (value) {
                setState(() => _location = value);
                ref.invalidate(suggestionsProvider(_suggestionRequest));
              },
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: DropdownButtonFormField<OutfitEnvironment>(
              initialValue: _environment,
              isExpanded: true,
              decoration: InputDecoration(labelText: strings.environment),
              items: [
                for (final environment in OutfitEnvironment.values)
                  DropdownMenuItem(
                    value: environment,
                    child: Text(outfitEnvironmentLabel(strings, environment)),
                  ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => _environment = value);
                ref.invalidate(suggestionsProvider(_suggestionRequest));
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      state.when(
        loading: () => const SizedBox(
          height: 220,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, stack) => EmptyState(
          title: strings.errorGeneric,
          subtitle: strings.tryAgain,
          action: PrimaryButton(
            expanded: false,
            label: strings.tryAgain,
            onPressed: () =>
                ref.invalidate(suggestionsProvider(_suggestionRequest)),
          ),
        ),
        data: (looks) => looks.isEmpty
            ? EmptyState(
                title: strings.noItems,
                subtitle: strings.noItemsSubtitle,
                action: PrimaryButton(
                  expanded: false,
                  label: strings.addItem,
                  onPressed: () => context.push('/add-item'),
                ),
              )
            : Column(
                children: [
                  ...looks.asMap().entries.map((entry) {
                    final signature = RecommendationHistoryService.signatureFor(
                      entry.value.itemIds,
                    );
                    return VisibilityDetector(
                      key: ValueKey<String>('$_presentationKey-$signature'),
                      onVisibilityChanged: (info) =>
                          _onVisibilityChanged(entry.value, info),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.md),
                        child: _OutfitCard(
                          outfit: entry.value,
                          heroTagPrefix: 'suggestion-${entry.key}',
                          isSuggestion: true,
                          title: strings.suggestedLookNumber(entry.key + 1),
                          onSave: () => _save(entry.value),
                          onTryOn: () => _select(entry.value),
                          onWear: () => _wear(entry.value),
                          onLike: () => _feedback(
                            entry.value,
                            RecommendationFeedback.liked,
                          ),
                          onDislike: () => _feedback(
                            entry.value,
                            RecommendationFeedback.disliked,
                          ),
                          onRate: () => _rate(entry.value),
                        ),
                      ),
                    );
                  }),
                ],
              ),
      ),
    ],
  );

  Widget _saved(
    BuildContext context,
    AppLocalizations strings,
    AsyncValue<List<Outfit>> state,
  ) => state.when(
    loading: () => const Center(child: CircularProgressIndicator()),
    error: (error, stack) => Center(child: Text(strings.errorGeneric)),
    data: (outfits) => outfits.isEmpty
        ? EmptyState(
            title: strings.noSavedLooks,
            subtitle: strings.discoverLook,
            action: PrimaryButton(
              expanded: false,
              label: strings.buildLook,
              onPressed: () => context.push('/builder'),
            ),
          )
        : GridView.builder(
            padding: const EdgeInsets.all(AppSpacing.page),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: AppSpacing.sm,
              mainAxisSpacing: AppSpacing.sm,
              mainAxisExtent: 225,
            ),
            itemCount: outfits.length,
            itemBuilder: (context, index) => _OutfitCard(
              outfit: outfits[index],
              heroTagPrefix: 'saved-$index',
              onDelete: () async {
                await ref
                    .read(wardrobeRepositoryProvider)
                    .deleteOutfit(outfits[index].id);
                ref.invalidate(outfitsProvider);
              },
              onEdit: () =>
                  context.push('/builder?outfitId=${outfits[index].id}'),
            ),
          ),
  );
}

class _OutfitCard extends ConsumerWidget {
  const _OutfitCard({
    required this.outfit,
    required this.heroTagPrefix,
    this.isSuggestion = false,
    this.title,
    this.onSave,
    this.onTryOn,
    this.onWear,
    this.onLike,
    this.onDislike,
    this.onRate,
    this.onDelete,
    this.onEdit,
  });

  final Outfit outfit;
  final String heroTagPrefix;
  final bool isSuggestion;
  final String? title;
  final VoidCallback? onSave;
  final VoidCallback? onTryOn;
  final VoidCallback? onWear;
  final VoidCallback? onLike;
  final VoidCallback? onDislike;
  final VoidCallback? onRate;
  final VoidCallback? onDelete;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context)!;
    final itemList =
        ref.watch(itemsProvider).valueOrNull ?? const <ClothingItem>[];
    final selectedItems = itemList
        .where((item) => outfit.itemIds.contains(item.id))
        .toList();
    final hasUnavailableItem = selectedItems.any((item) => item.inLaundry);
    final reason = outfit.reason.contains('rain')
        ? strings.outfitReasonRain
        : outfit.reason.contains('warm')
        ? strings.outfitReasonWarm
        : outfit.reason.contains('cool')
        ? strings.outfitReasonCool
        : outfit.reason.contains('mild')
        ? strings.outfitReasonMild
        : null;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: isSuggestion ? 150 : 108,
              child: selectedItems.isEmpty
                  ? Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Icon(
                          Icons.checkroom_rounded,
                          color: Theme.of(context).colorScheme.primary,
                          size: 40,
                        ),
                      ),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: selectedItems.map((item) {
                          return SizedBox(
                            width: 76,
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(end: 4),
                              child: Column(
                                children: [
                                  Expanded(
                                    child: ItemArtwork(
                                      item: item,
                                      borderRadius: 14,
                                      iconSize: 28,
                                      heroTag:
                                          'outfit-$heroTagPrefix-item-${item.id}',
                                    ),
                                  ),
                                  Text(
                                    categoryLabel(strings, item.category),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              title ?? outfitNameLabel(strings, outfit.name),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (isSuggestion && reason != null)
              Text(
                reason,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            if (hasUnavailableItem)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(
                  strings.laundryUnavailableMessage,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: Theme.of(context).colorScheme.error),
                ),
              ),
            if (isSuggestion) ...[
              const SizedBox(height: AppSpacing.xs),
              Row(
                children: [
                  IconButton(
                    tooltip: strings.save,
                    onPressed: onSave,
                    icon: const Icon(Icons.bookmark_border_rounded),
                  ),
                  IconButton(
                    tooltip: strings.feedbackLike,
                    onPressed: onLike,
                    icon: const Icon(Icons.thumb_up_outlined),
                  ),
                  IconButton(
                    tooltip: strings.feedbackDislike,
                    onPressed: onDislike,
                    icon: const Icon(Icons.thumb_down_outlined),
                  ),
                  IconButton(
                    tooltip: strings.feedbackRate,
                    onPressed: onRate,
                    icon: const Icon(Icons.star_outline_rounded),
                  ),
                  IconButton(
                    tooltip: strings.tryOn,
                    onPressed: hasUnavailableItem ? null : onTryOn,
                    icon: const Icon(Icons.person_pin_circle_outlined),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: strings.wearToday,
                    onPressed: hasUnavailableItem ? null : onWear,
                    icon: const Icon(Icons.check_circle_outline_rounded),
                  ),
                ],
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: Text(occasionLabel(strings, outfit.occasion)),
                  ),
                  if (onEdit != null)
                    IconButton(
                      tooltip: strings.edit,
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined),
                    ),
                  IconButton(
                    tooltip: strings.delete,
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _RatingDialog extends StatelessWidget {
  const _RatingDialog();

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(strings.feedbackRating),
      content: Wrap(
        alignment: WrapAlignment.center,
        children: List.generate(
          5,
          (index) => IconButton(
            tooltip: '${index + 1}',
            icon: const Icon(Icons.star_rounded),
            onPressed: () => Navigator.of(context).pop(index + 1),
          ),
        ),
      ),
    );
  }
}

class OutfitBuilderScreen extends ConsumerStatefulWidget {
  const OutfitBuilderScreen({this.outfitId, super.key});

  final int? outfitId;

  @override
  ConsumerState<OutfitBuilderScreen> createState() =>
      _OutfitBuilderScreenState();
}

class _OutfitBuilderScreenState extends ConsumerState<OutfitBuilderScreen> {
  final _name = TextEditingController();
  final Map<String, int?> _slots = {
    'top': null,
    'bottom': null,
    'shoes': null,
    'outerwear': null,
    'accessory': null,
    'bag': null,
  };
  Occasion _occasion = Occasion.casual;
  Season _season = Season.spring;
  var _loaded = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _chooseItem(
    String slot,
    ClothingCategory category,
    List<ClothingItem> items,
  ) async {
    final strings = AppLocalizations.of(context)!;
    final candidates = items.where(
      (item) => item.category == category && !item.inLaundry,
    );
    final picked = await showModalBottomSheet<ClothingItem>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            if (candidates.isEmpty) ListTile(title: Text(strings.emptySlot)),
            ...candidates.map(
              (item) => ListTile(
                leading: CircleAvatar(backgroundColor: Color(item.colorValue)),
                title: Text(itemNameLabel(strings, item.name)),
                subtitle: Text(colorLabel(strings, item.color)),
                onTap: () => Navigator.pop(context, item),
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null) setState(() => _slots[slot] = picked.id);
  }

  Future<void> _save() async {
    final ids = _slots.values.whereType<int>().toSet().toList();
    if (ids.isEmpty) return;
    final items = await ref.read(wardrobeRepositoryProvider).getItems();
    if (!mounted) return;
    final unavailable = items.where(
      (item) => ids.contains(item.id) && item.inLaundry,
    );
    if (unavailable.isNotEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)!.laundryUnavailableMessage,
          ),
        ),
      );
      return;
    }
    await ref
        .read(wardrobeRepositoryProvider)
        .saveOutfit(
          Outfit(
            id: widget.outfitId ?? 0,
            name: _name.text.trim().isEmpty
                ? AppLocalizations.of(context)!.discoverLook
                : _name.text.trim(),
            itemIds: ids,
            occasion: _occasion,
            season: _season,
            reason: AppLocalizations.of(context)!.outfitBuilderReason,
            createdAt: DateTime.now(),
          ),
        );
    ref.invalidate(outfitsProvider);
    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final items = ref.watch(itemsProvider);
    final existing = widget.outfitId == null
        ? null
        : ref
              .watch(outfitsProvider)
              .valueOrNull
              ?.where((outfit) => outfit.id == widget.outfitId)
              .firstOrNull;
    if (!_loaded && existing != null && items.valueOrNull != null) {
      _loaded = true;
      _name.text = existing.name;
      _occasion = existing.occasion;
      _season = existing.season;
      final itemList = items.valueOrNull ?? const <ClothingItem>[];
      for (final item in itemList.where(
        (piece) => existing.itemIds.contains(piece.id),
      )) {
        final slot = switch (item.category) {
          ClothingCategory.tops || ClothingCategory.dresses => 'top',
          ClothingCategory.bottoms => 'bottom',
          ClothingCategory.shoes => 'shoes',
          ClothingCategory.outerwear => 'outerwear',
          ClothingCategory.bags => 'bag',
          ClothingCategory.accessories => 'accessory',
        };
        _slots[slot] = item.id;
      }
    }
    final slots = <(String, String, ClothingCategory)>[
      ('top', strings.tops, ClothingCategory.tops),
      ('bottom', strings.bottoms, ClothingCategory.bottoms),
      ('shoes', strings.shoes, ClothingCategory.shoes),
      ('outerwear', strings.outerwear, ClothingCategory.outerwear),
      ('accessory', strings.accessories, ClothingCategory.accessories),
      ('bag', strings.bags, ClothingCategory.bags),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(strings.buildLook)),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text(strings.errorGeneric)),
        data: (available) => ListView(
          padding: const EdgeInsets.all(AppSpacing.page),
          children: [
            TextField(
              controller: _name,
              decoration: InputDecoration(labelText: strings.outfitName),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              strings.outfitPreview,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Container(
              height: AppSpacing.outfitPreviewHeight,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
              ),
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: slots.length,
                separatorBuilder: (context, index) =>
                    const SizedBox(width: AppSpacing.sm),
                itemBuilder: (context, index) {
                  final slot = slots[index];
                  final item = available
                      .where((piece) => piece.id == _slots[slot.$1])
                      .firstOrNull;
                  return SizedBox(
                    width: AppSpacing.outfitSlotWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: item == null
                              ? Container(
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surface,
                                    borderRadius: BorderRadius.circular(
                                      AppSpacing.md,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.add_photo_alternate_outlined,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                )
                              : ItemArtwork(
                                  item: item,
                                  borderRadius: AppSpacing.md,
                                  iconSize: 26,
                                ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          slot.$2,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            const SizedBox(height: AppSpacing.md),
            ...slots.map((slot) {
              final item = available
                  .where((piece) => piece.id == _slots[slot.$1])
                  .firstOrNull;
              return Card(
                child: ListTile(
                  minVerticalPadding: 8,
                  title: Text(slot.$2),
                  subtitle: Text(item?.name ?? strings.emptySlot),
                  trailing: item != null
                      ? IconButton(
                          tooltip: strings.remove,
                          icon: const Icon(Icons.remove_circle_outline_rounded),
                          onPressed: () =>
                              setState(() => _slots[slot.$1] = null),
                        )
                      : const Icon(Icons.add_circle_outline_rounded),
                  onTap: () => _chooseItem(slot.$1, slot.$3, available),
                ),
              );
            }),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<Occasion>(
              initialValue: _occasion,
              decoration: InputDecoration(labelText: strings.occasion),
              items: Occasion.values
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(occasionLabel(strings, value)),
                    ),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _occasion = value ?? Occasion.casual),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<Season>(
              initialValue: _season,
              decoration: InputDecoration(labelText: strings.season),
              items: Season.values
                  .map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(seasonLabel(strings, value)),
                    ),
                  )
                  .toList(),
              onChanged: (value) =>
                  setState(() => _season = value ?? Season.spring),
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(label: strings.saveLook, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
