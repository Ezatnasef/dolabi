import 'package:dolabi/core/l10n/generated/app_localizations.dart';
import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/features/outfits/presentation/outfits_screen.dart';
import 'package:dolabi/providers/app_providers.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets(
    'loads, replaces, removes, and saves a bag independently of accessories',
    (tester) async {
      final repository = MemoryWardrobeRepository();
      final items = [
        _item(1, ClothingCategory.tops, 'Linen top'),
        _item(2, ClothingCategory.bottoms, 'Trousers'),
        _item(3, ClothingCategory.accessories, 'Silk scarf'),
        _item(4, ClothingCategory.bags, 'Everyday bag'),
        _item(5, ClothingCategory.bags, 'Replacement bag'),
        _item(6, ClothingCategory.accessories, 'Alternative scarf'),
        _item(7, ClothingCategory.tops, 'Replacement top'),
      ];
      final saved = Outfit(
        id: 42,
        name: 'Saved outfit',
        itemIds: [1, 2, 4, 3],
        occasion: Occasion.casual,
        season: Season.spring,
        reason: 'Existing combination',
        createdAt: DateTime(2026, 11, 8),
      );
      repository.items.addAll(items);
      repository.outfits.add(saved);

      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => Scaffold(
              body: TextButton(
                onPressed: () => context.push('/builder?outfitId=42'),
                child: const Text('Edit existing'),
              ),
            ),
          ),
          GoRoute(
            path: '/builder',
            builder: (context, state) => OutfitBuilderScreen(
              outfitId: int.parse(state.uri.queryParameters['outfitId']!),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            wardrobeRepositoryProvider.overrideWithValue(repository),
            itemsProvider.overrideWith((ref) async => items),
            outfitsProvider.overrideWith((ref) async => [saved]),
          ],
          child: MaterialApp.router(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          ),
        ),
      );
      await tester.tap(find.text('Edit existing'));
      await tester.pumpAndSettle();

      await _ensureSlotVisible(tester, 'Bags');
      expect(_slotTile(tester, 'Bags'), findsOneWidget);
      expect(_slotTile(tester, 'Accessories'), findsOneWidget);
      expect(
        find.descendant(
          of: _slotTile(tester, 'Bags'),
          matching: find.text('Everyday bag'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _slotTile(tester, 'Accessories'),
          matching: find.text('Silk scarf'),
        ),
        findsOneWidget,
      );

      await _tapSlot(tester, 'Tops');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replacement top'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: _slotTile(tester, 'Tops'),
          matching: find.byTooltip('Remove'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: _slotTile(tester, 'Tops'),
          matching: find.text('Choose a piece'),
        ),
        findsOneWidget,
      );
      await _tapSlot(tester, 'Tops');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replacement top'));
      await tester.pumpAndSettle();

      await _tapSlot(tester, 'Accessories');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Alternative scarf'));
      await tester.pumpAndSettle();

      await _tapSlot(tester, 'Bags');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replacement bag'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: _slotTile(tester, 'Bags'),
          matching: find.text('Replacement bag'),
        ),
        findsOneWidget,
      );

      await tester.tap(
        find.descendant(
          of: _slotTile(tester, 'Bags'),
          matching: find.byTooltip('Remove'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: _slotTile(tester, 'Bags'),
          matching: find.text('Choose a piece'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _slotTile(tester, 'Accessories'),
          matching: find.text('Alternative scarf'),
        ),
        findsOneWidget,
      );

      await _tapSlot(tester, 'Bags');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Replacement bag'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save look'));
      await tester.pumpAndSettle();

      final result = repository.outfits.single;
      expect(result.id, 42);
      expect(result.itemIds, unorderedEquals([2, 5, 6, 7]));
      expect(result.itemIds.toSet(), hasLength(result.itemIds.length));
    },
  );
}

Finder _slotTile(WidgetTester tester, String title) =>
    find.widgetWithText(ListTile, title);

Future<void> _ensureSlotVisible(WidgetTester tester, String title) =>
    tester.scrollUntilVisible(
      _slotTile(tester, title),
      300,
      scrollable: find.byType(Scrollable).first,
    );

Future<void> _tapSlot(WidgetTester tester, String title) async {
  await _ensureSlotVisible(tester, title);
  await tester.tap(_slotTile(tester, title));
}

ClothingItem _item(int id, ClothingCategory category, String name) =>
    ClothingItem(
      id: id,
      name: name,
      category: category,
      color: 'Blue',
      colorValue: 0xff657d9d,
      seasons: const [Season.spring],
      styles: const ['casual'],
      material: 'Cotton',
      createdAt: DateTime(2026, 11, 8),
    );
