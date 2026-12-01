import 'dart:io';

import 'package:dolabi/core/services/local_image_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

void main() {
  late Directory testDirectory;
  late Directory documentsDirectory;
  late LocalImageStorage storage;

  setUp(() async {
    testDirectory = Directory(
      path.join(
        Directory.current.path,
        'build',
        'image_storage_test_${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    documentsDirectory = Directory(
      path.join(testDirectory.path, 'app_documents'),
    );
    await testDirectory.create(recursive: true);
    storage = LocalImageStorage(
      documentsDirectory: () async => documentsDirectory,
    );
  });

  tearDown(() async {
    if (await testDirectory.exists()) {
      await testDirectory.delete(recursive: true);
    }
  });

  test(
    'copies a picked image into app storage and deletes its managed copy',
    () async {
      const bytes = [0xFF, 0xD8, 0xFF, 0xD9];
      final pickedImage = File(path.join(testDirectory.path, 'picked.jpg'));
      await pickedImage.writeAsBytes(bytes);

      final savedPath = await storage.saveImage(
        sourcePath: pickedImage.path,
        prefix: 'dolabi_profile',
      );

      expect(await File(savedPath).readAsBytes(), bytes);
      expect(path.dirname(savedPath), documentsDirectory.path);
      expect(await pickedImage.exists(), isTrue);

      await storage.deleteImage(savedPath);
      expect(await File(savedPath).exists(), isFalse);
      expect(await pickedImage.exists(), isTrue);
    },
  );

  test('rejects empty and unsupported files without saving them', () async {
    final emptyImage = File(path.join(testDirectory.path, 'empty.jpg'));
    final unsupportedImage = File(path.join(testDirectory.path, 'photo.txt'));
    await emptyImage.create();
    await unsupportedImage.writeAsString('not an image');

    await expectLater(
      storage.saveImage(sourcePath: emptyImage.path, prefix: 'dolabi_clothing'),
      throwsA(isA<FileSystemException>()),
    );
    await expectLater(
      storage.saveImage(
        sourcePath: unsupportedImage.path,
        prefix: 'dolabi_clothing',
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(await documentsDirectory.exists(), isFalse);
  });

  test('does not delete images outside app-owned storage', () async {
    final pickedImage = File(path.join(testDirectory.path, 'picked.png'));
    await pickedImage.writeAsBytes(const [0x89, 0x50, 0x4E, 0x47]);

    await storage.deleteImage(pickedImage.path);

    expect(await pickedImage.exists(), isTrue);
  });

  test('does not access app storage when deleting a browser image', () async {
    var requestedDocuments = false;
    final webStorage = LocalImageStorage(
      isWeb: true,
      documentsDirectory: () async {
        requestedDocuments = true;
        throw StateError('Browser images are not stored in app documents.');
      },
    );

    await webStorage.deleteImage('blob:http://localhost/qa-photo');

    expect(requestedDocuments, isFalse);
  });
}
