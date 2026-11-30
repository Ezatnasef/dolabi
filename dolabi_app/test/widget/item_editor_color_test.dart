import 'package:dolabi/core/l10n/generated/app_localizations.dart';
import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/features/closet/presentation/closet_screen.dart';
import 'package:dolabi/features/closet/presentation/item_editor_screen.dart';
import 'package:dolabi/providers/app_providers.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  test('HEX colors convert to and from stored ARGB values', () {
    expect(parseHexColor('#12abEF'), 0xff12abef);
    expect(parseHexColor('8012ABEF'), 0x8012abef);
    expect(formatHexColor(0xff12abef), '#12ABEF');
    expect(formatHexColor(0x8012abef), '#8012ABEF');
    expect(parseHexColor('#xyzxyz'), isNull);
  });

  testWidgets('custom spectrum color saves, reopens, edits, and searches', (
    tester,
  ) async {
    final repository = MemoryWardrobeRepository();
    final router = _router(repository);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wardrobeRepositoryProvider.overrideWithValue(repository),
          itemsProvider.overrideWith(
            (ref) => ref.watch(wardrobeRepositoryProvider).getItems(),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('test-open-add-item')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('item-form-name')),
      'Custom shade shirt',
    );
    await tester.ensureVisible(
      find.byKey(const ValueKey('item-color-picker-open')),
    );
    await tester.tap(find.byKey(const ValueKey('item-color-picker-open')));
    await tester.pumpAndSettle();

    final spectrum = find.byKey(const ValueKey('color-picker-spectrum'));
    await tester.dragFrom(
      tester.getTopLeft(spectrum) + const Offset(36, 36),
      const Offset(120, 110),
    );
    await tester.pump();
    expect(
      tester
          .widget<Container>(find.byKey(const ValueKey('color-picker-preview')))
          .decoration,
      isA<BoxDecoration>(),
    );

    await tester.enterText(
      find.byKey(const ValueKey('color-picker-hex')),
      '#12ABEF',
    );
    expect(parseHexColor('#12ABEF'), 0xff12abef);
    await tester.tap(find.byKey(const ValueKey('color-picker-save')));
    await tester.pumpAndSettle();
    expect(find.textContaining('#12ABEF'), findsOneWidget);
    expect(find.byKey(const ValueKey('color-picker-hex')), findsNothing);

    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('item-form-save')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('item-form-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-saved-view-closet')));
    await tester.pumpAndSettle();

    var items = await repository.getItems();
    expect(items, hasLength(1));
    expect(items.single.color, '#12ABEF');
    expect(items.single.colorValue, 0xff12abef);

    router.push('/edit/${items.single.id}');
    await tester.pumpAndSettle();
    expect(find.textContaining('#12ABEF'), findsOneWidget);
    expect(
      (tester
                  .widget<Container>(
                    find.byKey(const ValueKey('item-color-preview')),
                  )
                  .decoration!
              as BoxDecoration)
          .color,
      const Color(0xff12abef),
    );

    await tester.ensureVisible(
      find.byKey(const ValueKey('item-color-picker-open')),
    );
    await tester.tap(find.byKey(const ValueKey('item-color-picker-open')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('color-picker-hex')),
      '#E3912A',
    );
    await tester.tap(find.byKey(const ValueKey('color-picker-save')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('item-form-save')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const ValueKey('item-form-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('item-saved-view-closet')));
    await tester.pumpAndSettle();

    items = await repository.getItems();
    expect(items.single.color, '#E3912A');
    expect(items.single.colorValue, 0xffe3912a);

    final search = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Search your wardrobe',
    );
    await tester.tap(search);
    await tester.enterText(search, 'E3912A');
    await tester.pumpAndSettle();
    expect(find.text('Custom shade shirt'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('existing integer colors remain visible while editing', (
    tester,
  ) async {
    final repository = MemoryWardrobeRepository();
    await repository.saveItem(
      ClothingItem(
        id: 0,
        name: 'Legacy blue',
        category: ClothingCategory.tops,
        color: 'Blue',
        colorValue: 0xff123456,
        seasons: const [Season.spring],
        styles: const ['casual'],
        material: 'Cotton',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    final router = _router(repository);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wardrobeRepositoryProvider.overrideWithValue(repository),
          itemsProvider.overrideWith(
            (ref) => ref.watch(wardrobeRepositoryProvider).getItems(),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('test-open-edit-item')));
    await tester.pumpAndSettle();

    final preview = tester.widget<Container>(
      find.byKey(const ValueKey('item-color-preview')),
    );
    expect(
      (preview.decoration! as BoxDecoration).color,
      const Color(0xff123456),
    );
    expect(find.textContaining('#123456'), findsOneWidget);
  });
}

GoRouter _router(MemoryWardrobeRepository repository) => GoRouter(
  initialLocation: '/home',
  routes: [
    GoRoute(
      path: '/home',
      builder: (context, state) => Scaffold(
        body: Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                key: const ValueKey('test-open-add-item'),
                onPressed: () => context.push('/add'),
                child: const Text('Add item'),
              ),
              TextButton(
                key: const ValueKey('test-open-edit-item'),
                onPressed: () async {
                  final item = (await repository.getItems()).firstOrNull;
                  if (item != null && context.mounted) {
                    context.push('/edit/${item.id}');
                  }
                },
                child: const Text('Edit item'),
              ),
            ],
          ),
        ),
      ),
    ),
    GoRoute(
      path: '/add',
      builder: (context, state) => const ItemEditorScreen(),
    ),
    GoRoute(
      path: '/edit/:id',
      builder: (context, state) =>
          ItemEditorScreen(itemId: int.parse(state.pathParameters['id']!)),
    ),
    GoRoute(path: '/closet', builder: (context, state) => const ClosetScreen()),
  ],
);
