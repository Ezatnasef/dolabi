import 'package:dolabi/core/l10n/generated/app_localizations.dart';
import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/features/closet/presentation/closet_screen.dart';
import 'package:dolabi/providers/app_providers.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'closet keeps navigation and item controls accessible on a short screen',
    (tester) async {
      tester.view.physicalSize = const Size(390, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repository = MemoryWardrobeRepository();
      for (var index = 0; index < 12; index++) {
        await repository.saveItem(
          ClothingItem(
            id: 0,
            name: 'Piece $index',
            category: ClothingCategory.tops,
            color: 'Blue',
            colorValue: 0xff657d9d,
            seasons: const [Season.spring],
            styles: const ['casual'],
            material: 'Cotton',
            createdAt: DateTime(2026, 1, index + 1),
          ),
        );
      }

      await tester.pumpWidget(
        ProviderScope(
          overrides: [wardrobeRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: const ClosetScreen(),
              bottomNavigationBar: NavigationBar(
                selectedIndex: 1,
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    label: 'Home',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.checkroom_outlined),
                    label: 'Closet',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.add_circle_outline),
                    label: 'Add',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    label: 'Profile',
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(AppBar).first,
          matching: find.text('Closet'),
        ),
        findsOneWidget,
      );
      expect(find.text('Search your wardrobe'), findsOneWidget);
      expect(find.text('Piece 11'), findsOneWidget);

      Navigator.of(tester.element(find.byType(ClosetScreen))).push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Item detail')),
        ),
      );
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('Item detail'))).pop();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ClosetScreen), findsOneWidget);

      final closetScrollable = find
          .byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          )
          .first;
      await tester.drag(closetScrollable, const Offset(0, -1000));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Piece 0'), findsOneWidget);

      tester.view.physicalSize = const Size(320, 480);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(AppBar).first,
          matching: find.text('Closet'),
        ),
        findsOneWidget,
      );
      expect(find.text('Search your wardrobe'), findsOneWidget);
    },
  );

  testWidgets('closet shows loaded pieces and category filters', (
    tester,
  ) async {
    final repository = MemoryWardrobeRepository();
    await repository.saveItem(
      ClothingItem(
        id: 0,
        name: 'Linen shirt',
        category: ClothingCategory.tops,
        color: 'Ivory',
        colorValue: 0xFFEDE7D8,
        seasons: const [Season.spring],
        styles: const ['casual'],
        material: 'Linen',
        createdAt: DateTime(2026, 1, 1),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [wardrobeRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ClosetScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Closet'), findsOneWidget);
    expect(find.text('Linen shirt'), findsOneWidget);
    expect(find.text('Tops'), findsNWidgets(2));
  });
}
