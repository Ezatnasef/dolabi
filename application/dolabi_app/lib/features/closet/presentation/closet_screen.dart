import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/services/local_image_storage.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';

enum _ClosetFilter { all, favorites, laundry }

class ClosetScreen extends ConsumerStatefulWidget {
  const ClosetScreen({super.key});

  @override
  ConsumerState<ClosetScreen> createState() => _ClosetScreenState();
}

class _ClosetScreenState extends ConsumerState<ClosetScreen> {
  final _search = TextEditingController();
  ClothingCategory? _category;
  _ClosetFilter _filter = _ClosetFilter.all;
  String? _color;
  Season? _season;
  String? _style;
  var _grid = true;
  var _sort = 0;
  final Set<int> _selected = {};

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _toggleFavorite(ClothingItem item) async {
    await ref
        .read(wardrobeRepositoryProvider)
        .saveItem(item.copyWith(isFavorite: !item.isFavorite));
    ref.invalidate(itemsProvider);
  }

  void _sortItems(List<ClothingItem> items) {
    switch (_sort) {
      case 1:
        items.sort((a, b) => b.timesWorn.compareTo(a.timesWorn));
      case 2:
        items.sort((a, b) => a.timesWorn.compareTo(b.timesWorn));
      default:
        items.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
  }

  Future<void> _applyBulkAction(String action, List<ClothingItem> items) async {
    final repository = ref.read(wardrobeRepositoryProvider);
    final errors = <Object>[];
    for (final item in items.where((value) => _selected.contains(value.id))) {
      try {
        if (action == 'laundry') {
          await ref
              .read(laundryLifecycleProvider)
              .enterLaundry(item, accountId: ref.read(accountIdProvider));
        } else if (action == 'delete') {
          await repository.deleteItem(item.id);
          if (!kIsWeb) {
            await const LocalImageStorage().deleteImage(item.photoPath);
          }
        }
      } catch (error) {
        errors.add(error);
      }
    }
    setState(_selected.clear);
    ref.invalidate(itemsProvider);
    if (errors.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppLocalizations.of(context)!.errorGeneric} ${errors.first}',
          ),
        ),
      );
    }
  }

  Future<void> _moveSelected(List<ClothingItem> items) async {
    final strings = AppLocalizations.of(context)!;
    final category = await showDialog<ClothingCategory>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(strings.moveCategory),
        children: ClothingCategory.values
            .map(
              (value) => SimpleDialogOption(
                onPressed: () => Navigator.pop(context, value),
                child: Text(categoryLabel(strings, value)),
              ),
            )
            .toList(),
      ),
    );
    if (category == null) return;
    final repository = ref.read(wardrobeRepositoryProvider);
    for (final item in items.where((value) => _selected.contains(value.id))) {
      await repository.saveItem(item.copyWith(category: category));
    }
    setState(_selected.clear);
    ref.invalidate(itemsProvider);
  }

  Future<void> _showFilters(List<ClothingItem> items) async {
    final strings = AppLocalizations.of(context)!;
    var color = _color ?? '';
    var season = _season?.name ?? '';
    var style = _style ?? '';
    final colors = items.map((item) => item.color).toSet().toList()..sort();
    final styles = items.expand((item) => item.styles).toSet().toList()..sort();
    final result = await showDialog<(String, String, String)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(strings.filterStyle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: color,
                decoration: InputDecoration(labelText: strings.filterColor),
                items: [
                  DropdownMenuItem(value: '', child: Text(strings.all)),
                  ...colors.map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(colorLabel(strings, value)),
                    ),
                  ),
                ],
                onChanged: (value) => setDialogState(() => color = value ?? ''),
              ),
              DropdownButtonFormField<String>(
                initialValue: season,
                decoration: InputDecoration(labelText: strings.filterSeason),
                items: [
                  DropdownMenuItem(value: '', child: Text(strings.all)),
                  ...Season.values.map(
                    (value) => DropdownMenuItem(
                      value: value.name,
                      child: Text(seasonLabel(strings, value)),
                    ),
                  ),
                ],
                onChanged: (value) =>
                    setDialogState(() => season = value ?? ''),
              ),
              DropdownButtonFormField<String>(
                initialValue: style,
                decoration: InputDecoration(labelText: strings.filterStyle),
                items: [
                  DropdownMenuItem(value: '', child: Text(strings.all)),
                  ...styles.map(
                    (value) => DropdownMenuItem(
                      value: value,
                      child: Text(styleLabel(strings, value)),
                    ),
                  ),
                ],
                onChanged: (value) => setDialogState(() => style = value ?? ''),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, ('', '', '')),
              child: Text(strings.clearFilters),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, (color, season, style)),
              child: Text(strings.save),
            ),
          ],
        ),
      ),
    );
    if (result != null) {
      setState(() {
        _color = result.$1.isEmpty ? null : result.$1;
        _season = result.$2.isEmpty ? null : Season.values.byName(result.$2);
        _style = result.$3.isEmpty ? null : result.$3;
      });
    }
  }

  void _toggleSelection(int id) {
    setState(() {
      _selected.contains(id) ? _selected.remove(id) : _selected.add(id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final asyncItems = ref.watch(itemsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.closet),
        actions: [
          IconButton(
            tooltip: _grid ? strings.listView : strings.gridView,
            onPressed: () => setState(() => _grid = !_grid),
            icon: Icon(
              _grid ? Icons.view_list_rounded : Icons.grid_view_rounded,
            ),
          ),
          PopupMenuButton<int>(
            tooltip: strings.sortNewest,
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (context) => [
              PopupMenuItem(value: 0, child: Text(strings.sortNewest)),
              PopupMenuItem(value: 1, child: Text(strings.sortMostWorn)),
              PopupMenuItem(value: 2, child: Text(strings.sortLeastWorn)),
            ],
            icon: const Icon(Icons.sort_rounded),
          ),
          IconButton(
            tooltip: strings.filterStyle,
            onPressed: () => _showFilters(asyncItems.valueOrNull ?? const []),
            icon: const Icon(Icons.tune_rounded),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/add-item'),
        icon: const Icon(Icons.add_rounded),
        label: Text(strings.addItem),
      ),
      bottomNavigationBar: _selected.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm),
                child: Row(
                  children: [
                    Text('${_selected.length} ${strings.pieces}'),
                    const Spacer(),
                    IconButton(
                      tooltip: strings.markLaundry,
                      onPressed: () => _applyBulkAction(
                        'laundry',
                        asyncItems.valueOrNull ?? const [],
                      ),
                      icon: const Icon(Icons.local_laundry_service_outlined),
                    ),
                    IconButton(
                      tooltip: strings.moveCategory,
                      onPressed: () =>
                          _moveSelected(asyncItems.valueOrNull ?? const []),
                      icon: const Icon(Icons.category_outlined),
                    ),
                    IconButton(
                      tooltip: strings.delete,
                      onPressed: () => _applyBulkAction(
                        'delete',
                        asyncItems.valueOrNull ?? const [],
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                    ),
                  ],
                ),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.page,
                0,
                AppSpacing.page,
                AppSpacing.sm,
              ),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: strings.searchWardrobe,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: strings.clearFilters,
                          onPressed: () {
                            _search.clear();
                            setState(() {});
                          },
                          icon: const Icon(Icons.close_rounded),
                        ),
                ),
              ),
            ),
            SizedBox(
              height: 46,
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.page,
                ),
                scrollDirection: Axis.horizontal,
                children: [
                  _filterChip(strings.all, _ClosetFilter.all),
                  _filterChip(strings.favorites, _ClosetFilter.favorites),
                  _filterChip(strings.laundry, _ClosetFilter.laundry),
                  const SizedBox(width: AppSpacing.sm),
                  ...ClothingCategory.values.map(
                    (category) => Padding(
                      padding: const EdgeInsetsDirectional.only(
                        end: AppSpacing.sm,
                      ),
                      child: ChoiceChip(
                        label: Text(categoryLabel(strings, category)),
                        selected: _category == category,
                        onSelected: (selected) => setState(
                          () => _category = selected ? category : null,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Expanded(
              child: asyncItems.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stack) =>
                    Center(child: Text(strings.errorGeneric)),
                data: (items) {
                  final filtered = items.where((item) {
                    final query = _search.text.trim().toLowerCase();
                    final matchesSearch =
                        query.isEmpty ||
                        item.name.toLowerCase().contains(query) ||
                        item.color.toLowerCase().contains(query) ||
                        itemNameLabel(
                          strings,
                          item.name,
                        ).toLowerCase().contains(query) ||
                        colorLabel(
                          strings,
                          item.color,
                        ).toLowerCase().contains(query);
                    final matchesCategory =
                        _category == null || item.category == _category;
                    final matchesColor = _color == null || item.color == _color;
                    final matchesSeason =
                        _season == null || item.seasons.contains(_season);
                    final matchesStyle =
                        _style == null || item.styles.contains(_style);
                    final matchesFilter = switch (_filter) {
                      _ClosetFilter.all => true,
                      _ClosetFilter.favorites => item.isFavorite,
                      _ClosetFilter.laundry => item.inLaundry,
                    };
                    return matchesSearch &&
                        matchesCategory &&
                        matchesColor &&
                        matchesSeason &&
                        matchesStyle &&
                        matchesFilter;
                  }).toList();
                  _sortItems(filtered);
                  if (filtered.isEmpty) {
                    return EmptyState(
                      title: strings.noItems,
                      subtitle: strings.noItemsSubtitle,
                      action: PrimaryButton(
                        expanded: false,
                        label: strings.addItem,
                        onPressed: () => context.push('/add-item'),
                      ),
                    );
                  }
                  if (_grid) {
                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.page,
                        0,
                        AppSpacing.page,
                        100,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            crossAxisSpacing: AppSpacing.sm,
                            mainAxisSpacing: AppSpacing.sm,
                            mainAxisExtent: 246,
                          ),
                      itemCount: filtered.length,
                      itemBuilder: (context, index) {
                        final item = filtered[index];
                        return WardrobeItemCard(
                          item: item,
                          selected: _selected.contains(item.id),
                          onTap: _selected.isEmpty
                              ? null
                              : () => _toggleSelection(item.id),
                          onLongPress: () => _toggleSelection(item.id),
                          onFavorite: () => _toggleFavorite(item),
                        );
                      },
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.page,
                      0,
                      AppSpacing.page,
                      100,
                    ),
                    itemCount: filtered.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      return WardrobeItemCard(
                        item: item,
                        compact: true,
                        selected: _selected.contains(item.id),
                        onTap: () => _selected.isEmpty
                            ? context.push('/item/${item.id}')
                            : _toggleSelection(item.id),
                        onLongPress: () => _toggleSelection(item.id),
                        onFavorite: () => _toggleFavorite(item),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterChip(String label, _ClosetFilter filter) => Padding(
    padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
    child: ChoiceChip(
      label: Text(label),
      selected: _filter == filter,
      onSelected: (_) => setState(() => _filter = filter),
    ),
  );
}
