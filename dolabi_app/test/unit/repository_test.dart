import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late MemoryWardrobeRepository repository;

  setUp(() => repository = MemoryWardrobeRepository());

  test('saves, updates, and deletes wardrobe items', () async {
    final id = await repository.saveItem(_item());
    expect(id, 1);
    expect((await repository.getItems()).single.name, 'Linen shirt');

    final saved = (await repository.getItems()).single;
    await repository.saveItem(saved.copyWith(isFavorite: true));
    expect((await repository.getItems()).single.isFavorite, isTrue);

    await repository.deleteItem(id);
    expect(await repository.getItems(), isEmpty);
  });

  test('saves outfit links and planned outfit dates', () async {
    final itemId = await repository.saveItem(_item());
    final outfitId = await repository.saveOutfit(
      Outfit(
        id: 0,
        name: 'Easy day',
        itemIds: [itemId],
        occasion: Occasion.casual,
        season: Season.spring,
        reason: 'Light layers',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    expect((await repository.getOutfits()).single.itemIds, [itemId]);

    await repository.savePlan(
      PlannedOutfit(id: 0, outfitId: outfitId, date: DateTime(2026, 3, 10)),
    );
    expect((await repository.getPlans()).single.outfitId, outfitId);
  });

  test(
    'deleting a garment preserves outfits and removes only its link',
    () async {
      final deletedItemId = await repository.saveItem(_item());
      final retainedItemId = await repository.saveItem(
        _item().copyWith(name: 'Cotton trousers'),
      );
      final outfitId = await repository.saveOutfit(
        Outfit(
          id: 0,
          name: 'Easy day',
          itemIds: [deletedItemId, retainedItemId],
          occasion: Occasion.casual,
          season: Season.spring,
          reason: 'Light layers',
          createdAt: DateTime(2026, 1, 1),
        ),
      );

      await repository.deleteItem(deletedItemId);

      final outfit = (await repository.getOutfits()).single;
      expect(outfit.id, outfitId);
      expect(outfit.itemIds, [retainedItemId]);
    },
  );
}

ClothingItem _item() => ClothingItem(
  id: 0,
  name: 'Linen shirt',
  category: ClothingCategory.tops,
  color: 'Ivory',
  colorValue: 0xFFEDE7D8,
  seasons: const [Season.spring],
  styles: const ['casual'],
  material: 'Linen',
  createdAt: DateTime(2026, 1, 1),
);
