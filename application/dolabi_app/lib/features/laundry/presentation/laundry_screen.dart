import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/widgets/app_widgets.dart';

class LaundryScreen extends ConsumerWidget {
  const LaundryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = AppLocalizations.of(context)!;
    final items = ref.watch(itemsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.laundryTitle),
        actions: [
          TextButton(
            onPressed: items.valueOrNull?.any((item) => item.inLaundry) != true
                ? null
                : () async {
                    final lifecycle = ref.read(laundryLifecycleProvider);
                    final accountId = ref.read(accountIdProvider);
                    for (final item in items.valueOrNull!.where(
                      (item) => item.inLaundry,
                    )) {
                      await lifecycle.markClean(item, accountId: accountId);
                    }
                    ref.invalidate(itemsProvider);
                  },
            child: Text(strings.markClean),
          ),
        ],
      ),
      body: items.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(child: Text(strings.errorGeneric)),
        data: (all) {
          final dirty = all.where((item) => item.inLaundry).toList();
          if (dirty.isEmpty) {
            return EmptyState(
              title: strings.emptyLaundry,
              subtitle: strings.wearToday,
              action: FilledButton.tonalIcon(
                onPressed: () => context.go('/closet'),
                icon: const Icon(Icons.checkroom_rounded),
                label: Text(strings.closet),
              ),
            );
          }
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.page),
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(AppSpacing.cardRadius),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.local_laundry_service_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text('${dirty.length} ${strings.itemsInLaundry}'),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              ...dirty.map(
                (item) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Column(
                    children: [
                      WardrobeItemCard(
                        item: item,
                        compact: true,
                        onTap: () => context.push('/item/${item.id}'),
                        onFavorite: () async {
                          await ref
                              .read(wardrobeRepositoryProvider)
                              .saveItem(
                                item.copyWith(isFavorite: !item.isFavorite),
                              );
                          ref.invalidate(itemsProvider);
                        },
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton.icon(
                          onPressed: () async {
                            await ref
                                .read(laundryLifecycleProvider)
                                .markClean(
                                  item,
                                  accountId: ref.read(accountIdProvider),
                                );
                            ref.invalidate(itemsProvider);
                          },
                          icon: const Icon(Icons.check_circle_outline),
                          label: Text(strings.markItemClean),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
