import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/closet/data/wardrobe_repository.dart';
import 'local_image_storage.dart';
import 'manual_try_on_workflow.dart';
import 'reminder_service.dart';
import 'web_try_on_image_store.dart';

typedef CancelReminder = Future<void> Function(int id);
typedef DeleteAccountDatabase = Future<void> Function(String accountId);

class AccountLocalDataCleaner {
  const AccountLocalDataCleaner({
    required this.accountId,
    required this.repository,
    required this.preferences,
    required this.imageStorage,
    required this.cancelReminder,
    required this.deleteDatabase,
    this.webImageStore,
  });

  final String accountId;
  final WardrobeRepository repository;
  final SharedPreferences preferences;
  final LocalImageStorage imageStorage;
  final CancelReminder cancelReminder;
  final DeleteAccountDatabase deleteDatabase;
  final WebTryOnImageStore? webImageStore;

  Future<void> delete() async {
    final failures = <Object>[];
    var canDeleteDatabase = true;
    final imagePaths = <String>{};
    final notificationIds = <int>{};
    final pendingKey = _pendingCleanupKey(accountId);

    final previousCleanup = preferences.getString(pendingKey);
    if (previousCleanup != null) {
      try {
        final pending = jsonDecode(previousCleanup) as Map<String, dynamic>;
        imagePaths.addAll(
          (pending['imagePaths'] as List<Object?>).cast<String>(),
        );
        notificationIds.addAll(
          (pending['notificationIds'] as List<Object?>).cast<int>(),
        );
      } catch (error) {
        canDeleteDatabase = false;
        failures.add(error);
      }
    }

    try {
      imagePaths.addAll(
        (await repository.getItems())
            .map((item) => item.photoPath)
            .whereType<String>(),
      );
    } catch (error) {
      canDeleteDatabase = false;
      failures.add(error);
    }

    try {
      final profile = await repository.getProfile();
      if (profile.personPhotoPath != null) {
        imagePaths.add(profile.personPhotoPath!);
      }
    } catch (error) {
      canDeleteDatabase = false;
      failures.add(error);
    }

    try {
      imagePaths.addAll(
        LocalTryOnResultStore.imagePathsFromPreferences(preferences, accountId),
      );
    } catch (error) {
      canDeleteDatabase = false;
      failures.add(error);
    }

    try {
      for (final plan in await repository.getPlans()) {
        final notificationId = plan.notificationId;
        if (notificationId != null) notificationIds.add(notificationId);
      }
    } catch (error) {
      canDeleteDatabase = false;
      failures.add(error);
    }

    try {
      await preferences.setString(
        pendingKey,
        jsonEncode({
          'imagePaths': imagePaths.toList(),
          'notificationIds': notificationIds.toList(),
        }),
      );
    } catch (error) {
      canDeleteDatabase = false;
      failures.add(error);
    }

    for (final imagePath in imagePaths) {
      try {
        await LocalTryOnResultStore.deleteStoredImagePath(
          imagePath: imagePath,
          accountId: accountId,
          imageStorage: imageStorage,
          webImageStore: webImageStore,
        );
      } catch (error) {
        failures.add(error);
      }
    }

    for (final notificationId in notificationIds) {
      try {
        await cancelReminder(notificationId);
      } catch (error) {
        failures.add(error);
      }
    }

    final historyKey = 'dolabi_recommendation_history_$accountId';
    final tryOnResultsKey = LocalTryOnResultStore.preferenceKey(accountId);
    final syncPrefix = 'dolabi_sync_${accountId}_';
    final scopedKeys = preferences
        .getKeys()
        .where(
          (key) =>
              key == historyKey ||
              key == tryOnResultsKey ||
              key.startsWith(syncPrefix),
        )
        .toList(growable: false);
    for (final key in scopedKeys) {
      try {
        if (!await preferences.remove(key)) {
          failures.add(StateError('A scoped preference could not be removed.'));
        }
      } catch (error) {
        failures.add(error);
      }
    }

    if (canDeleteDatabase) {
      try {
        await deleteDatabase(accountId);
      } catch (error) {
        failures.add(error);
      }
    }

    if (failures.isNotEmpty) {
      debugPrint(
        'Account local cleanup had ${failures.length} failure(s): '
        '${failures.map((error) => error.runtimeType).join(', ')}',
      );
      throw const AccountLocalDataCleanupException();
    }

    if (!await preferences.remove(pendingKey)) {
      throw const AccountLocalDataCleanupException();
    }
  }

  static String _pendingCleanupKey(String accountId) =>
      'dolabi_pending_account_cleanup_$accountId';
}

class AccountLocalDataCleanupException implements Exception {
  const AccountLocalDataCleanupException();
}

Future<void> retryPendingAccountLocalCleanups(
  SharedPreferences preferences,
) async {
  if (kIsWeb) return;
  final prefix = 'dolabi_pending_account_cleanup_';
  final accountIds = preferences
      .getKeys()
      .where((key) => key.startsWith(prefix))
      .map((key) => key.substring(prefix.length))
      .toList(growable: false);
  for (final accountId in accountIds) {
    if (!RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(accountId)) {
      debugPrint('Skipped malformed pending local account cleanup key.');
      continue;
    }

    SqliteWardrobeRepository? repository;
    try {
      repository = await SqliteWardrobeRepository.openForAccount(accountId);
      await AccountLocalDataCleaner(
        accountId: accountId,
        repository: repository,
        preferences: preferences,
        imageStorage: const LocalImageStorage(),
        cancelReminder: (id) => ReminderService().cancel(id),
        deleteDatabase: (_) async => repository!.deleteAccountDatabase(),
      ).delete();
    } catch (error, stackTrace) {
      debugPrint('Pending local account cleanup failed: ${error.runtimeType}');
      debugPrintStack(stackTrace: stackTrace);
      if (repository != null) {
        try {
          await repository.close();
        } catch (closeError, closeStackTrace) {
          debugPrint(
            'Pending local cleanup database close failed: '
            '${closeError.runtimeType}',
          );
          debugPrintStack(stackTrace: closeStackTrace);
        }
      }
    }
  }
}
