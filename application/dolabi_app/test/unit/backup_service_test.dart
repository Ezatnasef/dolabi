import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:dolabi/features/closet/data/wardrobe_repository.dart';
import 'package:dolabi/features/profile/data/backup_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('imports a profile photo under the documents directory', () async {
    final temporaryDirectory = await Directory.systemTemp.createTemp(
      'dolabi_backup_import_',
    );
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            null,
          );
      await temporaryDirectory.delete(recursive: true);
    });

    final documentsDirectory = Directory(
      path.join(temporaryDirectory.path, 'a', 'b', 'documents'),
    );
    await documentsDirectory.create(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async {
            if (call.method == 'getApplicationDocumentsDirectory') {
              return documentsDirectory.path;
            }
            throw MissingPluginException('Unexpected method ${call.method}');
          },
        );

    final imageBytes = [1, 2, 3, 4];
    final manifestBytes = utf8.encode(
      jsonEncode({
        'formatVersion': 1,
        'items': [],
        'outfits': [],
        'profile': {
          'name': 'QA',
          'gender': '',
          'city': '',
          'stylePreferences': [],
          'personPhotoName': '../../../portrait.png',
        },
        'settings': {
          'theme': 'system',
          'localeCode': 'en',
          'temperatureUnit': 'celsius',
          'notificationsEnabled': true,
        },
      }),
    );
    final archive = Archive()
      ..addFile(
        ArchiveFile('images/portrait.png', imageBytes.length, imageBytes),
      )
      ..addFile(
        ArchiveFile('dolabi_backup.json', manifestBytes.length, manifestBytes),
      );
    final zipBytes = ZipEncoder().encode(archive);
    final zipFile = File(path.join(temporaryDirectory.path, 'backup.zip'));
    await zipFile.writeAsBytes(zipBytes);

    FilePicker.platform = _FakeFilePicker(
      FilePickerResult([
        PlatformFile(
          name: 'backup.zip',
          path: zipFile.path,
          size: zipBytes.length,
        ),
      ]),
    );

    final repository = MemoryWardrobeRepository();
    await const BackupService().importBackup(repository);

    final importedPath = repository.profile.personPhotoPath!;
    expect(path.isWithin(documentsDirectory.path, importedPath), isTrue);
    expect(await File(importedPath).readAsBytes(), imageBytes);
  });
}

class _FakeFilePicker extends FilePicker {
  _FakeFilePicker(this.result);

  final FilePickerResult result;

  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = false,
    int compressionQuality = 0,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async => result;
}
