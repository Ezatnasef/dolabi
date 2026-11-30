import 'package:dolabi/shared/models/models.dart';
import 'package:dolabi/shared/widgets/app_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('item detail Hero keeps its matching item identity', (
    tester,
  ) async {
    final item = ClothingItem(
      id: 17,
      name: 'Hero test item',
      category: ClothingCategory.tops,
      color: 'Blue',
      colorValue: 0xff657d9d,
      seasons: const [Season.spring],
      styles: const ['casual'],
      material: 'Cotton',
      createdAt: DateTime(2026, 1, 1),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (context) => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 80,
                    height: 80,
                    child: ItemArtwork(item: item),
                  ),
                  TextButton(
                    key: const ValueKey('open-item-detail'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => Scaffold(
                          body: Center(
                            child: SizedBox(
                              width: 240,
                              height: 240,
                              child: ItemArtwork(item: item),
                            ),
                          ),
                        ),
                      ),
                    ),
                    child: const Text('Open item'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final sourceTag = tester
        .widgetList<Hero>(find.byType(Hero))
        .map((hero) => hero.tag)
        .where((tag) => tag == 'wardrobe-item-17');
    expect(sourceTag, hasLength(1));

    await tester.tap(find.byKey(const ValueKey('open-item-detail')));
    await tester.pumpAndSettle();
    final destinationTags = tester
        .widgetList<Hero>(find.byType(Hero))
        .map((hero) => hero.tag);
    expect(destinationTags, contains('wardrobe-item-17'));
    expect(tester.takeException(), isNull);
  });
}
