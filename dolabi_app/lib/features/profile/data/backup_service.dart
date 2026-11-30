import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../features/closet/data/wardrobe_repository.dart';
import '../../../shared/models/models.dart';

class BackupService {
  const BackupService();

  Future<void> exportBackup(WardrobeRepository repository) async {
    final items = await repository.getItems();
    final outfits = await repository.getOutfits();
    final profile = await repository.getProfile();
    final settings = await repository.getSettings();
    final archive = Archive();
    final itemData = <Map<String, Object?>>[];
    for (final item in items) {
      final photoName =
          item.photoPath != null && await File(item.photoPath!).exists()
          ? path.basename(item.photoPath!)
          : null;
      itemData.add({
        'id': item.id,
        'name': item.name,
        'category': item.category.name,
        'color': item.color,
        'colorValue': item.colorValue,
        'seasons': item.seasons.map((value) => value.name).toList(),
        'styles': item.styles,
        'material': item.material,
        'brand': item.brand,
        'notes': item.notes,
        'photoName': photoName,
        'price': item.price,
        'timesWorn': item.timesWorn,
        'lastWornAt': item.lastWornAt?.millisecondsSinceEpoch,
        'isFavorite': item.isFavorite,
        'inLaundry': item.inLaundry,
        'laundryStartedAt': item.laundryStartedAt?.toUtc().millisecondsSinceEpoch,
        'expectedAvailableAt':
            item.expectedAvailableAt?.toUtc().millisecondsSinceEpoch,
        'createdAt': item.createdAt.millisecondsSinceEpoch,
      });
      if (photoName != null) {
        final bytes = await File(item.photoPath!).readAsBytes();
        archive.addFile(ArchiveFile('images/$photoName', bytes.length, bytes));
      }
    }
    final personPhotoName =
        profile.personPhotoPath != null &&
            await File(profile.personPhotoPath!).exists()
        ? path.basename(profile.personPhotoPath!)
        : null;
    if (personPhotoName != null) {
      final bytes = await File(profile.personPhotoPath!).readAsBytes();
      archive.addFile(
        ArchiveFile('images/$personPhotoName', bytes.length, bytes),
      );
    }
    final manifestBytes = utf8.encode(
      jsonEncode({
        'formatVersion': 1,
        'items': itemData,
        'outfits': outfits
            .map(
              (outfit) => {
                'name': outfit.name,
                'itemIds': outfit.itemIds,
                'occasion': outfit.occasion.name,
                'season': outfit.season.name,
                'reason': outfit.reason,
                'createdAt': outfit.createdAt.millisecondsSinceEpoch,
              },
            )
            .toList(),
        'profile': {
          'name': profile.name,
          'gender': profile.gender,
          'city': profile.city,
          'stylePreferences': profile.stylePreferences,
          'personPhotoName': personPhotoName,
        },
        'settings': {
          'theme': settings.theme.name,
          'localeCode': settings.localeCode,
          'temperatureUnit': settings.temperatureUnit.name,
          'notificationsEnabled': settings.notificationsEnabled,
        },
      }),
    );
    archive.addFile(
      ArchiveFile('dolabi_backup.json', manifestBytes.length, manifestBytes),
    );
    final bytes = ZipEncoder().encode(archive);
    final directory = await getTemporaryDirectory();
    final file = File(path.join(directory.path, 'dolabi_backup.zip'));
    await file.writeAsBytes(bytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Dolabi wardrobe backup'),
    );
  }

  Future<void> importBackup(WardrobeRepository repository) async {
    final selection = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['zip'],
    );
    final filePath = selection?.files.single.path;
    if (filePath == null) return;
    final archive = ZipDecoder().decodeBytes(
      await File(filePath).readAsBytes(),
    );
    final manifest = archive.findFile('dolabi_backup.json');
    if (manifest == null) {
      throw const FormatException('This file is not a Dolabi wardrobe backup.');
    }
    final data = jsonDecode(
      utf8.decode(manifest.content as List<int>),
    ) as Map<String, Object?>;
    if (data['formatVersion'] != 1) {
      throw const FormatException(
        'This Dolabi backup version is not supported.',
      );
    }
    final directory = await getApplicationDocumentsDirectory();
    final idMap = <int, int>{};
    final rawItems = data['items'] as List<Object?>;
    for (final raw in rawItems) {
      final row = raw! as Map<String, Object?>;
      String? photoPath;
      final photoName = row['photoName'] as String?;
      if (photoName != null) {
        final safeName = _safeArchiveImageName(photoName);
        final photo = archive.findFile('images/$safeName');
        if (photo != null) {
          final destination = path.join(
            directory.path,
            'import_${DateTime.now().microsecondsSinceEpoch}_$safeName',
          );
          await File(destination).writeAsBytes(photo.content as List<int>);
          photoPath = destination;
        }
      }
      final id = await repository.saveItem(
        ClothingItem(
          id: 0,
          name: row['name']! as String,
          category: ClothingCategory.values.byName(row['category']! as String),
          color: row['color']! as String,
          colorValue: row['colorValue']! as int,
          seasons: (row['seasons']! as List<Object?>)
              .map((value) => Season.values.byName(value! as String))
              .toList(),
          styles: (row['styles']! as List<Object?>).cast<String>(),
          material: row['material']! as String,
          brand: row['brand'] as String?,
          notes: row['notes'] as String?,
          photoPath: photoPath,
          price: (row['price'] as num?)?.toDouble(),
          timesWorn: row['timesWorn']! as int,
          lastWornAt: row['lastWornAt'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(row['lastWornAt']! as int),
          isFavorite: row['isFavorite']! as bool,
          inLaundry: row['inLaundry']! as bool,
          laundryStartedAt: row['laundryStartedAt'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(
                  row['laundryStartedAt']! as int,
                  isUtc: true,
                ).toLocal(),
          expectedAvailableAt: row['expectedAvailableAt'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(
                  row['expectedAvailableAt']! as int,
                  isUtc: true,
                ).toLocal(),
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            row['createdAt']! as int,
          ),
        ),
      );
      idMap[row['id']! as int] = id;
    }

    final rawOutfits = data['outfits'] as List<Object?>;
    for (final raw in rawOutfits) {
      final row = raw! as Map<String, Object?>;
      await repository.saveOutfit(
        Outfit(
          id: 0,
          name: row['name']! as String,
          itemIds: (row['itemIds']! as List<Object?>)
              .map((value) => idMap[value! as int])
              .whereType<int>()
              .toList(),
          occasion: Occasion.values.byName(row['occasion']! as String),
          season: Season.values.byName(row['season']! as String),
          reason: row['reason']! as String,
          createdAt: DateTime.fromMillisecondsSinceEpoch(
            row['createdAt']! as int,
          ),
        ),
      );
    }
    final profile = data['profile'] as Map<String, Object?>;
    String? personPhotoPath;
    final personPhotoName = profile['personPhotoName'] as String?;
    if (personPhotoName != null) {
      final safeName = _safeArchiveImageName(personPhotoName);
      final personPhoto = archive.findFile('images/$safeName');
      if (personPhoto != null) {
        personPhotoPath = path.join(
          directory.path,
          'import_${DateTime.now().microsecondsSinceEpoch}_$safeName',
        );
        await File(personPhotoPath)
            .writeAsBytes(personPhoto.content as List<int>);
      }
    }

    await repository.saveProfile(
      UserProfile(
        name: profile['name']! as String,
        gender: profile['gender']! as String,
        city: profile['city']! as String,
        stylePreferences: (profile['stylePreferences']! as List<Object?>)
            .cast<String>(),
        personPhotoPath: personPhotoPath,
      ),
    );
    final rawSettings = data['settings'] as Map<String, Object?>;
    await repository.saveSettings(
      AppSettings(
        theme: ThemeChoice.values.byName(rawSettings['theme']! as String),
        localeCode: rawSettings['localeCode']! as String,
        temperatureUnit: TemperatureUnit.values.byName(
          rawSettings['temperatureUnit']! as String,
        ),
        notificationsEnabled: rawSettings['notificationsEnabled']! as bool,
      ),
    );
  }
}

String _safeArchiveImageName(String name) =>
    path.posix.basename(name.replaceAll('\\', '/'));
