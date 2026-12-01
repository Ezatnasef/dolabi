import 'package:dolabi/core/l10n/generated/app_localizations.dart';
import 'package:dolabi/core/services/recommendation_history_service.dart';
import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/features/outfits/presentation/outfits_screen.dart';
import 'package:dolabi/providers/app_providers.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('creates, reopens, edits, and deletes a saved outfit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final repository = MemoryWardrobeRepository();
    final items = [
      _item(1, ClothingCategory.tops, 'Linen top'),
      _item(2, ClothingCategory.tops, 'Replacement top'),
      _item(3, ClothingCategory.bottoms, 'Trousers'),
      _item(4, ClothingCategory.bottoms, 'Replacement trousers'),
      _item(5, ClothingCategory.shoes, 'Sneakers'),
      _item(6, ClothingCategory.outerwear, 'Jacket'),
      _item(7, ClothingCategory.accessories, 'Scarf'),
      _item(8, ClothingCategory.bags, 'Bag'),
    ];
    repository.items.addAll(items);
    final router = _router();
    addTearDown(router.dispose);

    await _pumpApp(tester, repository, router, preferences);
    await tester.tap(find.byTooltip('Build a look'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'QA created outfit');
    await _select(tester, 'Tops', 'Linen top');
    await _select(tester, 'Tops', 'Replacement top');
    await _select(tester, 'Bottoms', 'Trousers');
    await _select(tester, 'Bottoms', 'Replacement trousers');
    await _select(tester, 'Shoes', 'Sneakers');
    await _select(tester, 'Outerwear', 'Jacket');
    await _select(tester, 'Accessories', 'Scarf');
    await _select(tester, 'Bags', 'Bag');

    await tester.tap(find.text('Save look'));
    await tester.pumpAndSettle();

    expect(repository.outfits, hasLength(1));
    final created = repository.outfits.single;
    expect(created.name, 'QA created outfit');
    expect(created.itemIds, unorderedEquals([2, 4, 5, 6, 7, 8]));
    expect(created.itemIds.toSet(), hasLength(created.itemIds.length));

    await tester.tap(find.text('Saved looks'));
    await tester.pumpAndSettle();
    expect(find.text('QA created outfit'), findsOneWidget);

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await _expectSlot(tester, 'Tops', 'Replacement top');
    await _expectSlot(tester, 'Bottoms', 'Replacement trousers');
    await _expectSlot(tester, 'Shoes', 'Sneakers');
    await _expectSlot(tester, 'Outerwear', 'Jacket');
    await _expectSlot(tester, 'Accessories', 'Scarf');
    await _expectSlot(tester, 'Bags', 'Bag');
    await tester.tap(find.byTooltip('Remove').first);
    await tester.pumpAndSettle();
    await _select(tester, 'Tops', 'Linen top');
    await _select(tester, 'Tops', 'Replacement top');
    await tester.tap(find.text('Save look'));
    await tester.pumpAndSettle();

    expect(repository.outfits.single.itemIds, unorderedEquals(created.itemIds));
    expect(repository.items, hasLength(items.length));

    await tester.tap(find.text('Saved looks'));
    await tester.pumpAndSettle();
    expect(find.text('QA created outfit'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(repository.outfits, isEmpty);
    expect(repository.items, hasLength(items.length));
    expect(
      repository.items.map((item) => item.id),
      containsAll(items.map((item) => item.id)),
    );
    expect(find.text('No saved looks yet'), findsOneWidget);
  });

  testWidgets('an empty or cancelled builder does not create an outfit', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final repository = MemoryWardrobeRepository();
    repository.items.add(_item(1, ClothingCategory.tops, 'Linen top'));
    final router = _router();
    addTearDown(router.dispose);

    await _pumpApp(tester, repository, router, preferences);
    await tester.tap(find.byTooltip('Build a look'));
    await tester.pumpAndSettle();
    expect(find.byType(OutfitBuilderScreen), findsOneWidget);
    await tester.tap(find.text('Save look'));
    await tester.pumpAndSettle();
    expect(repository.outfits, isEmpty);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(repository.outfits, isEmpty);
  });
}

GoRouter _router() => GoRouter(
  initialLocation: '/outfits',
  routes: [
    GoRoute(
      path: '/outfits',
      builder: (context, state) => const OutfitsScreen(),
    ),
    GoRoute(
      path: '/builder',
      builder: (context, state) => OutfitBuilderScreen(
        outfitId: int.tryParse(state.uri.queryParameters['outfitId'] ?? ''),
      ),
    ),
  ],
);

Future<void> _pumpApp(
  WidgetTester tester,
  MemoryWardrobeRepository repository,
  GoRouter router,
  SharedPreferences preferences,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wardrobeRepositoryProvider.overrideWithValue(repository),
        sharedPreferencesProvider.overrideWithValue(preferences),
        recommendationHistoryProvider.overrideWith(
          (ref) => RecommendationHistoryService(
            preferences: preferences,
            client: null,
          ),
        ),
        itemsProvider.overrideWith(
          (ref) => ref.watch(wardrobeRepositoryProvider).getItems(),
        ),
        outfitsProvider.overrideWith(
          (ref) => ref.watch(wardrobeRepositoryProvider).getOutfits(),
        ),
        suggestionsProvider.overrideWith((ref, occasion) async => const []),
        outfitWeatherProvider.overrideWith((ref) async => null),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, String slot, String itemName) async {
  await _ensureSlotVisible(tester, slot);
  await tester.tap(_slotTile(tester, slot));
  await tester.pumpAndSettle();
  await tester.tap(find.text(itemName).last);
  await tester.pumpAndSettle();
  expect(
    find.descendant(of: _slotTile(tester, slot), matching: find.text(itemName)),
    findsOneWidget,
  );
}

Future<void> _expectSlot(
  WidgetTester tester,
  String slot,
  String itemName,
) async {
  await _ensureSlotVisible(tester, slot);
  expect(
    find.descendant(of: _slotTile(tester, slot), matching: find.text(itemName)),
    findsOneWidget,
  );
}

Future<void> _ensureSlotVisible(WidgetTester tester, String title) =>
    tester.ensureVisible(_slotTile(tester, title));

Finder _slotTile(WidgetTester tester, String title) =>
    find.widgetWithText(ListTile, title);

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
      createdAt: DateTime(2026, 11, 9),
    );
