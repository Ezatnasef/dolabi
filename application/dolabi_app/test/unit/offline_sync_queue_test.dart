import 'dart:convert';

import 'package:dolabi/core/services/offline_sync_queue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('queue is isolated by account and coalesces the same entity', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final accountA = OfflineSyncQueue(
      preferences: preferences,
      accountId: 'account-a',
    );
    final accountB = OfflineSyncQueue(
      preferences: preferences,
      accountId: 'account-b',
    );

    await accountA.enqueue(
      kind: OfflineSyncOperationKind.itemUpsert,
      entityId: 7,
    );
    await accountA.enqueue(
      kind: OfflineSyncOperationKind.itemUpsert,
      entityId: 7,
    );
    await accountB.enqueue(
      kind: OfflineSyncOperationKind.itemDelete,
      entityId: 7,
    );

    expect(accountA.operations, hasLength(1));
    expect(accountB.operations, hasLength(1));
    expect(accountA.operations.single.accountId, 'account-a');
    expect(accountB.operations.single.accountId, 'account-b');
  });

  test(
    'delete supersedes an older upsert and upsert supersedes a delete',
    () async {
      SharedPreferences.setMockInitialValues({});
      final preferences = await SharedPreferences.getInstance();
      final queue = OfflineSyncQueue(
        preferences: preferences,
        accountId: 'account-a',
      );

      await queue.enqueue(
        kind: OfflineSyncOperationKind.itemUpsert,
        entityId: 3,
      );
      await queue.enqueue(
        kind: OfflineSyncOperationKind.itemDelete,
        entityId: 3,
      );
      expect(queue.operations.single.kind, OfflineSyncOperationKind.itemDelete);

      await queue.enqueue(
        kind: OfflineSyncOperationKind.itemUpsert,
        entityId: 3,
      );
      expect(queue.operations.single.kind, OfflineSyncOperationKind.itemUpsert);
    },
  );

  test('corrupt account queue entries are ignored and removable operations persist', () async {
    SharedPreferences.setMockInitialValues({
      'dolabi_sync_outbox_account-a': [
        '{not-json',
        jsonEncode({
          'id': 'itemUpsert_4',
          'accountId': 'account-a',
          'kind': 'itemUpsert',
          'entityId': 4,
          'createdAt': '2026-11-30T00:00:00.000Z',
          'payload': <String, Object?>{},
        }),
      ],
    });
    final preferences = await SharedPreferences.getInstance();
    final queue = OfflineSyncQueue(
      preferences: preferences,
      accountId: 'account-a',
    );

    expect(queue.operations, hasLength(1));
    await queue.remove('itemUpsert_4');
    expect(queue.operations, isEmpty);
  });

  test('clear removes only the selected account outbox', () async {
    SharedPreferences.setMockInitialValues({});
    final preferences = await SharedPreferences.getInstance();
    final accountA = OfflineSyncQueue(
      preferences: preferences,
      accountId: 'account-a',
    );
    final accountB = OfflineSyncQueue(
      preferences: preferences,
      accountId: 'account-b',
    );
    await accountA.enqueue(
      kind: OfflineSyncOperationKind.planUpsert,
      entityId: 9,
    );
    await accountB.enqueue(
      kind: OfflineSyncOperationKind.planUpsert,
      entityId: 9,
    );

    await accountA.clear();
    expect(accountA.operations, isEmpty);
    expect(accountB.operations, hasLength(1));
  });
}
