import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

enum OfflineSyncOperationKind {
  itemUpsert,
  itemDelete,
  outfitUpsert,
  outfitDelete,
  planUpsert,
  planDelete,
  profileUpsert,
}

class OfflineSyncOperation {
  const OfflineSyncOperation({
    required this.id,
    required this.accountId,
    required this.kind,
    required this.entityId,
    required this.createdAt,
    this.payload = const {},
  });

  final String id;
  final String accountId;
  final OfflineSyncOperationKind kind;
  final int entityId;
  final DateTime createdAt;
  final Map<String, Object?> payload;

  Map<String, Object?> toJson() => {
    'id': id,
    'accountId': accountId,
    'kind': kind.name,
    'entityId': entityId,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'payload': payload,
  };

  factory OfflineSyncOperation.fromJson(Map<String, Object?> json) =>
      OfflineSyncOperation(
        id: json['id'] as String,
        accountId: json['accountId'] as String,
        kind: OfflineSyncOperationKind.values.byName(json['kind'] as String),
        entityId: json['entityId'] as int,
        createdAt: DateTime.parse(json['createdAt'] as String),
        payload: (json['payload'] as Map<String, Object?>?) ?? const {},
      );
}

class OfflineSyncQueue {
  OfflineSyncQueue({required this.preferences, required this.accountId});

  final SharedPreferences preferences;
  final String accountId;

  String get _key => 'dolabi_sync_outbox_$accountId';

  List<OfflineSyncOperation> get operations {
    final values = preferences.getStringList(_key) ?? const <String>[];
    final operations = <OfflineSyncOperation>[];
    for (final value in values) {
      try {
        operations.add(
          OfflineSyncOperation.fromJson(
            jsonDecode(value) as Map<String, Object?>,
          ),
        );
      } on Object {
        // Ignore corrupt entries. The queue key is account-scoped and the
        // operation can be recreated from the account's local repository.
      }
    }
    return operations;
  }

  Future<OfflineSyncOperation> enqueue({
    required OfflineSyncOperationKind kind,
    required int entityId,
    Map<String, Object?> payload = const {},
  }) async {
    final operation = OfflineSyncOperation(
      id: '${kind.name}_$entityId',
      accountId: accountId,
      kind: kind,
      entityId: entityId,
      createdAt: DateTime.now().toUtc(),
      payload: payload,
    );
    final current = operations;
    final replacement = <OfflineSyncOperation>[
      for (final existing in current)
        if (existing.accountId == accountId &&
            (existing.entityId != entityId ||
                !existing.kind.name.startsWith(_baseKind(kind))))
          existing,
    ];

    // A delete supersedes an older upsert for the same entity and vice versa.
    if (kind.name.endsWith('Delete')) {
      replacement.removeWhere(
        (existing) =>
            existing.entityId == entityId &&
            existing.kind.name.startsWith(_baseKind(kind)),
      );
    } else {
      replacement.removeWhere(
        (existing) =>
            existing.entityId == entityId &&
            existing.kind.name.startsWith(_baseKind(kind)),
      );
    }
    replacement.add(operation);
    await _save(replacement);
    return operation;
  }

  Future<void> remove(String operationId) async {
    await _save(
      operations.where((operation) => operation.id != operationId).toList(),
    );
  }

  Future<void> clear() => preferences.remove(_key);

  Future<void> _save(List<OfflineSyncOperation> operations) =>
      preferences.setStringList(
        _key,
        operations
            .map((operation) => jsonEncode(operation.toJson()))
            .toList(growable: false),
      );

  static String _baseKind(OfflineSyncOperationKind kind) =>
      kind.name.replaceFirst('Upsert', '').replaceFirst('Delete', '');
}
