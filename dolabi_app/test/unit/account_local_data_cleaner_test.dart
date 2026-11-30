import 'dart:convert';
import 'dart:typed_data';

import 'package:dolabi/core/services/account_local_data_cleaner.dart';
import 'package:dolabi/core/services/local_image_storage.dart';
import 'package:dolabi/core/services/manual_try_on_workflow.dart';
import 'package:dolabi/core/services/web_try_on_image_store.dart';
import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const accountId = 'a1111111-1111-4111-8111-111111111111';

  test('removes only the deleted account local data and reminders', () async {
    SharedPreferences.setMockInitialValues({
      'dolabi_sync_${accountId}_item_local_1': 'remote-item',
      'dolabi_recommendation_history_$accountId': ['history'],
      LocalTryOnResultStore.preferenceKey(accountId): jsonEncode([
        {
          'id': 'result-1',
          'ownerId': accountId,
          'imagePath':
              '/tmp/dolabi_${accountId.replaceAll('-', '')}_try_on_result_1.png',
          'garmentName': 'Blue shirt',
          'createdAt': DateTime(2026, 1, 1).toIso8601String(),
        },
      ]),
      'dolabi_sync_b2222222-2222-4222-8222-222222222222_item_local_1':
          'other-account-item',
      'dolabi_recommendation_history_b2222222-2222-4222-8222-222222222222': [
        'other-history',
      ],
      'dolabi_recommendation_history': ['guest-history'],
    });
    final preferences = await SharedPreferences.getInstance();
    final repository = MemoryWardrobeRepository()
      ..plans.add(
        PlannedOutfit(
          id: 1,
          outfitId: 1,
          date: DateTime(2026, 12, 1),
          notificationId: 42,
        ),
      );
    final cancelled = <int>[];
    final deleted = <String>[];
    final cleaner = AccountLocalDataCleaner(
      accountId: accountId,
      repository: repository,
      preferences: preferences,
      imageStorage: const LocalImageStorage(isWeb: true),
      cancelReminder: (id) async => cancelled.add(id),
      deleteDatabase: (id) async => deleted.add(id),
    );

    await cleaner.delete();

    expect(cancelled, [42]);
    expect(deleted, [accountId]);
    expect(preferences.getKeys(), {
      'dolabi_sync_b2222222-2222-4222-8222-222222222222_item_local_1',
      'dolabi_recommendation_history_b2222222-2222-4222-8222-222222222222',
      'dolabi_recommendation_history',
    });
  });

  test('continues independent cleanup after a reminder failure', () async {
    SharedPreferences.setMockInitialValues({
      'dolabi_recommendation_history_$accountId': ['history'],
    });
    final preferences = await SharedPreferences.getInstance();
    final repository = MemoryWardrobeRepository()
      ..plans.add(
        PlannedOutfit(
          id: 1,
          outfitId: 1,
          date: DateTime(2026, 12, 1),
          notificationId: 42,
        ),
      );
    var databaseDeleted = false;
    final cleaner = AccountLocalDataCleaner(
      accountId: accountId,
      repository: repository,
      preferences: preferences,
      imageStorage: const LocalImageStorage(isWeb: true),
      cancelReminder: (_) async => throw StateError('notification unavailable'),
      deleteDatabase: (_) async => databaseDeleted = true,
    );

    await expectLater(
      cleaner.delete(),
      throwsA(isA<AccountLocalDataCleanupException>()),
    );
    expect(databaseDeleted, isTrue);
    expect(preferences.getKeys(), {
      'dolabi_pending_account_cleanup_$accountId',
    });

    await AccountLocalDataCleaner(
      accountId: accountId,
      repository: repository,
      preferences: preferences,
      imageStorage: const LocalImageStorage(isWeb: true),
      cancelReminder: (_) async {},
      deleteDatabase: (_) async => databaseDeleted = true,
    ).delete();

    expect(preferences.getKeys(), isEmpty);
  });

  test('removes only the deleted account web try-on image', () async {
    final otherAccountId = 'b2222222-2222-4222-8222-222222222222';
    final imageStore = _MemoryWebImageStore();
    final imageKey = LocalTryOnResultStore.webImageKeyFor(accountId, '12345');
    final otherImageKey = LocalTryOnResultStore.webImageKeyFor(
      otherAccountId,
      '54321',
    );
    await imageStore.save(imageKey, Uint8List.fromList([1, 2, 3]));
    await imageStore.save(otherImageKey, Uint8List.fromList([4, 5, 6]));
    SharedPreferences.setMockInitialValues({
      LocalTryOnResultStore.preferenceKey(accountId): jsonEncode([
        {
          'id': '12345',
          'ownerId': accountId,
          'imagePath': LocalTryOnResultStore.webImageReferenceFor(
            accountId,
            '12345',
          ),
          'garmentName': 'Blue shirt',
          'createdAt': DateTime(2026, 1, 1).toIso8601String(),
        },
      ]),
    });
    final preferences = await SharedPreferences.getInstance();
    final cleaner = AccountLocalDataCleaner(
      accountId: accountId,
      repository: MemoryWardrobeRepository(),
      preferences: preferences,
      imageStorage: const LocalImageStorage(isWeb: true),
      cancelReminder: (_) async {},
      deleteDatabase: (_) async {},
      webImageStore: imageStore,
    );

    await cleaner.delete();

    expect(await imageStore.read(imageKey), isNull);
    expect(await imageStore.read(otherImageKey), [4, 5, 6]);
  });
}

class _MemoryWebImageStore implements WebTryOnImageStore {
  final Map<String, Uint8List> _images = {};

  @override
  Future<void> delete(String key) async {
    _images.remove(key);
  }

  @override
  Future<Uint8List?> read(String key) async {
    final bytes = _images[key];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  Future<void> save(String key, Uint8List bytes) async {
    _images[key] = Uint8List.fromList(bytes);
  }
}
