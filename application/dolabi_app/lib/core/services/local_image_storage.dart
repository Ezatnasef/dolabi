import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

typedef DocumentsDirectoryProvider = Future<Directory> Function();

class LocalImageStorage {
  const LocalImageStorage({this.documentsDirectory, this.isWeb = kIsWeb});

  static const maxImageBytes = 20 * 1024 * 1024;
  static const _allowedExtensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.heic',
    '.heif',
  };

  final DocumentsDirectoryProvider? documentsDirectory;
  final bool isWeb;

  Future<String> saveImage({
    required String sourcePath,
    required String prefix,
  }) async {
    if (!RegExp(r'^[a-z0-9_]+$').hasMatch(prefix)) {
      throw ArgumentError.value(prefix, 'prefix', 'Use a safe file prefix.');
    }

    final source = File(sourcePath);
    if (!await source.exists()) {
      throw FileSystemException('The selected image is no longer available.');
    }
    final bytes = await source.length();
    if (bytes == 0) {
      throw FileSystemException('The selected image is empty.', sourcePath);
    }
    if (bytes > maxImageBytes) {
      throw FileSystemException('The selected image is too large.', sourcePath);
    }

    final extension = path.extension(sourcePath).toLowerCase();
    if (!_allowedExtensions.contains(extension)) {
      throw FileSystemException(
        'The selected file is not a supported image.',
        sourcePath,
      );
    }

    final directory = await _documentsDirectory();
    await directory.create(recursive: true);
    var fileName =
        '${prefix}_${DateTime.now().microsecondsSinceEpoch}$extension';
    var destination = File(path.join(directory.path, fileName));
    var suffix = 0;
    while (await destination.exists()) {
      suffix++;
      fileName =
          '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$suffix$extension';
      destination = File(path.join(directory.path, fileName));
    }

    await source.copy(destination.path);
    if (await destination.length() != bytes) {
      await destination.delete();
      throw FileSystemException(
        'The selected image could not be saved completely.',
        destination.path,
      );
    }
    return destination.path;
  }

  Future<void> deleteImage(String? imagePath) async {
    if (isWeb || imagePath == null) return;
    final directory = await _documentsDirectory();
    final root = path.normalize(path.absolute(directory.path));
    final candidate = path.normalize(path.absolute(imagePath));
    final sameDirectory =
        path.dirname(candidate).toLowerCase() == root.toLowerCase();
    final name = path.basename(candidate);
    final isManagedImage =
        name.startsWith('dolabi_') || name.startsWith('import_');
    if (!sameDirectory || !isManagedImage) return;

    final file = File(candidate);
    if (await file.exists()) await file.delete();
  }

  Future<Directory> _documentsDirectory() =>
      documentsDirectory?.call() ?? getApplicationDocumentsDirectory();
}
