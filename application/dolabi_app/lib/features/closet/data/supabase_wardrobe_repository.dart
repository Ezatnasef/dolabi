import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../shared/models/models.dart';
import '../../../core/services/offline_sync_queue.dart';
import 'wardrobe_repository.dart';
import 'supabase_storage_uploader.dart';

class SupabaseWardrobeRepository
    implements WardrobeRepository, RemoteGarmentIdResolver {
  SupabaseWardrobeRepository({
    required this.local,
    required this.client,
    required this.preferences,
    required this.accountId,
  });

  final WardrobeRepository local;
  final SupabaseClient client;
  final SharedPreferences preferences;
  final String accountId;

  OfflineSyncQueue get _outbox =>
      OfflineSyncQueue(preferences: preferences, accountId: accountId);

  String? get _userId =>
      client.auth.currentUser?.id == accountId ? accountId : null;

  @override
  Future<String?> resolveRemoteGarmentId(int localId) async {
    final userId = _userId;
    if (userId == null || localId <= 0) return null;
    final remoteId = _remoteIdForLocal('item', localId);
    if (remoteId == null) return null;
    final row = await client
        .from('clothing_items')
        .select('id')
        .eq('id', remoteId)
        .eq('user_id', userId)
        .maybeSingle();
    return row?['id'] as String?;
  }

  String _key(String key) => 'dolabi_sync_${accountId}_$key';

  Future<void> _enqueue({
    required OfflineSyncOperationKind kind,
    required int entityId,
  }) async {
    final id = '${kind.name}_$entityId';
    if (local is DurableSyncOutbox) {
      await (local as DurableSyncOutbox).replaceSyncOutboxOperation(
        id: id,
        kind: kind.name,
        entityId: entityId,
        payload: '{}',
      );
      return;
    }
    await _outbox.enqueue(kind: kind, entityId: entityId);
  }

  Future<void> _removeOutboxOperation(String id) async {
    if (local is DurableSyncOutbox) {
      await (local as DurableSyncOutbox).removeSyncOutboxOperation(id);
      return;
    }
    await _outbox.remove(id);
  }

  @override
  Future<List<ClothingItem>> getItems() async {
    final userId = _userId;
    if (userId == null) return local.getItems();
    await flushOutbox();

    List<Map<String, dynamic>> remoteRows;
    try {
      remoteRows = await client
          .from('clothing_items')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);
    } on Object {
      await flushOutbox();
      return local.getItems();
    }
    final localItems = await local.getItems();
    final localById = {for (final item in localItems) item.id: item};

    for (final row in remoteRows) {
      final remoteId = row['id'] as String;
      final localId = _localIdForRemote('item', remoteId);
      final item = await _itemFromRemote(
        row,
        localById[localId],
        userId: userId,
      );
      final savedId = await local.saveItem(
        localId == null ? item : item.copyWith(),
      );
      await _rememberMapping('item', remoteId, savedId);
      final remotePhotoPath = row['photo_path'] as String?;
      if (remotePhotoPath != null) {
        await preferences.setString(
          _key('item_photo_$savedId'),
          remotePhotoPath,
        );
      }
    }

    final refreshed = await local.getItems();
    final mappedLocalIds = _mappedLocalIds('item');
    for (final item in refreshed) {
      if (!mappedLocalIds.contains(item.id)) {
        await _upsertRemoteItem(item, userId: userId);
      }
    }
    return local.getItems();
  }

  @override
  Future<int> saveItem(ClothingItem item) async {
    final localId = await local.saveItem(item);
    final userId = _userId;
    if (userId == null) return localId;

    final saved = item.id == localId ? item : item.copyWith();
    try {
      await _upsertRemoteItem(saved, userId: userId, localId: localId);
    } on Object {
      await _enqueue(
        kind: OfflineSyncOperationKind.itemUpsert,
        entityId: localId,
      );
    }
    return localId;
  }

  Future<void> _upsertRemoteItem(
    ClothingItem item, {
    required String userId,
    int? localId,
  }) async {
    final remoteId = _remoteIdForLocal('item', localId ?? item.id);
    final remotePhotoPath = await _uploadPhoto(
      item.photoPath,
      userId: userId,
      localId: localId ?? item.id,
    );
    final values = <String, Object?>{
      'user_id': userId,
      'name': item.name,
      'category': item.category.name,
      'color': item.color,
      'color_value': _supabaseColorValue(item.colorValue),
      'seasons': item.seasons.map((value) => value.name).toList(),
      'styles': item.styles,
      'material': item.material,
      'brand': item.brand,
      'notes': item.notes,
      'photo_path': remotePhotoPath ?? _remotePhotoPath(localId ?? item.id),
      'price': item.price,
      'times_worn': item.timesWorn,
      'last_worn_at': item.lastWornAt?.toIso8601String(),
      'is_favorite': item.isFavorite,
      'in_laundry': item.inLaundry,
      'laundry_started_at': item.laundryStartedAt?.toUtc().toIso8601String(),
      'expected_available_at': item.expectedAvailableAt
          ?.toUtc()
          .toIso8601String(),
      'created_at': item.createdAt.toIso8601String(),
    };
    final response = remoteId == null
        ? await client
              .from('clothing_items')
              .insert(values)
              .select('id')
              .single()
        : await client
              .from('clothing_items')
              .update(values)
              .eq('id', remoteId)
              .eq('user_id', userId)
              .select('id')
              .single();
    await _rememberMapping(
      'item',
      response['id'] as String,
      localId ?? item.id,
    );
  }

  Future<ClothingItem> _itemFromRemote(
    Map<String, dynamic> row,
    ClothingItem? existing, {
    required String userId,
  }) async {
    final category = ClothingCategory.values.byName(row['category'] as String);
    final seasons = (row['seasons'] as List<Object?>? ?? const [])
        .map((value) => Season.values.byName(value! as String))
        .toList();
    final remotePhotoPath = row['photo_path'] as String?;
    if (remotePhotoPath != null && existing != null) {
      await preferences.setString(
        _key('item_photo_${existing.id}'),
        remotePhotoPath,
      );
    }
    final photoPath =
        existing?.photoPath ??
        (remotePhotoPath == null || !_isStoragePath(remotePhotoPath, userId)
            ? null
            : await _signedMediaUrl(remotePhotoPath));
    return ClothingItem(
      id: existing?.id ?? 0,
      name: row['name'] as String,
      category: category,
      color: row['color'] as String,
      colorValue: _appColorValue(row['color_value'] as int),
      seasons: seasons,
      styles: (row['styles'] as List<Object?>? ?? const []).cast<String>(),
      material: row['material'] as String? ?? '',
      brand: row['brand'] as String?,
      notes: row['notes'] as String?,
      photoPath: photoPath,
      price: (row['price'] as num?)?.toDouble(),
      timesWorn: row['times_worn'] as int? ?? 0,
      lastWornAt: _date(row['last_worn_at']),
      isFavorite: row['is_favorite'] as bool? ?? false,
      inLaundry: row['in_laundry'] as bool? ?? false,
      laundryStartedAt: _date(row['laundry_started_at']),
      expectedAvailableAt: _date(row['expected_available_at']),
      createdAt: _date(row['created_at']) ?? DateTime.now(),
    );
  }

  int _supabaseColorValue(int value) => value & 0x00ffffff;

  int _appColorValue(int value) => 0xff000000 | (value & 0x00ffffff);

  @override
  Future<void> deleteItem(int id) async {
    final userId = _userId;
    final remoteId = _remoteIdForLocal('item', id);
    await local.deleteItem(id);
    if (userId != null) {
      if (remoteId != null) {
        try {
          await client
              .from('clothing_items')
              .delete()
              .eq('id', remoteId)
              .eq('user_id', userId);
          await _removeMapping('item', remoteId);
        } on Object {
          await _enqueue(
            kind: OfflineSyncOperationKind.itemDelete,
            entityId: id,
          );
        }
      } else {
        await _enqueue(kind: OfflineSyncOperationKind.itemDelete, entityId: id);
      }
    }
  }

  @override
  Future<void> deleteItems(List<int> ids) async {
    for (final id in ids) {
      await deleteItem(id);
    }
  }

  @override
  Future<UserProfile> getProfile() async {
    final userId = _userId;
    if (userId == null) return local.getProfile();
    await flushOutbox();
    try {
      final rows = await client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();
      if (rows == null) return await local.getProfile();
      final remotePhotoPath = rows['person_photo_path'] as String?;
      if (remotePhotoPath != null) {
        await preferences.setString(_key('profile_photo'), remotePhotoPath);
      }
      final profile = UserProfile(
        name: rows['display_name'] as String? ?? '',
        gender: rows['gender'] as String? ?? '',
        city: rows['city'] as String? ?? '',
        stylePreferences:
            (rows['style_preferences'] as List<Object?>? ?? const [])
                .cast<String>(),
        personPhotoPath:
            remotePhotoPath == null || !_isStoragePath(remotePhotoPath, userId)
            ? null
            : await _signedMediaUrl(remotePhotoPath),
      );
      await local.saveProfile(profile);
      return profile;
    } on Object {
      return local.getProfile();
    }
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    await local.saveProfile(profile);
    final userId = _userId;
    if (userId == null) return;
    try {
      final remotePhotoPath = await _uploadProfilePhoto(
        profile.personPhotoPath,
        userId,
      );
      if (remotePhotoPath != null) {
        await preferences.setString(_key('profile_photo'), remotePhotoPath);
      }
      await client.from('profiles').upsert({
        'id': userId,
        'display_name': profile.name,
        'gender': profile.gender,
        'city': profile.city,
        'style_preferences': profile.stylePreferences,
        'person_photo_path':
            remotePhotoPath ?? preferences.getString(_key('profile_photo')),
      });
    } on Object {
      await _enqueue(kind: OfflineSyncOperationKind.profileUpsert, entityId: 1);
    }
  }

  @override
  Future<List<Outfit>> getOutfits() async {
    final userId = _userId;
    if (userId == null) return local.getOutfits();
    await flushOutbox();
    try {
      final rows = await client
          .from('outfits')
          .select('*, outfit_items(clothing_item_id, slot)')
          .eq('user_id', userId)
          .order('created_at', ascending: false);
      for (final row in rows) {
        final remoteId = row['id'] as String;
        final localId = _localIdForRemote('outfit', remoteId);
        final itemIds = <int>[];
        for (final link
            in (row['outfit_items'] as List<Object?>? ?? const [])) {
          final itemId = _localIdForRemote(
            'item',
            (link as Map<String, dynamic>)['clothing_item_id'] as String,
          );
          if (itemId != null) itemIds.add(itemId);
        }
        final outfit = Outfit(
          id: localId ?? 0,
          name: row['name'] as String,
          itemIds: itemIds,
          occasion: Occasion.values.byName(row['occasion'] as String),
          season: Season.values.byName(row['season'] as String),
          reason: row['reason'] as String? ?? '',
          createdAt: _date(row['created_at']) ?? DateTime.now(),
        );
        final savedId = await local.saveOutfit(outfit);
        await _rememberMapping('outfit', remoteId, savedId);
      }
      final localOutfits = await local.getOutfits();
      for (final outfit in localOutfits) {
        if (_remoteIdForLocal('outfit', outfit.id) == null) {
          try {
            await _upsertRemoteOutfit(outfit, userId: userId);
          } on Object {
            await _enqueue(
              kind: OfflineSyncOperationKind.outfitUpsert,
              entityId: outfit.id,
            );
          }
        }
      }
    } on Object {
      return local.getOutfits();
    }
    return local.getOutfits();
  }

  @override
  Future<int> saveOutfit(Outfit outfit) async {
    final localId = await local.saveOutfit(outfit);
    final userId = _userId;
    if (userId != null) {
      try {
        await _upsertRemoteOutfit(
          Outfit(
            id: localId,
            name: outfit.name,
            itemIds: outfit.itemIds,
            occasion: outfit.occasion,
            season: outfit.season,
            reason: outfit.reason,
            createdAt: outfit.createdAt,
          ),
          userId: userId,
        );
      } on Object {
        await _enqueue(
          kind: OfflineSyncOperationKind.outfitUpsert,
          entityId: localId,
        );
      }
    }
    return localId;
  }

  @override
  Future<void> deleteOutfit(int id) async {
    final userId = _userId;
    final remoteId = _remoteIdForLocal('outfit', id);
    await local.deleteOutfit(id);
    if (userId != null && remoteId != null) {
      try {
        await client
            .from('outfits')
            .delete()
            .eq('id', remoteId)
            .eq('user_id', userId);
        await _removeMapping('outfit', remoteId);
      } on Object {
        await _enqueue(
          kind: OfflineSyncOperationKind.outfitDelete,
          entityId: id,
        );
      }
    } else if (userId != null) {
      await _enqueue(kind: OfflineSyncOperationKind.outfitDelete, entityId: id);
    }
  }

  @override
  Future<List<PlannedOutfit>> getPlans() async {
    final userId = _userId;
    if (userId == null) return local.getPlans();
    await flushOutbox();
    try {
      final rows = await client
          .from('planned_outfits')
          .select()
          .eq('user_id', userId)
          .order('planned_date');
      for (final row in rows) {
        final outfitId = _localIdForRemote(
          'outfit',
          row['outfit_id'] as String,
        );
        if (outfitId == null) continue;
        final remoteId = row['id'] as String;
        final localId = _localIdForRemote('plan', remoteId) ?? 0;
        await local.savePlan(
          PlannedOutfit(
            id: localId,
            outfitId: outfitId,
            date: DateTime.parse(row['planned_date'] as String),
            notificationId: row['notification_id'] as int?,
          ),
        );
        final plans = await local.getPlans();
        final plannedDate = DateTime.parse(row['planned_date'] as String);
        final saved = plans.lastWhere(
          (plan) =>
              plan.outfitId == outfitId &&
              plan.date.year == plannedDate.year &&
              plan.date.month == plannedDate.month &&
              plan.date.day == plannedDate.day,
        );
        await _rememberMapping('plan', remoteId, saved.id);
      }
      final plans = await local.getPlans();
      for (final plan in plans) {
        if (_remoteIdForLocal('plan', plan.id) == null) {
          try {
            await _upsertRemotePlan(plan, userId: userId);
          } on Object {
            await _enqueue(
              kind: OfflineSyncOperationKind.planUpsert,
              entityId: plan.id,
            );
          }
        }
      }
    } on Object {
      return local.getPlans();
    }
    return local.getPlans();
  }

  @override
  Future<void> savePlan(PlannedOutfit plan) async {
    await local.savePlan(plan);
    final userId = _userId;
    if (userId != null) {
      try {
        final savedPlan = (await local.getPlans()).lastWhere(
          (value) =>
              value.outfitId == plan.outfitId &&
              value.date.year == plan.date.year &&
              value.date.month == plan.date.month &&
              value.date.day == plan.date.day,
        );
        await _upsertRemotePlan(savedPlan, userId: userId);
      } on Object {
        final savedPlans = await local.getPlans();
        final savedPlan = savedPlans.lastWhere(
          (value) =>
              value.outfitId == plan.outfitId &&
              value.date.year == plan.date.year &&
              value.date.month == plan.date.month &&
              value.date.day == plan.date.day,
          orElse: () => plan,
        );
        await _enqueue(
          kind: OfflineSyncOperationKind.planUpsert,
          entityId: savedPlan.id,
        );
      }
    }
  }

  @override
  Future<void> deletePlan(int id) async {
    final userId = _userId;
    final remoteId = _remoteIdForLocal('plan', id);
    await local.deletePlan(id);
    if (userId != null && remoteId != null) {
      try {
        await client
            .from('planned_outfits')
            .delete()
            .eq('id', remoteId)
            .eq('user_id', userId);
        await _removeMapping('plan', remoteId);
      } on Object {
        await _enqueue(kind: OfflineSyncOperationKind.planDelete, entityId: id);
      }
    } else if (userId != null) {
      await _outbox.enqueue(
        kind: OfflineSyncOperationKind.planDelete,
        entityId: id,
      );
    }
  }

  @override
  Future<AppSettings> getSettings() => local.getSettings();

  @override
  Future<void> saveSettings(AppSettings settings) =>
      local.saveSettings(settings);

  @override
  Future<void> clearAll() => local.clearAll();

  Future<void> _upsertRemoteOutfit(
    Outfit outfit, {
    required String userId,
  }) async {
    final values = {
      'user_id': userId,
      'name': outfit.name,
      'occasion': outfit.occasion.name,
      'season': outfit.season.name,
      'reason': outfit.reason,
      'created_at': outfit.createdAt.toIso8601String(),
    };
    final remoteId = _remoteIdForLocal('outfit', outfit.id);
    final response = remoteId == null
        ? await client.from('outfits').insert(values).select('id').single()
        : await client
              .from('outfits')
              .update(values)
              .eq('id', remoteId)
              .eq('user_id', userId)
              .select('id')
              .single();
    final savedRemoteId = response['id'] as String;
    await _rememberMapping('outfit', savedRemoteId, outfit.id);
    await client.from('outfit_items').delete().eq('outfit_id', savedRemoteId);
    for (var index = 0; index < outfit.itemIds.length; index++) {
      final itemRemoteId = _remoteIdForLocal('item', outfit.itemIds[index]);
      if (itemRemoteId == null) continue;
      await client.from('outfit_items').insert({
        'outfit_id': savedRemoteId,
        'clothing_item_id': itemRemoteId,
        'slot': 'piece_$index',
      });
    }
  }

  Future<void> _upsertRemotePlan(
    PlannedOutfit plan, {
    required String userId,
  }) async {
    final outfitId = _remoteIdForLocal('outfit', plan.outfitId);
    if (outfitId == null) return;
    final values = {
      'user_id': userId,
      'outfit_id': outfitId,
      'planned_date':
          '${plan.date.year.toString().padLeft(4, '0')}-${plan.date.month.toString().padLeft(2, '0')}-${plan.date.day.toString().padLeft(2, '0')}',
      'notification_id': plan.notificationId,
    };
    final remoteId = _remoteIdForLocal('plan', plan.id);
    final response = remoteId == null
        ? await client
              .from('planned_outfits')
              .upsert(values, onConflict: 'user_id,planned_date')
              .select('id')
              .single()
        : await client
              .from('planned_outfits')
              .update(values)
              .eq('id', remoteId)
              .eq('user_id', userId)
              .select('id')
              .single();
    await _rememberMapping('plan', response['id'] as String, plan.id);
  }

  Future<String?> _uploadPhoto(
    String? photoPath, {
    required String userId,
    required int localId,
  }) async {
    if (photoPath == null ||
        photoPath.startsWith('$userId/') ||
        photoPath.startsWith('http://') ||
        photoPath.startsWith('https://') ||
        photoPath.startsWith('blob:')) {
      return null;
    }
    final remoteName = 'clothing_$localId';
    final uploaded = await uploadWardrobeImage(
      client,
      userId,
      photoPath,
      remoteName,
    );
    if (uploaded != null) {
      await preferences.setString(_key('item_photo_$localId'), uploaded);
    }

    return uploaded;
  }

  Future<String?> _uploadProfilePhoto(String? photoPath, String userId) async {
    if (photoPath == null ||
        photoPath.startsWith('$userId/') ||
        photoPath.startsWith('http://') ||
        photoPath.startsWith('https://') ||
        photoPath.startsWith('blob:')) {
      return photoPath?.startsWith('$userId/') == true
          ? photoPath
          : _storagePathOrNull(preferences.getString(_key('profile_photo')));
    }
    return uploadWardrobeImage(client, userId, photoPath, 'profile_person');
  }

  Future<String> _signedMediaUrl(String remotePath) =>
      client.storage.from('wardrobe-media').createSignedUrl(remotePath, 3600);

  bool _isStoragePath(String value, String userId) =>
      value.startsWith('$userId/');

  String? _remotePhotoPath(int localId) =>
      _storagePathOrNull(preferences.getString(_key('item_photo_$localId')));

  String? _storagePathOrNull(String? value) =>
      value != null && value.contains('/') && !value.contains(':')
      ? value
      : null;

  String? _remoteIdForLocal(String type, int localId) =>
      preferences.getString(_key('${type}_local_$localId'));

  int? _localIdForRemote(String type, String remoteId) =>
      preferences.getInt(_key('${type}_remote_$remoteId'));

  Set<int> _mappedLocalIds(String type) => preferences
      .getKeys()
      .where((key) => key.startsWith(_key('${type}_local_')))
      .map((key) => preferences.getString(key))
      .whereType<String>()
      .map(int.parse)
      .toSet();

  Future<void> _rememberMapping(
    String type,
    String remoteId,
    int localId,
  ) async {
    await preferences.setInt(_key('${type}_remote_$remoteId'), localId);
    await preferences.setString(_key('${type}_local_$localId'), remoteId);
  }

  Future<void> _removeMapping(String type, String remoteId) async {
    final localId = _localIdForRemote(type, remoteId);
    await preferences.remove(_key('${type}_remote_$remoteId'));
    if (localId != null) {
      await preferences.remove(_key('${type}_local_$localId'));
    }
  }

  Future<void> flushOutbox() async {
    final userId = _userId;
    if (userId == null) return;
    final durable = local;
    final operations = durable is DurableSyncOutbox
        ? (await (durable as DurableSyncOutbox).getSyncOutbox())
              .map(
                (row) => (
                  id: row.id,
                  kind: OfflineSyncOperationKind.values.byName(row.kind),
                  entityId: row.entityId,
                ),
              )
              .toList(growable: false)
        : _outbox.operations
              .where((operation) => operation.accountId == accountId)
              .map(
                (operation) => (
                  id: operation.id,
                  kind: operation.kind,
                  entityId: operation.entityId,
                ),
              )
              .toList(growable: false);
    for (final operation in operations) {
      try {
        switch (operation.kind) {
          case OfflineSyncOperationKind.itemUpsert:
            final items = await local.getItems();
            final item = items.where((value) => value.id == operation.entityId);
            if (item.isNotEmpty) {
              await _upsertRemoteItem(
                item.first,
                userId: userId,
                localId: operation.entityId,
              );
            }
          case OfflineSyncOperationKind.itemDelete:
            final remoteId = _remoteIdForLocal('item', operation.entityId);
            if (remoteId != null) {
              await client
                  .from('clothing_items')
                  .delete()
                  .eq('id', remoteId)
                  .eq('user_id', userId);
              await _removeMapping('item', remoteId);
            }
          case OfflineSyncOperationKind.outfitUpsert:
            final outfits = await local.getOutfits();
            final outfit = outfits.where(
              (value) => value.id == operation.entityId,
            );
            if (outfit.isNotEmpty) {
              await _upsertRemoteOutfit(outfit.first, userId: userId);
            }
          case OfflineSyncOperationKind.outfitDelete:
            final remoteId = _remoteIdForLocal('outfit', operation.entityId);
            if (remoteId != null) {
              await client
                  .from('outfits')
                  .delete()
                  .eq('id', remoteId)
                  .eq('user_id', userId);
              await _removeMapping('outfit', remoteId);
            }
          case OfflineSyncOperationKind.planUpsert:
            final plans = await local.getPlans();
            final plan = plans.where((value) => value.id == operation.entityId);
            if (plan.isNotEmpty) {
              await _upsertRemotePlan(plan.first, userId: userId);
            }
          case OfflineSyncOperationKind.planDelete:
            final remoteId = _remoteIdForLocal('plan', operation.entityId);
            if (remoteId != null) {
              await client
                  .from('planned_outfits')
                  .delete()
                  .eq('id', remoteId)
                  .eq('user_id', userId);
              await _removeMapping('plan', remoteId);
            }
          case OfflineSyncOperationKind.profileUpsert:
            await saveProfile(await local.getProfile());
        }
        await _removeOutboxOperation(operation.id);
      } on Object {
        // Keep the operation in the account-scoped queue for a later retry.
        continue;
      }
    }
  }

  static DateTime? _date(Object? value) =>
      value == null ? null : DateTime.tryParse(value.toString());
}
