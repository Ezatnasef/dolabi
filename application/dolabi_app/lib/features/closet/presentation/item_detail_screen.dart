import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/services/local_image_storage.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';

class ItemDetailScreen extends ConsumerWidget {
  const ItemDetailScreen({required this.itemId, super.key});

  final int itemId;

  Future<void> _wear(WidgetRef ref, ClothingItem item) async {
    if (item.inLaundry) return;
    await ref
        .read(wardrobeRepositoryProvider)
        .saveItem(
          item.copyWith(
            timesWorn: item.timesWorn + 1,
            lastWornAt: DateTime.now(),
            inLaundry: false,
            clearLaundry: true,
          ),
        );
    ref.invalidate(itemsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context)!;
    final items = ref.watch(itemsProvider);
    final item = items.valueOrNull
        ?.where((value) => value.id == itemId)
        .firstOrNull;
    if (items.isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (items.hasError || item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: EmptyState(
          title: strings.errorGeneric,
          subtitle: strings.noItemsSubtitle,
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(itemNameLabel(strings, item.name)),
        actions: [
          IconButton(
            tooltip: strings.edit,
            onPressed: () => context.push('/edit-item/${item.id}'),
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: strings.delete,
            onPressed: () async {
              final confirm = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  content: Text(strings.deleteConfirm),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: Text(strings.cancel),
                    ),
                    TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: Text(strings.delete),
                    ),
                  ],
                ),
              );
              if (confirm == true) {
                try {
                  await ref
                      .read(wardrobeRepositoryProvider)
                      .deleteItem(item.id);
                  ref.invalidate(itemsProvider);
                  await const LocalImageStorage().deleteImage(item.photoPath);
                  if (context.mounted) context.pop();
                } catch (error) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '${AppLocalizations.of(context)!.errorGeneric} $error',
                        ),
                      ),
                    );
                  }
                }
              }
            },
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.page,
          0,
          AppSpacing.page,
          AppSpacing.xxl,
        ),
        children: [
          SizedBox(
            height: 340,
            child: ItemArtwork(item: item, borderRadius: AppSpacing.cardRadius),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            itemNameLabel(strings, item.name),
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              _tag(context, categoryLabel(strings, item.category)),
              _tag(context, colorLabel(strings, item.color)),
              for (final season in item.seasons)
                _tag(context, seasonLabel(strings, season)),
              for (final style in item.styles)
                _tag(context, styleLabel(strings, style)),
              _tag(context, materialLabel(strings, item.material)),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: [
                  Expanded(
                    child: _Metric(
                      value: item.timesWorn.toString(),
                      label: strings.wornCount(item.timesWorn),
                    ),
                  ),
                  Expanded(
                    child: _Metric(
                      value: item.lastWornAt == null
                          ? '—'
                          : DateFormat.yMMMd().format(item.lastWornAt!),
                      label: strings.planner,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.favorites),
            value: item.isFavorite,
            onChanged: (value) async {
              await ref
                  .read(wardrobeRepositoryProvider)
                  .saveItem(item.copyWith(isFavorite: value));
              ref.invalidate(itemsProvider);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.onLaundry),
            value: item.inLaundry,
            onChanged: (value) async {
              final lifecycle = ref.read(laundryLifecycleProvider);
              final accountId = ref.read(accountIdProvider);
              if (value) {
                await lifecycle.enterLaundry(
                  item,
                  accountId: accountId,
                  notificationTitle: strings.laundryNotificationTitle,
                  notificationBody: strings.laundryNotificationBody(item.name),
                );
              } else {
                await lifecycle.markClean(item, accountId: accountId);
              }
              ref.invalidate(itemsProvider);
            },
          ),
          if (item.inLaundry) ...[
            Card(
              child: ListTile(
                leading: const Icon(Icons.schedule_outlined),
                title: Text(strings.laundryStartedAt),
                subtitle: Text(
                  item.laundryStartedAt == null
                      ? '—'
                      : DateFormat.yMMMd().add_jm().format(
                          item.laundryStartedAt!.toLocal(),
                        ),
                ),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.event_available_outlined),
                title: Text(strings.expectedAvailableAt),
                subtitle: Text(
                  item.expectedAvailableAt == null
                      ? '—'
                      : item.laundryTimeExpired
                      ? strings.laundryReadyNow
                      : DateFormat.yMMMd().add_jm().format(
                          item.expectedAvailableAt!.toLocal(),
                        ),
                ),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: () async {
                final lifecycle = ref.read(laundryLifecycleProvider);
                await lifecycle.markClean(
                  item,
                  accountId: ref.read(accountIdProvider),
                );
                ref.invalidate(itemsProvider);
              },
              icon: const Icon(Icons.check_circle_outline),
              label: Text(strings.markItemClean),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: strings.wearToday,
            onPressed: item.inLaundry
                ? () => ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(strings.laundryUnavailableMessage)),
                  )
                : () => _wear(ref, item),
            icon: Icons.check_rounded,
          ),
          const SizedBox(height: AppSpacing.lg),
          SectionHeading(title: strings.savedLooks),
          ref
              .watch(outfitsProvider)
              .when(
                loading: () => const LinearProgressIndicator(),
                error: (error, stack) => Text(strings.errorGeneric),
                data: (outfits) {
                  final matches = outfits.where(
                    (outfit) => outfit.itemIds.contains(item.id),
                  );
                  return matches.isEmpty
                      ? Text(strings.noSavedLooks)
                      : Wrap(
                          spacing: AppSpacing.sm,
                          children: matches
                              .map(
                                (outfit) => Chip(
                                  label: Text(
                                    outfitNameLabel(strings, outfit.name),
                                  ),
                                ),
                              )
                              .toList(),
                        );
                },
              ),
        ],
      ),
    );
  }

  Widget _tag(BuildContext context, String value) => Chip(label: Text(value));
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      Text(
        label,
        maxLines: 2,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );
}
