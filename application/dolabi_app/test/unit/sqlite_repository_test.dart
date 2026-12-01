import 'dart:io';

import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late SqliteWardrobeRepository repository;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    repository = await SqliteWardrobeRepository.openAt(inMemoryDatabasePath);
  });

  tearDown(() async => repository.close());

  test('upgrades a version 2 database and creates the native outbox', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dolabi-outbox-upgrade-',
    );
    final path = '${directory.path}/old_v2.db';
    try {
      final oldDb = await openDatabase(
        path,
        version: 2,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE clothing_items (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              category TEXT NOT NULL,
              color TEXT NOT NULL,
              color_value INTEGER NOT NULL,
              seasons TEXT NOT NULL,
              styles TEXT NOT NULL,
              material TEXT NOT NULL,
              brand TEXT,
              notes TEXT,
              times_worn INTEGER NOT NULL DEFAULT 0,
              is_favorite INTEGER NOT NULL DEFAULT 0,
              in_laundry INTEGER NOT NULL DEFAULT 0,
              created_at INTEGER NOT NULL
            )
          ''');
        },
      );
      await oldDb.close();

      final upgraded = await SqliteWardrobeRepository.openAt(path);
      await upgraded.replaceSyncOutboxOperation(
        id: 'itemUpsert_2',
        kind: 'itemUpsert',
        entityId: 2,
        payload: '{}',
      );
      expect(await upgraded.getSyncOutbox(), hasLength(1));
      await upgraded.close();
    } finally {
      await directory.delete(recursive: true);
    }
  });

  test('native outbox persists operations across database reopen', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dolabi-native-outbox-',
    );
    final path = '${directory.path}/dolabi_outbox.db';
    SqliteWardrobeRepository? first;
    SqliteWardrobeRepository? reopened;
    try {
      first = await SqliteWardrobeRepository.openAt(path);
      await first.replaceSyncOutboxOperation(
        id: 'itemUpsert_7',
        kind: 'itemUpsert',
        entityId: 7,
        payload: '{}',
      );
      await first.close();
      first = null;

      reopened = await SqliteWardrobeRepository.openAt(path);
      final operations = await reopened.getSyncOutbox();
      expect(operations, hasLength(1));
      expect(operations.single.id, 'itemUpsert_7');
      expect(operations.single.entityId, 7);
    } finally {
      await first?.close();
      await reopened?.close();
      await directory.delete(recursive: true);
    }
  });

  test('native outbox coalesces upsert and delete for one entity', () async {
    await repository.replaceSyncOutboxOperation(
      id: 'itemUpsert_5',
      kind: 'itemUpsert',
      entityId: 5,
      payload: '{}',
    );
    await repository.replaceSyncOutboxOperation(
      id: 'itemDelete_5',
      kind: 'itemDelete',
      entityId: 5,
      payload: '{}',
    );
    expect(await repository.getSyncOutbox(), hasLength(1));
    expect((await repository.getSyncOutbox()).single.kind, 'itemDelete');

    await repository.replaceSyncOutboxOperation(
      id: 'itemUpsert_5',
      kind: 'itemUpsert',
      entityId: 5,
      payload: '{}',
    );
    expect(await repository.getSyncOutbox(), hasLength(1));
    expect((await repository.getSyncOutbox()).single.kind, 'itemUpsert');
  });

  test('native outbox removes only confirmed operations', () async {
    await repository.replaceSyncOutboxOperation(
      id: 'planUpsert_9',
      kind: 'planUpsert',
      entityId: 9,
      payload: '{}',
    );
    await repository.replaceSyncOutboxOperation(
      id: 'itemUpsert_10',
      kind: 'itemUpsert',
      entityId: 10,
      payload: '{}',
    );

    await repository.removeSyncOutboxOperation('planUpsert_9');
    final remaining = await repository.getSyncOutbox();
    expect(remaining, hasLength(1));
    expect(remaining.single.id, 'itemUpsert_10');
  });

  test(
    'native outbox survives malformed payload and partial flush state',
    () async {
      await repository.replaceSyncOutboxOperation(
        id: 'outfitUpsert_11',
        kind: 'outfitUpsert',
        entityId: 11,
        payload: '{malformed',
      );
      await repository.replaceSyncOutboxOperation(
        id: 'profileUpsert_1',
        kind: 'profileUpsert',
        entityId: 1,
        payload: '{}',
      );

      final operations = await repository.getSyncOutbox();
      expect(operations, hasLength(2));
      await repository.removeSyncOutboxOperation('outfitUpsert_11');
      expect(await repository.getSyncOutbox(), hasLength(1));
    },
  );

  test(
    'account databases keep pending queues isolated after account switch',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'dolabi-outbox-accounts-',
      );
      const accountA = 'd4444444-4444-4444-8444-444444444444';
      const accountB = 'e5555555-5555-4555-8555-555555555555';
      SqliteWardrobeRepository? repositoryA;
      SqliteWardrobeRepository? repositoryB;
      try {
        repositoryA = await SqliteWardrobeRepository.openForAccount(
          accountA,
          directory: directory,
        );
        repositoryB = await SqliteWardrobeRepository.openForAccount(
          accountB,
          directory: directory,
        );

        await repositoryA.replaceSyncOutboxOperation(
          id: 'itemUpsert_a',
          kind: 'itemUpsert',
          entityId: 100,
          payload: '{}',
        );
        await repositoryB.replaceSyncOutboxOperation(
          id: 'itemUpsert_b',
          kind: 'itemUpsert',
          entityId: 200,
          payload: '{}',
        );

        expect((await repositoryA.getSyncOutbox()).single.entityId, 100);
        expect((await repositoryB.getSyncOutbox()).single.entityId, 200);
        await repositoryA.clearSyncOutbox();
        expect(await repositoryA.getSyncOutbox(), isEmpty);
        expect(await repositoryB.getSyncOutbox(), hasLength(1));
      } finally {
        await repositoryA?.close();
        await repositoryB?.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test('round-trips an item and updates its flags', () async {
    final id = await repository.saveItem(_item());
    final stored = (await repository.getItems()).single;
    expect(stored.id, id);
    expect(stored.seasons, [Season.spring, Season.autumn]);

    await repository.saveItem(
      stored.copyWith(isFavorite: true, inLaundry: true),
    );
    final updated = (await repository.getItems()).single;
    expect(updated.isFavorite, isTrue);
    expect(updated.inLaundry, isTrue);

    await repository.deleteItem(id);
    expect(await repository.getItems(), isEmpty);
  });

  test('persists outfits, plans, profile, and settings', () async {
    final itemId = await repository.saveItem(_item());
    final bagId = await repository.saveItem(
      _item().copyWith(category: ClothingCategory.bags),
    );
    final accessoryId = await repository.saveItem(
      _item().copyWith(category: ClothingCategory.accessories),
    );
    final outfitId = await repository.saveOutfit(
      Outfit(
        id: 0,
        name: 'Easy day',
        itemIds: [itemId, bagId, accessoryId],
        occasion: Occasion.casual,
        season: Season.spring,
        reason: 'Light layers',
        createdAt: DateTime(2026, 1, 1),
      ),
    );
    final persistedOutfit = (await repository.getOutfits()).single;
    expect(persistedOutfit.itemIds, [itemId, bagId, accessoryId]);
    expect(persistedOutfit.id, outfitId);
    final persistedItems = await repository.getItems();
    expect(
      persistedItems
          .where((item) => persistedOutfit.itemIds.contains(item.id))
          .map((item) => item.category),
      unorderedEquals([
        ClothingCategory.tops,
        ClothingCategory.bags,
        ClothingCategory.accessories,
      ]),
    );

    await repository.savePlan(
      PlannedOutfit(
        id: 0,
        outfitId: outfitId,
        date: DateTime(2026, 3, 10),
        notificationId: 99,
      ),
    );
    expect((await repository.getPlans()).single.notificationId, 99);

    await repository.saveProfile(
      const UserProfile(
        name: 'Sam',
        city: 'Cairo',
        stylePreferences: ['casual'],
      ),
    );
    expect((await repository.getProfile()).name, 'Sam');

    await repository.saveSettings(
      const AppSettings(
        theme: ThemeChoice.dark,
        localeCode: 'ar',
        temperatureUnit: TemperatureUnit.fahrenheit,
        notificationsEnabled: false,
      ),
    );
    final settings = await repository.getSettings();
    expect(settings.theme, ThemeChoice.dark);
    expect(settings.localeCode, 'ar');
    expect(settings.notificationsEnabled, isFalse);
  });

  test(
    'deleting a garment preserves the outfit and removes its link',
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

  test(
    'guest and authenticated account databases stay isolated on disk',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'dolabi-account-isolation-',
      );
      const accountAId = 'a1111111-1111-4111-8111-111111111111';
      const accountBId = 'b2222222-2222-4222-8222-222222222222';
      SqliteWardrobeRepository? guest;
      SqliteWardrobeRepository? accountA;
      SqliteWardrobeRepository? accountB;
      SqliteWardrobeRepository? reopenedGuest;
      SqliteWardrobeRepository? reopenedAccountA;
      SqliteWardrobeRepository? reopenedAccountB;

      try {
        guest = await SqliteWardrobeRepository.openForAccount(
          null,
          directory: directory,
        );
        accountA = await SqliteWardrobeRepository.openForAccount(
          accountAId,
          directory: directory,
        );
        accountB = await SqliteWardrobeRepository.openForAccount(
          accountBId,
          directory: directory,
        );

        final guestItemId = await guest.saveItem(
          _item().copyWith(name: 'Guest'),
        );
        final accountAItemId = await accountA.saveItem(
          _item().copyWith(name: 'Account A'),
        );
        final accountBItemId = await accountB.saveItem(
          _item().copyWith(name: 'Account B'),
        );
        await guest.saveProfile(const UserProfile(name: 'Guest profile'));
        await accountA.saveProfile(
          const UserProfile(name: 'Account A profile'),
        );
        await accountB.saveProfile(
          const UserProfile(name: 'Account B profile'),
        );

        for (final entry in [
          (repository: guest, itemId: guestItemId, name: 'Guest outfit'),
          (repository: accountA, itemId: accountAItemId, name: 'A outfit'),
          (repository: accountB, itemId: accountBItemId, name: 'B outfit'),
        ]) {
          await entry.repository.saveOutfit(
            Outfit(
              id: 0,
              name: entry.name,
              itemIds: [entry.itemId],
              occasion: Occasion.casual,
              season: Season.spring,
              reason: '',
              createdAt: DateTime(2026, 1, 1),
            ),
          );
        }

        await guest.close();
        guest = null;
        await accountA.close();
        accountA = null;
        await accountB.close();
        accountB = null;

        reopenedGuest = await SqliteWardrobeRepository.openForAccount(
          null,
          directory: directory,
        );
        reopenedAccountA = await SqliteWardrobeRepository.openForAccount(
          accountAId,
          directory: directory,
        );
        reopenedAccountB = await SqliteWardrobeRepository.openForAccount(
          accountBId,
          directory: directory,
        );

        expect((await reopenedGuest.getItems()).single.name, 'Guest');
        expect((await reopenedGuest.getProfile()).name, 'Guest profile');
        expect((await reopenedGuest.getOutfits()).single.name, 'Guest outfit');
        expect((await reopenedAccountA.getItems()).single.name, 'Account A');
        expect((await reopenedAccountA.getProfile()).name, 'Account A profile');
        expect((await reopenedAccountA.getOutfits()).single.name, 'A outfit');
        expect((await reopenedAccountB.getItems()).single.name, 'Account B');
        expect((await reopenedAccountB.getProfile()).name, 'Account B profile');
        expect((await reopenedAccountB.getOutfits()).single.name, 'B outfit');
      } finally {
        await guest?.close();
        await accountA?.close();
        await accountB?.close();
        await reopenedGuest?.close();
        await reopenedAccountA?.close();
        await reopenedAccountB?.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test('deleting an account database preserves guest data', () async {
    final directory = await Directory.systemTemp.createTemp(
      'dolabi-account-delete-',
    );
    const accountId = 'c3333333-3333-4333-8333-333333333333';
    SqliteWardrobeRepository? guest;
    SqliteWardrobeRepository? account;
    try {
      guest = await SqliteWardrobeRepository.openForAccount(
        null,
        directory: directory,
      );
      account = await SqliteWardrobeRepository.openForAccount(
        accountId,
        directory: directory,
      );
      await guest.saveItem(_item().copyWith(name: 'Guest garment'));
      await account.saveItem(_item().copyWith(name: 'Account garment'));

      final accountPath =
          '${directory.path}${Platform.pathSeparator}'
          '${SqliteWardrobeRepository.databaseFileNameForAccount(accountId)}';
      await account.deleteAccountDatabase();
      account = null;

      expect(await File(accountPath).exists(), isFalse);
      expect((await guest.getItems()).single.name, 'Guest garment');
    } finally {
      await guest?.close();
      await account?.close();
      await directory.delete(recursive: true);
    }
  });

  test('guest database cannot be deleted with account cleanup API', () async {
    await expectLater(
      repository.deleteAccountDatabase(),
      throwsA(isA<StateError>()),
    );
    await repository.saveItem(_item());
    expect(await repository.getItems(), hasLength(1));
  });

  test('account database names require safe UUID identifiers', () {
    expect(
      SqliteWardrobeRepository.databaseFileNameForAccount(null),
      'dolabi_wardrobe.db',
    );
    expect(
      SqliteWardrobeRepository.databaseFileNameForAccount(
        'A1111111-1111-4111-8111-111111111111',
      ),
      'dolabi_wardrobe_a1111111-1111-4111-8111-111111111111.db',
    );
    expect(
      () => SqliteWardrobeRepository.databaseFileNameForAccount('..\\wardrobe'),
      throwsArgumentError,
    );
  });
}

ClothingItem _item() => ClothingItem(
  id: 0,
  name: 'Linen shirt',
  category: ClothingCategory.tops,
  color: 'Ivory',
  colorValue: 0xFFEDE7D8,
  seasons: const [Season.spring, Season.autumn],
  styles: const ['casual', 'smart'],
  material: 'Linen',
  createdAt: DateTime(2026, 1, 1),
);
