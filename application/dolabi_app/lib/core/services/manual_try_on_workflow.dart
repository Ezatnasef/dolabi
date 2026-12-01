import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/models/models.dart';
import 'local_image_storage.dart';
import 'web_try_on_image_store.dart';

@immutable
class TryOnSelection {
  const TryOnSelection({this.personImagePath, this.garment});

  final String? personImagePath;
  final ClothingItem? garment;

  bool get canPrepareJob =>
      personImagePath != null &&
      personImagePath!.isNotEmpty &&
      garment?.photoPath != null &&
      garment!.photoPath!.isNotEmpty &&
      supportsGarment(garment!.category);

  TryOnSelection selectPersonImage(String path) {
    if (path.isEmpty) throw ArgumentError.value(path, 'path');
    return TryOnSelection(personImagePath: path, garment: garment);
  }

  TryOnSelection selectGarment(ClothingItem item) {
    if (!supportsGarment(item.category)) {
      throw const FormatException('Only upper-body garments are supported.');
    }
    return TryOnSelection(personImagePath: personImagePath, garment: item);
  }

  static bool supportsGarment(ClothingCategory category) =>
      category == ClothingCategory.tops;
}

enum TryOnJobStatus {
  waitingForInference,
  notebookInstructions,
  importedUserResult,
  failed,
  unavailable,
  mockTestOutput,
}

@immutable
class TryOnJob {
  const TryOnJob({
    required this.id,
    required this.accountId,
    required this.personImagePath,
    required this.garmentId,
    required this.garmentName,
    required this.status,
  });

  factory TryOnJob.create({
    required String? accountId,
    required String personImagePath,
    required int garmentId,
    required String garmentName,
  }) {
    return TryOnJob(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      accountId: accountId,
      personImagePath: personImagePath,
      garmentId: garmentId,
      garmentName: garmentName,
      status: TryOnJobStatus.waitingForInference,
    );
  }

  final String id;
  final String? accountId;
  final String personImagePath;
  final int garmentId;
  final String garmentName;
  final TryOnJobStatus status;

  TryOnJob transitionTo(TryOnJobStatus next) {
    const allowed = {
      TryOnJobStatus.waitingForInference: {
        TryOnJobStatus.notebookInstructions,
        TryOnJobStatus.failed,
      },
      TryOnJobStatus.notebookInstructions: {
        TryOnJobStatus.importedUserResult,
        TryOnJobStatus.failed,
        TryOnJobStatus.unavailable,
      },
      TryOnJobStatus.importedUserResult: {
        TryOnJobStatus.notebookInstructions,
        TryOnJobStatus.failed,
      },
      TryOnJobStatus.failed: {TryOnJobStatus.notebookInstructions},
      TryOnJobStatus.unavailable: <TryOnJobStatus>{},
      TryOnJobStatus.mockTestOutput: <TryOnJobStatus>{},
    };
    if (!allowed[status]!.contains(next)) {
      throw StateError('Invalid try-on job state transition.');
    }
    return TryOnJob(
      id: id,
      accountId: accountId,
      personImagePath: personImagePath,
      garmentId: garmentId,
      garmentName: garmentName,
      status: next,
    );
  }
}

@immutable
class ValidatedTryOnImage {
  const ValidatedTryOnImage({
    required this.bytes,
    required this.extension,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final String extension;
  final int width;
  final int height;
}

class TryOnImageValidator {
  static const _maxPixels = 40000000;

  const TryOnImageValidator();

  ValidatedTryOnImage validate(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > LocalImageStorage.maxImageBytes) {
      throw const FormatException(
        'Choose a non-empty image smaller than 20 MB.',
      );
    }

    final extension = _extension(bytes);
    final image.Decoder decoder = switch (extension) {
      '.png' => image.PngDecoder(maxPixels: _maxPixels),
      '.jpg' => image.JpegDecoder(maxPixels: _maxPixels),
      '.webp' => image.WebPDecoder()..maxPixels = _maxPixels,
      _ => throw const FormatException('Choose a PNG, JPEG, or WebP image.'),
    };
    late final image.Image? decoded;
    try {
      decoded = decoder.decode(bytes);
    } on image.ImageException {
      throw const FormatException(
        'The selected image is invalid or exceeds 40 million pixels.',
      );
    }
    if (decoded == null ||
        decoded.width < 1 ||
        decoded.height < 1 ||
        decoded.width * decoded.height > _maxPixels) {
      throw const FormatException(
        'The selected image is invalid or exceeds 40 million pixels.',
      );
    }

    return ValidatedTryOnImage(
      bytes: bytes,
      extension: extension,
      width: decoded.width,
      height: decoded.height,
    );
  }

  String _extension(Uint8List bytes) {
    if (bytes.length >= 8 &&
        listEquals(bytes.sublist(0, 8), const [
          137,
          80,
          78,
          71,
          13,
          10,
          26,
          10,
        ])) {
      return '.png';
    }
    if (bytes.length >= 3 &&
        bytes[0] == 0xff &&
        bytes[1] == 0xd8 &&
        bytes[2] == 0xff) {
      return '.jpg';
    }
    if (bytes.length >= 12 &&
        String.fromCharCodes(bytes.sublist(0, 4)) == 'RIFF' &&
        String.fromCharCodes(bytes.sublist(8, 12)) == 'WEBP') {
      return '.webp';
    }
    throw const FormatException('Choose a PNG, JPEG, or WebP image.');
  }
}

@immutable
class TryOnSharePackage {
  const TryOnSharePackage({
    this.directory,
    this.filePaths = const [],
    this.webFiles = const [],
  });

  final Directory? directory;
  final List<String> filePaths;
  final List<TryOnShareFileData> webFiles;

  Future<void> delete() async {
    final temporaryDirectory = directory;
    if (temporaryDirectory != null && await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  }
}

@immutable
class TryOnShareFileData {
  const TryOnShareFileData({
    required this.name,
    required this.bytes,
    required this.mimeType,
  });

  final String name;
  final Uint8List bytes;
  final String mimeType;
}

class ManualTryOnWorkflow {
  const ManualTryOnWorkflow({
    this.temporaryDirectory,
    this.validator = const TryOnImageValidator(),
    this.isWeb = kIsWeb,
  });

  final TemporaryDirectoryProvider? temporaryDirectory;
  final TryOnImageValidator validator;
  final bool isWeb;

  ValidatedTryOnImage validateImage(Uint8List bytes) =>
      validator.validate(bytes);

  Uint8List normalizeImage(Uint8List bytes) {
    validator.validate(bytes);
    final decoded = image.decodeImage(bytes);
    if (decoded == null) {
      throw const FormatException('The selected image could not be decoded.');
    }
    return Uint8List.fromList(image.encodePng(image.bakeOrientation(decoded)));
  }

  void validateMask(
    Uint8List bytes, {
    required int width,
    required int height,
  }) {
    final validated = validator.validate(bytes);
    if (validated.extension != '.png' ||
        validated.width != width ||
        validated.height != height) {
      throw const FormatException(
        'The mask must be a PNG matching the person image dimensions.',
      );
    }

    final decoded = image.decodePng(bytes);
    if (decoded == null) {
      throw const FormatException('The clothing mask is invalid.');
    }
    var changedPixels = 0;
    for (var y = 0; y < decoded.height; y++) {
      for (var x = 0; x < decoded.width; x++) {
        final pixel = decoded.getPixel(x, y);
        final red = pixel.r.toInt();
        if (red != pixel.g.toInt() ||
            red != pixel.b.toInt() ||
            (red != 0 && red != 255)) {
          throw const FormatException(
            'The clothing mask must contain only black and white pixels.',
          );
        }
        if (red == 255) changedPixels++;
      }
    }
    if (changedPixels == 0 || changedPixels == width * height) {
      throw const FormatException(
        'Paint only the clothing area that should be replaced.',
      );
    }
  }

  Future<TryOnSharePackage> createSharePackage({
    required Uint8List personImage,
    required Uint8List garmentImage,
    required Uint8List maskImage,
    required Uint8List notebook,
    required Uint8List instructions,
    required String jobId,
  }) async {
    final personPng = normalizeImage(personImage);
    final garmentPng = normalizeImage(garmentImage);
    final person = validator.validate(personPng);
    validator.validate(garmentPng);
    validateMask(maskImage, width: person.width, height: person.height);
    if (notebook.isEmpty) {
      throw const FormatException('The Kaggle notebook asset is unavailable.');
    }
    if (instructions.isEmpty) {
      throw const FormatException('The Kaggle instructions are unavailable.');
    }
    if (!RegExp(r'^[0-9]+$').hasMatch(jobId)) {
      throw ArgumentError.value(jobId, 'jobId', 'Use a numeric job ID.');
    }

    final archive = Archive()
      ..addFile(ArchiveFile('person.png', personPng.length, personPng))
      ..addFile(ArchiveFile('garment.png', garmentPng.length, garmentPng))
      ..addFile(ArchiveFile('manual_mask.png', maskImage.length, maskImage))
      ..addFile(ArchiveFile('catvton_kaggle.ipynb', notebook.length, notebook))
      ..addFile(ArchiveFile('README.txt', instructions.length, instructions));
    final zipBytes = Uint8List.fromList(ZipEncoder().encode(archive));
    final packageName = 'dolabi_try_on_package_$jobId.zip';

    if (isWeb) {
      return TryOnSharePackage(
        webFiles: [
          TryOnShareFileData(
            name: packageName,
            bytes: zipBytes,
            mimeType: 'application/zip',
          ),
        ],
      );
    }

    final parent =
        await (temporaryDirectory?.call() ?? getTemporaryDirectory());
    await cleanupStaleSharePackages();
    final directory = await parent.createTemp('dolabi_try_on_$jobId-');
    final file = File(path.join(directory.path, packageName));
    try {
      await file.writeAsBytes(zipBytes, flush: true);
      return TryOnSharePackage(directory: directory, filePaths: [file.path]);
    } catch (_) {
      if (await directory.exists()) await directory.delete(recursive: true);
      rethrow;
    }
  }

  Future<void> cleanupStaleSharePackages({
    Duration maxAge = const Duration(hours: 24),
  }) async {
    final parent =
        await (temporaryDirectory?.call() ?? getTemporaryDirectory());
    if (!await parent.exists()) return;
    final cutoff = DateTime.now().subtract(maxAge);
    await for (final entity in parent.list(followLinks: false)) {
      if (entity is! Directory ||
          !path.basename(entity.path).startsWith('dolabi_try_on_')) {
        continue;
      }
      final modifiedAt = (await entity.stat()).modified;
      if (modifiedAt.isBefore(cutoff) && await entity.exists()) {
        await entity.delete(recursive: true);
      }
    }
  }
}

@immutable
class SavedTryOnResult {
  const SavedTryOnResult({
    required this.id,
    required this.ownerId,
    required this.imagePath,
    required this.garmentName,
    required this.createdAt,
  });

  final String id;
  final String? ownerId;
  final String imagePath;
  final String garmentName;
  final DateTime createdAt;
}

typedef TemporaryDirectoryProvider = Future<Directory> Function();

class LocalTryOnResultStore {
  const LocalTryOnResultStore({
    required this.accountId,
    required this.preferences,
    required this.imageStorage,
    this.temporaryDirectory,
    this.isWeb = kIsWeb,
    this.webImageStore,
  });

  final String? accountId;
  final SharedPreferences preferences;
  final LocalImageStorage imageStorage;
  final TemporaryDirectoryProvider? temporaryDirectory;
  final bool isWeb;
  final WebTryOnImageStore? webImageStore;

  static const _preferencePrefix = 'dolabi_try_on_results_';
  static const _webImageReferencePrefix = 'dolabi-indexeddb://';

  static String preferenceKey(String? accountId) =>
      '$_preferencePrefix${_scopeFor(accountId)}';

  static String webImageKeyFor(String? accountId, String id) =>
      '${_scopeFor(accountId)}:$id';

  static String webImageReferenceFor(String? accountId, String id) =>
      '$_webImageReferencePrefix${_scopeFor(accountId)}/$id';

  Future<List<SavedTryOnResult>> getResults() async {
    final stored = preferences.getString(preferenceKey(accountId));
    if (stored == null) return const [];
    final decoded = jsonDecode(stored);
    if (decoded is! List) {
      throw const FormatException('Saved try-on results are invalid.');
    }
    return decoded
        .map((entry) {
          if (entry is! Map<String, dynamic> ||
              entry['id'] is! String ||
              entry['ownerId'] != accountId ||
              entry['imagePath'] is! String ||
              !_isOwnedImagePath(entry['imagePath'] as String, accountId) ||
              entry['garmentName'] is! String ||
              entry['createdAt'] is! String) {
            throw const FormatException(
              'Saved try-on result ownership is invalid.',
            );
          }
          return SavedTryOnResult(
            id: entry['id'] as String,
            ownerId: accountId,
            imagePath: entry['imagePath'] as String,
            garmentName: entry['garmentName'] as String,
            createdAt: DateTime.parse(entry['createdAt'] as String),
          );
        })
        .toList(growable: false);
  }

  Future<SavedTryOnResult> saveImportedResult({
    required Uint8List bytes,
    required TryOnJob job,
    required bool userConfirmedOfficialNotebookOutput,
  }) async {
    if (job.accountId != accountId) {
      throw StateError('The active account changed during this try-on job.');
    }
    if (job.status != TryOnJobStatus.importedUserResult ||
        !userConfirmedOfficialNotebookOutput) {
      throw StateError('Only a confirmed, user-imported result can be saved.');
    }
    final validated = const TryOnImageValidator().validate(bytes);
    return _saveValidatedImage(validated, job.garmentName);
  }

  Future<SavedTryOnResult> saveRemoteResult({
    required Uint8List bytes,
    required String ownerId,
    required String garmentName,
  }) async {
    if (accountId == null || ownerId != accountId) {
      throw StateError('The active account changed during this try-on job.');
    }
    return _saveValidatedImage(
      const TryOnImageValidator().validate(bytes),
      garmentName,
    );
  }

  Future<SavedTryOnResult> _saveValidatedImage(
    ValidatedTryOnImage validated,
    String garmentName,
  ) async {
    if (isWeb) {
      return _saveWebImage(validated, garmentName);
    }
    final directory = await _temporaryDirectory();
    await directory.create(recursive: true);
    final temporaryFile = File(
      path.join(
        directory.path,
        'try_on_import_${DateTime.now().microsecondsSinceEpoch}'
        '${validated.extension}',
      ),
    );
    await temporaryFile.writeAsBytes(validated.bytes, flush: true);

    final ownerPrefix = _ownerPrefix(accountId);
    String? savedPath;
    try {
      savedPath = await imageStorage.saveImage(
        sourcePath: temporaryFile.path,
        prefix: '${ownerPrefix}try_on_result',
      );
      final result = SavedTryOnResult(
        id: path.basenameWithoutExtension(savedPath),
        ownerId: accountId,
        imagePath: savedPath,
        garmentName: garmentName,
        createdAt: DateTime.now(),
      );
      final results = await getResults();
      await _writeResults([result, ...results]);
      return result;
    } catch (_) {
      if (savedPath != null) await imageStorage.deleteImage(savedPath);
      rethrow;
    } finally {
      if (await temporaryFile.exists()) await temporaryFile.delete();
    }
  }

  Future<void> deleteResult(String resultId) async {
    final results = await getResults();
    final result = results.where((entry) => entry.id == resultId).firstOrNull;
    if (result == null) {
      throw StateError('The try-on result does not belong to this account.');
    }
    if (isWeb) {
      if (result.imagePath != webImageReferenceFor(accountId, result.id)) {
        throw StateError(
          'The try-on result file is outside this account scope.',
        );
      }
      await _webStore.delete(webImageKeyFor(accountId, result.id));
    } else {
      if (!path
          .basename(result.imagePath)
          .startsWith(_ownerPrefix(accountId))) {
        throw StateError(
          'The try-on result file is outside this account scope.',
        );
      }
      await imageStorage.deleteImage(result.imagePath);
    }
    await _writeResults(
      results.where((entry) => entry.id != resultId).toList(),
    );
  }

  Future<Uint8List> readResultImageBytes(SavedTryOnResult result) async {
    if (result.ownerId != accountId) {
      throw StateError('The try-on result does not belong to this account.');
    }
    if (isWeb) {
      if (result.imagePath != webImageReferenceFor(accountId, result.id)) {
        throw StateError(
          'The try-on result file is outside this account scope.',
        );
      }
      final bytes = await _webStore.read(webImageKeyFor(accountId, result.id));
      if (bytes == null) {
        throw StateError('The saved try-on image is unavailable.');
      }
      return const TryOnImageValidator().validate(bytes).bytes;
    }

    if (!path.basename(result.imagePath).startsWith(_ownerPrefix(accountId))) {
      throw StateError('The try-on result file is outside this account scope.');
    }
    return const TryOnImageValidator()
        .validate(await File(result.imagePath).readAsBytes())
        .bytes;
  }

  static Future<void> deleteStoredImagePath({
    required String imagePath,
    required String accountId,
    required LocalImageStorage imageStorage,
    WebTryOnImageStore? webImageStore,
  }) async {
    if (imagePath.startsWith(_webImageReferencePrefix)) {
      final id = _webImageId(imagePath, accountId);
      if (id == null) {
        throw StateError(
          'The try-on result file is outside this account scope.',
        );
      }
      await (webImageStore ?? createWebTryOnImageStore()).delete(
        webImageKeyFor(accountId, id),
      );
      return;
    }
    await imageStorage.deleteImage(imagePath);
  }

  Future<void> _writeResults(List<SavedTryOnResult> results) async {
    final encoded = jsonEncode(
      results
          .map(
            (result) => {
              'id': result.id,
              'ownerId': result.ownerId,
              'imagePath': result.imagePath,
              'garmentName': result.garmentName,
              'createdAt': result.createdAt.toIso8601String(),
            },
          )
          .toList(),
    );
    if (!await preferences.setString(preferenceKey(accountId), encoded)) {
      throw StateError('The try-on result could not be saved.');
    }
  }

  static List<String> imagePathsFromPreferences(
    SharedPreferences preferences,
    String accountId,
  ) {
    final stored = preferences.getString(preferenceKey(accountId));
    if (stored == null) return const [];
    final decoded = jsonDecode(stored);
    if (decoded is! List) {
      throw const FormatException('Saved try-on results are invalid.');
    }
    return decoded
        .map((entry) {
          if (entry is! Map<String, dynamic> ||
              entry['ownerId'] != accountId ||
              entry['imagePath'] is! String ||
              !_isOwnedImagePath(entry['imagePath'] as String, accountId)) {
            throw const FormatException(
              'Saved try-on result ownership is invalid.',
            );
          }
          return entry['imagePath'] as String;
        })
        .toList(growable: false);
  }

  Future<SavedTryOnResult> _saveWebImage(
    ValidatedTryOnImage validated,
    String garmentName,
  ) async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final result = SavedTryOnResult(
      id: id,
      ownerId: accountId,
      imagePath: webImageReferenceFor(accountId, id),
      garmentName: garmentName,
      createdAt: DateTime.now(),
    );
    final imageKey = webImageKeyFor(accountId, id);
    await _webStore.save(imageKey, validated.bytes);
    try {
      await _writeResults([result, ...await getResults()]);
      return result;
    } catch (_) {
      await _webStore.delete(imageKey);
      rethrow;
    }
  }

  WebTryOnImageStore get _webStore =>
      webImageStore ?? createWebTryOnImageStore();

  static bool _isOwnedImagePath(String imagePath, String? accountId) {
    if (imagePath.startsWith(_webImageReferencePrefix)) {
      return _webImageId(imagePath, accountId) != null;
    }
    return path.basename(imagePath).startsWith(_ownerPrefix(accountId));
  }

  static String? _webImageId(String imagePath, String? accountId) {
    final ownerPrefix = '$_webImageReferencePrefix${_scopeFor(accountId)}/';
    if (!imagePath.startsWith(ownerPrefix)) return null;
    final id = imagePath.substring(ownerPrefix.length);
    return RegExp(r'^[0-9]+$').hasMatch(id) ? id : null;
  }

  Future<Directory> _temporaryDirectory() =>
      temporaryDirectory?.call() ?? getTemporaryDirectory();

  static String _scopeFor(String? accountId) =>
      accountId == null ? 'guest' : accountId.replaceAll('-', '');

  static String _ownerPrefix(String? accountId) =>
      'dolabi_${_scopeFor(accountId)}_';
}
