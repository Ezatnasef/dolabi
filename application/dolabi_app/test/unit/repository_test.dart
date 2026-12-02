import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dolabi/core/services/auth_service.dart';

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

  test('demo Web repositories isolate and persist two accounts', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    const accountA = 'd1111111-1111-4111-8111-111111111111';
    const accountB = 'd2222222-2222-4222-8222-222222222222';
    final repositoryA = DemoPersistentWebRepository(
      preferences: preferences,
      accountId: accountA,
    );
    final repositoryB = DemoPersistentWebRepository(
      preferences: preferences,
      accountId: accountB,
    );

    await repositoryA.saveItem(_item());
    await repositoryB.saveItem(_item().copyWith(name: 'Demo User 2 Shirt'));

    final reopenedA = DemoPersistentWebRepository(
      preferences: preferences,
      accountId: accountA,
    );
    final reopenedB = DemoPersistentWebRepository(
      preferences: preferences,
      accountId: accountB,
    );

    expect((await reopenedA.getItems()).single.name, 'Linen shirt');
    expect((await reopenedB.getItems()).single.name, 'Demo User 2 Shirt');

    await reopenedA.deleteItem((await reopenedA.getItems()).single.id);
    expect(await reopenedA.getItems(), isEmpty);
    expect((await reopenedB.getItems()).single.name, 'Demo User 2 Shirt');
  });

  test(
    'demo auth session persists account choice and isolates identity',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final session = await DemoAuthSession.load(preferences);

      await session.signIn(DemoAuthSession.accountAEmail);
      expect(session.currentUser?.id, DemoAuthSession.accountAId);

      final reopened = await DemoAuthSession.load(preferences);
      expect(reopened.currentUser?.id, DemoAuthSession.accountAId);

      await reopened.signIn(DemoAuthSession.accountBEmail);
      expect(reopened.currentUser?.id, DemoAuthSession.accountBId);

      await reopened.signOut();
      expect(reopened.currentUser, isNull);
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
