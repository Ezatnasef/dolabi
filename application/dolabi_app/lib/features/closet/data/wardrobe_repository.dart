import 'dart:io';
import 'dart:convert';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../shared/models/models.dart';

abstract interface class WardrobeRepository {
  Future<List<ClothingItem>> getItems();
  Future<int> saveItem(ClothingItem item);
  Future<void> deleteItem(int id);
  Future<void> deleteItems(List<int> ids);
  Future<List<Outfit>> getOutfits();
  Future<int> saveOutfit(Outfit outfit);
  Future<void> deleteOutfit(int id);
  Future<List<PlannedOutfit>> getPlans();
  Future<void> savePlan(PlannedOutfit plan);
  Future<void> deletePlan(int id);
  Future<UserProfile> getProfile();
  Future<void> saveProfile(UserProfile profile);
  Future<AppSettings> getSettings();
  Future<void> saveSettings(AppSettings settings);
  Future<void> clearAll();
}

class DemoPersistentWebRepository implements WardrobeRepository {
  DemoPersistentWebRepository({
    required this.preferences,
    required this.accountId,
  });

  final SharedPreferences preferences;
  final String accountId;

  String get _prefix => 'dolabi_demo_$accountId';
  String get _itemsKey => '${_prefix}_items';
  String get _outfitsKey => '${_prefix}_outfits';
  String get _plansKey => '${_prefix}_plans';
  String get _profileKey => '${_prefix}_profile';
  String get _settingsKey => '${_prefix}_settings';

  List<Map<String, Object?>> _readMaps(String key) {
    final raw = preferences.getString(key);
    if (raw == null || raw.isEmpty) return <Map<String, Object?>>[];
    return (jsonDecode(raw) as List<Object?>)
        .cast<Map<String, Object?>>()
        .toList();
  }

  Future<void> _writeMaps(String key, List<Map<String, Object?>> values) async {
    await preferences.setString(key, jsonEncode(values));
  }

  @override
  Future<List<ClothingItem>> getItems() async =>
      _readMaps(_itemsKey).map(ClothingItem.fromDatabase).toList();

  @override
  Future<int> saveItem(ClothingItem item) async {
    final items = _readMaps(_itemsKey).map(ClothingItem.fromDatabase).toList();
    final id = item.id == 0
        ? (items.fold<int>(0, (max, value) => value.id > max ? value.id : max) +
              1)
        : item.id;
    final saved = item.copyWith(id: id);
    items.removeWhere((value) => value.id == id);
    items.add(saved);
    await _writeMaps(
      _itemsKey,
      items.map((value) => value.toDatabase()).toList(),
    );
    return id;
  }

  @override
  Future<void> deleteItem(int id) async {
    final items = _readMaps(_itemsKey)
        .map(ClothingItem.fromDatabase)
        .where((item) => item.id != id)
        .toList();
    await _writeMaps(
      _itemsKey,
      items.map((value) => value.toDatabase()).toList(),
    );
  }

  @override
  Future<void> deleteItems(List<int> ids) async {
    for (final id in ids) {
      await deleteItem(id);
    }
  }

  @override
  Future<List<Outfit>> getOutfits() async {
    final rows = _readMaps(_outfitsKey);
    return rows
        .map(
          (row) => Outfit.fromDatabase(
            row,
            itemIds: (row['item_ids'] as List<Object?>? ?? const [])
                .map((value) => value! as int)
                .toList(),
          ),
        )
        .toList();
  }

  @override
  Future<int> saveOutfit(Outfit outfit) async {
    final rows = _readMaps(_outfitsKey);
    final id = outfit.id == 0
        ? (rows.fold<int>(
                0,
                (max, row) =>
                    (row['id']! as int) > max ? row['id']! as int : max,
              ) +
              1)
        : outfit.id;
    rows.removeWhere((row) => row['id'] == id);
    final row = outfit.toDatabase()
      ..['id'] = id
      ..['item_ids'] = outfit.itemIds;
    rows.add(row);
    await _writeMaps(_outfitsKey, rows);
    return id;
  }

  @override
  Future<void> deleteOutfit(int id) async {
    final rows = _readMaps(_outfitsKey)..removeWhere((row) => row['id'] == id);
    await _writeMaps(_outfitsKey, rows);
  }

  @override
  Future<List<PlannedOutfit>> getPlans() async => _readMaps(_plansKey)
      .map(
        (row) => PlannedOutfit(
          id: row['id']! as int,
          outfitId: row['outfit_id']! as int,
          date: DateTime.parse(row['date']! as String),
          notificationId: row['notification_id'] as int?,
        ),
      )
      .toList();

  @override
  Future<void> savePlan(PlannedOutfit plan) async {
    final rows = _readMaps(_plansKey);
    rows.removeWhere((row) => row['id'] == plan.id);
    rows.add({
      'id': plan.id,
      'outfit_id': plan.outfitId,
      'date': plan.date.toIso8601String(),
      'notification_id': plan.notificationId,
    });
    await _writeMaps(_plansKey, rows);
  }

  @override
  Future<void> deletePlan(int id) async {
    final rows = _readMaps(_plansKey)..removeWhere((row) => row['id'] == id);
    await _writeMaps(_plansKey, rows);
  }

  @override
  Future<UserProfile> getProfile() async {
    final rows = _readMaps(_profileKey);
    if (rows.isEmpty) return const UserProfile();
    final row = rows.first;
    return UserProfile(
      name: row['name']! as String,
      gender: row['gender']! as String,
      city: row['city']! as String,
      stylePreferences: (row['style_preferences'] as List<Object?>? ?? const [])
          .cast<String>(),
    );
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    await _writeMaps(_profileKey, [
      {
        'name': profile.name,
        'gender': profile.gender,
        'city': profile.city,
        'style_preferences': profile.stylePreferences,
      },
    ]);
  }

  @override
  Future<AppSettings> getSettings() async {
    final rows = _readMaps(_settingsKey);
    if (rows.isEmpty) return const AppSettings();
    final row = rows.first;
    return AppSettings(
      theme: ThemeChoice.values.byName(row['theme']! as String),
      localeCode: row['locale_code']! as String,
      temperatureUnit: TemperatureUnit.values.byName(
        row['temperature_unit']! as String,
      ),
      notificationsEnabled: row['notifications_enabled'] == true,
    );
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    await _writeMaps(_settingsKey, [
      {
        'theme': settings.theme.name,
        'locale_code': settings.localeCode,
        'temperature_unit': settings.temperatureUnit.name,
        'notifications_enabled': settings.notificationsEnabled,
      },
    ]);
  }

  @override
  Future<void> clearAll() async {
    await preferences.remove(_itemsKey);
    await preferences.remove(_outfitsKey);
    await preferences.remove(_plansKey);
    await preferences.remove(_profileKey);
    await preferences.remove(_settingsKey);
  }
}

abstract interface class RemoteGarmentIdResolver {
  Future<String?> resolveRemoteGarmentId(int localId);
}

abstract interface class DurableSyncOutbox {
  Future<List<OfflineSyncOutboxRow>> getSyncOutbox();
  Future<void> replaceSyncOutboxOperation({
    required String id,
    required String kind,
    required int entityId,
    required String payload,
  });
  Future<void> removeSyncOutboxOperation(String id);
  Future<void> clearSyncOutbox();
}

class OfflineSyncOutboxRow {
  const OfflineSyncOutboxRow({
    required this.id,
    required this.kind,
    required this.entityId,
    required this.payload,
    required this.createdAt,
  });

  final String id;
  final String kind;
  final int entityId;
  final String payload;
  final String createdAt;
}

class SqliteWardrobeRepository
    implements WardrobeRepository, DurableSyncOutbox {
  SqliteWardrobeRepository._(this._database);

  final Database _database;

  static Future<SqliteWardrobeRepository> open() async {
    return openForAccount(null);
  }

  static Future<SqliteWardrobeRepository> openForAccount(
    String? accountId, {
    Directory? directory,
  }) async {
    final root = directory ?? await getApplicationDocumentsDirectory();
    await root.create(recursive: true);
    return openAt(path.join(root.path, databaseFileNameForAccount(accountId)));
  }

  static String databaseFileNameForAccount(String? accountId) {
    if (accountId == null) return 'dolabi_wardrobe.db';
    if (!RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(accountId)) {
      throw ArgumentError.value(accountId, 'accountId', 'must be a UUID');
    }
    return 'dolabi_wardrobe_${accountId.toLowerCase()}.db';
  }

  static Future<SqliteWardrobeRepository> openAt(String databasePath) async {
    final database = await openDatabase(
      databasePath,
      version: 3,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _createSchema,
      onUpgrade: _upgradeSchema,
    );
    return SqliteWardrobeRepository._(database);
  }

  static Future<void> _createSchema(Database db, int version) async {
    await db.execute('''
          CREATE TABLE offline_sync_outbox (
            id TEXT PRIMARY KEY,
            kind TEXT NOT NULL,
            entity_id INTEGER NOT NULL,
            payload TEXT NOT NULL,
            created_at TEXT NOT NULL
          )
        ''');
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
            photo_path TEXT,
            price REAL,
            times_worn INTEGER NOT NULL DEFAULT 0,
            last_worn_at INTEGER,
            is_favorite INTEGER NOT NULL DEFAULT 0,
            in_laundry INTEGER NOT NULL DEFAULT 0,
            laundry_started_at INTEGER,
            expected_available_at INTEGER,
            created_at INTEGER NOT NULL
          )
        ''');
    await db.execute('''
          CREATE TABLE outfits (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            occasion TEXT NOT NULL,
            season TEXT NOT NULL,
            reason TEXT NOT NULL,
            created_at INTEGER NOT NULL
          )
        ''');
    await db.execute('''
          CREATE TABLE outfit_items (
            outfit_id INTEGER NOT NULL REFERENCES outfits(id) ON DELETE CASCADE,
            clothing_item_id INTEGER NOT NULL REFERENCES clothing_items(id) ON DELETE CASCADE,
            slot TEXT NOT NULL,
            PRIMARY KEY (outfit_id, clothing_item_id)
          )
        ''');
    await db.execute('''
          CREATE TABLE planned_outfits (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            outfit_id INTEGER NOT NULL REFERENCES outfits(id) ON DELETE CASCADE,
            date INTEGER NOT NULL,
            notification_id INTEGER,
            UNIQUE(date)
          )
        ''');
    await db.execute('''
          CREATE TABLE user_profile (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            name TEXT NOT NULL DEFAULT '',
            gender TEXT NOT NULL DEFAULT '',
            city TEXT NOT NULL DEFAULT '',
            styles TEXT NOT NULL DEFAULT '[]',
            person_photo_path TEXT
          )
        ''');
    await db.execute('''
          CREATE TABLE app_settings (
            id INTEGER PRIMARY KEY CHECK (id = 1),
            theme TEXT NOT NULL DEFAULT 'system',
            locale_code TEXT NOT NULL DEFAULT '',
            temperature_unit TEXT NOT NULL DEFAULT 'celsius',
            notifications_enabled INTEGER NOT NULL DEFAULT 1
          )
        ''');
    await db.insert('user_profile', {
      'id': 1,
      'name': '',
      'gender': '',
      'city': '',
      'styles': '[]',
    });
    await db.insert('app_settings', {'id': 1});
  }

  static Future<void> _upgradeSchema(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS offline_sync_outbox (
          id TEXT PRIMARY KEY,
          kind TEXT NOT NULL,
          entity_id INTEGER NOT NULL,
          payload TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE clothing_items ADD COLUMN laundry_started_at INTEGER',
      );
      await db.execute(
        'ALTER TABLE clothing_items ADD COLUMN expected_available_at INTEGER',
      );
    }
  }

  Future<void> close() => _database.close();

  @override
  Future<List<OfflineSyncOutboxRow>> getSyncOutbox() async {
    final rows = await _database.query(
      'offline_sync_outbox',
      orderBy: 'created_at ASC',
    );
    return rows
        .map(
          (row) => OfflineSyncOutboxRow(
            id: row['id']! as String,
            kind: row['kind']! as String,
            entityId: row['entity_id']! as int,
            payload: row['payload']! as String,
            createdAt: row['created_at']! as String,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<void> replaceSyncOutboxOperation({
    required String id,
    required String kind,
    required int entityId,
    required String payload,
  }) async {
    await _database.transaction((transaction) async {
      final baseKind = kind
          .replaceFirst('Upsert', '')
          .replaceFirst('Delete', '');
      await transaction.delete(
        'offline_sync_outbox',
        where: 'entity_id = ? AND kind LIKE ?',
        whereArgs: [entityId, '$baseKind%'],
      );
      await transaction.insert('offline_sync_outbox', {
        'id': id,
        'kind': kind,
        'entity_id': entityId,
        'payload': payload,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    });
  }

  @override
  Future<void> removeSyncOutboxOperation(String id) =>
      _database.delete('offline_sync_outbox', where: 'id = ?', whereArgs: [id]);

  @override
  Future<void> clearSyncOutbox() => _database.delete('offline_sync_outbox');

  Future<void> deleteAccountDatabase() async {
    final fileName = path.basename(_database.path);
    if (!RegExp(
      r'^dolabi_wardrobe_[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\.db$',
    ).hasMatch(fileName)) {
      throw StateError(
        'Only an authenticated account database can be deleted.',
      );
    }
    final databasePath = _database.path;
    await _database.close();
    await deleteDatabase(databasePath);
  }

  @override
  Future<List<ClothingItem>> getItems() async {
    final rows = await _database.query(
      'clothing_items',
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(ClothingItem.fromDatabase).toList();
  }

  @override
  Future<int> saveItem(ClothingItem item) async {
    final values = item.toDatabase()..remove('id');
    if (item.id == 0) {
      return _database.insert('clothing_items', values);
    }
    await _database.update(
      'clothing_items',
      values,
      where: 'id = ?',
      whereArgs: [item.id],
    );
    return item.id;
  }

  @override
  Future<void> deleteItem(int id) async {
    await _database.delete('clothing_items', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> deleteItems(List<int> ids) async {
    if (ids.isEmpty) return;
    await _database.delete(
      'clothing_items',
      where: 'id IN (${List.filled(ids.length, '?').join(',')})',
      whereArgs: ids,
    );
  }

  @override
  Future<List<Outfit>> getOutfits() async {
    final rows = await _database.query('outfits', orderBy: 'created_at DESC');
    final outfits = <Outfit>[];
    for (final row in rows) {
      final items = await _database.query(
        'outfit_items',
        columns: ['clothing_item_id'],
        where: 'outfit_id = ?',
        whereArgs: [row['id']],
      );
      outfits.add(
        Outfit.fromDatabase(
          row,
          itemIds: items
              .map((item) => item['clothing_item_id']! as int)
              .toList(),
        ),
      );
    }
    return outfits;
  }

  @override
  Future<int> saveOutfit(Outfit outfit) async {
    return _database.transaction((transaction) async {
      final values = outfit.toDatabase()..remove('id');
      final id = outfit.id == 0
          ? await transaction.insert('outfits', values)
          : outfit.id;
      if (outfit.id != 0) {
        await transaction.update(
          'outfits',
          values,
          where: 'id = ?',
          whereArgs: [id],
        );
        await transaction.delete(
          'outfit_items',
          where: 'outfit_id = ?',
          whereArgs: [id],
        );
      }
      for (var index = 0; index < outfit.itemIds.length; index++) {
        await transaction.insert('outfit_items', {
          'outfit_id': id,
          'clothing_item_id': outfit.itemIds[index],
          'slot': 'piece_$index',
        });
      }
      return id;
    });
  }

  @override
  Future<void> deleteOutfit(int id) async {
    await _database.delete('outfits', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<List<PlannedOutfit>> getPlans() async {
    final rows = await _database.query('planned_outfits', orderBy: 'date');
    return rows
        .map(
          (row) => PlannedOutfit(
            id: row['id']! as int,
            outfitId: row['outfit_id']! as int,
            date: DateTime.fromMillisecondsSinceEpoch(row['date']! as int),
            notificationId: row['notification_id'] as int?,
          ),
        )
        .toList();
  }

  @override
  Future<void> savePlan(PlannedOutfit plan) async {
    final day = DateTime(plan.date.year, plan.date.month, plan.date.day);
    await _database.insert('planned_outfits', {
      'outfit_id': plan.outfitId,
      'date': day.millisecondsSinceEpoch,
      'notification_id': plan.notificationId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> deletePlan(int id) async {
    await _database.delete('planned_outfits', where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<UserProfile> getProfile() async {
    final rows = await _database.query('user_profile', where: 'id = 1');
    if (rows.isEmpty) return const UserProfile();
    final row = rows.first;
    return UserProfile(
      name: row['name']! as String,
      gender: row['gender']! as String,
      city: row['city']! as String,
      stylePreferences: _decodeList(row['styles']! as String),
      personPhotoPath: row['person_photo_path'] as String?,
    );
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    await _database.insert('user_profile', {
      'id': 1,
      'name': profile.name,
      'gender': profile.gender,
      'city': profile.city,
      'styles': _encodeList(profile.stylePreferences),
      'person_photo_path': profile.personPhotoPath,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<AppSettings> getSettings() async {
    final rows = await _database.query('app_settings', where: 'id = 1');
    if (rows.isEmpty) return const AppSettings();
    final row = rows.first;
    return AppSettings(
      theme: ThemeChoice.values.byName(row['theme']! as String),
      localeCode: row['locale_code']! as String,
      temperatureUnit: TemperatureUnit.values.byName(
        row['temperature_unit']! as String,
      ),
      notificationsEnabled: row['notifications_enabled']! == 1,
    );
  }

  @override
  Future<void> saveSettings(AppSettings settings) async {
    await _database.insert('app_settings', {
      'id': 1,
      'theme': settings.theme.name,
      'locale_code': settings.localeCode,
      'temperature_unit': settings.temperatureUnit.name,
      'notifications_enabled': settings.notificationsEnabled ? 1 : 0,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> clearAll() async {
    await _database.transaction((transaction) async {
      await transaction.delete('planned_outfits');
      await transaction.delete('outfit_items');
      await transaction.delete('outfits');
      await transaction.delete('clothing_items');
      await transaction.update('user_profile', {
        'name': '',
        'gender': '',
        'city': '',
        'styles': '[]',
        'person_photo_path': null,
      });
    });
  }

  static List<String> _decodeList(String value) =>
      (jsonDecode(value) as List<Object?>).cast<String>();

  static String _encodeList(List<String> value) => jsonEncode(value);
}

class MemoryWardrobeRepository implements WardrobeRepository {
  final List<ClothingItem> items = [];
  final List<Outfit> outfits = [];
  final List<PlannedOutfit> plans = [];
  UserProfile profile = const UserProfile();
  AppSettings settings = const AppSettings();
  int _nextItemId = 1;
  int _nextOutfitId = 1;

  @override
  Future<List<ClothingItem>> getItems() async => List.unmodifiable(items);

  @override
  Future<int> saveItem(ClothingItem item) async {
    if (item.id == 0) {
      final id = _nextItemId++;
      items.add(item.copyWith());
      final index = items.length - 1;
      items[index] = _withItemId(items[index], id);
      return id;
    }
    final index = items.indexWhere((value) => value.id == item.id);
    if (index >= 0) items[index] = item;
    return item.id;
  }

  @override
  Future<void> deleteItem(int id) async {
    items.removeWhere((item) => item.id == id);
    for (var index = 0; index < outfits.length; index++) {
      final outfit = outfits[index];
      if (!outfit.itemIds.contains(id)) continue;
      outfits[index] = Outfit(
        id: outfit.id,
        name: outfit.name,
        itemIds: outfit.itemIds.where((itemId) => itemId != id).toList(),
        occasion: outfit.occasion,
        season: outfit.season,
        reason: outfit.reason,
        createdAt: outfit.createdAt,
      );
    }
  }

  @override
  Future<void> deleteItems(List<int> ids) async {
    for (final id in ids) {
      await deleteItem(id);
    }
  }

  @override
  Future<List<Outfit>> getOutfits() async => List.unmodifiable(outfits);

  @override
  Future<int> saveOutfit(Outfit outfit) async {
    final id = outfit.id == 0 ? _nextOutfitId++ : outfit.id;
    outfits.removeWhere((value) => value.id == id);
    outfits.add(
      Outfit(
        id: id,
        name: outfit.name,
        itemIds: outfit.itemIds,
        occasion: outfit.occasion,
        season: outfit.season,
        reason: outfit.reason,
        createdAt: outfit.createdAt,
      ),
    );
    return id;
  }

  @override
  Future<void> deleteOutfit(int id) async {
    outfits.removeWhere((outfit) => outfit.id == id);
  }

  @override
  Future<List<PlannedOutfit>> getPlans() async => List.unmodifiable(plans);

  @override
  Future<void> savePlan(PlannedOutfit plan) async {
    plans.removeWhere(
      (value) =>
          value.outfitId == plan.outfitId &&
          value.date.year == plan.date.year &&
          value.date.month == plan.date.month &&
          value.date.day == plan.date.day,
    );
    plans.add(plan);
  }

  @override
  Future<void> deletePlan(int id) async {
    plans.removeWhere((plan) => plan.id == id);
  }

  @override
  Future<UserProfile> getProfile() async => profile;

  @override
  Future<void> saveProfile(UserProfile value) async => profile = value;

  @override
  Future<AppSettings> getSettings() async => settings;

  @override
  Future<void> saveSettings(AppSettings value) async => settings = value;

  @override
  Future<void> clearAll() async {
    items.clear();
    outfits.clear();
    plans.clear();
    profile = const UserProfile();
  }

  static ClothingItem _withItemId(ClothingItem item, int id) => ClothingItem(
    id: id,
    name: item.name,
    category: item.category,
    color: item.color,
    colorValue: item.colorValue,
    seasons: item.seasons,
    styles: item.styles,
    material: item.material,
    createdAt: item.createdAt,
    brand: item.brand,
    notes: item.notes,
    photoPath: item.photoPath,
    price: item.price,
    timesWorn: item.timesWorn,
    lastWornAt: item.lastWornAt,
    isFavorite: item.isFavorite,
    inLaundry: item.inLaundry,
    laundryStartedAt: item.laundryStartedAt,
    expectedAvailableAt: item.expectedAvailableAt,
  );
}
