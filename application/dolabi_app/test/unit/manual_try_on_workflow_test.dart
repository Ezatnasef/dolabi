import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:dolabi/core/services/local_image_storage.dart';
import 'package:dolabi/core/services/manual_try_on_workflow.dart';
import 'package:dolabi/core/services/web_try_on_image_store.dart';
import 'package:dolabi/shared/models/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as image;
import 'package:shared_preferences/shared_preferences.dart';

const _accountA = 'a1111111-1111-4111-8111-111111111111';
const _accountB = 'b2222222-2222-4222-8222-222222222222';

Uint8List _pngBytes() =>
    Uint8List.fromList(image.encodePng(image.Image(width: 8, height: 6)));

Uint8List _maskBytes() {
  final mask = image.Image(width: 8, height: 6);
  for (var y = 1; y < 5; y++) {
    for (var x = 2; x < 6; x++) {
      mask.setPixelRgba(x, y, 255, 255, 255, 255);
    }
  }
  return Uint8List.fromList(image.encodePng(mask));
}

Uint8List _pngBytesWithDimensions(int width, int height) {
  final bytes = _pngBytes();
  _writeUint32(bytes, 16, width);
  _writeUint32(bytes, 20, height);
  _writeUint32(bytes, 29, _pngCrc32(bytes.sublist(12, 29)));
  return bytes;
}

void _writeUint32(Uint8List bytes, int offset, int value) {
  bytes[offset] = (value >> 24) & 0xff;
  bytes[offset + 1] = (value >> 16) & 0xff;
  bytes[offset + 2] = (value >> 8) & 0xff;
  bytes[offset + 3] = value & 0xff;
}

int _pngCrc32(Uint8List bytes) {
  var crc = 0xffffffff;
  for (final byte in bytes) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 1) == 1 ? (crc >> 1) ^ 0xedb88320 : crc >> 1;
    }
  }
  return crc ^ 0xffffffff;
}

TryOnJob _job({
  String? accountId = _accountA,
  TryOnJobStatus status = TryOnJobStatus.importedUserResult,
}) {
  return TryOnJob(
    id: '12345',
    accountId: accountId,
    personImagePath: 'person.jpg',
    garmentId: 7,
    garmentName: 'Blue shirt',
    status: status,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory appDirectory;
  late Directory temporaryDirectory;
  late SharedPreferences preferences;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
    appDirectory = await Directory.systemTemp.createTemp('dolabi-try-on-docs-');
    temporaryDirectory = await Directory.systemTemp.createTemp(
      'dolabi-try-on-temp-',
    );
  });

  tearDown(() async {
    if (await appDirectory.exists()) {
      await appDirectory.delete(recursive: true);
    }
    if (await temporaryDirectory.exists()) {
      await temporaryDirectory.delete(recursive: true);
    }
  });

  LocalTryOnResultStore storeFor(
    String? accountId, {
    bool isWeb = false,
    WebTryOnImageStore? webImageStore,
  }) => LocalTryOnResultStore(
    accountId: accountId,
    preferences: preferences,
    imageStorage: LocalImageStorage(
      documentsDirectory: () async => appDirectory,
    ),
    temporaryDirectory: () async => temporaryDirectory,
    isWeb: isWeb,
    webImageStore: webImageStore,
  );

  test('validates PNG, JPEG, and WebP image content', () {
    final sample = image.Image(width: 8, height: 6);
    final inputs = {
      '.png': image.encodePng(sample),
      '.jpg': image.encodeJpg(sample),
      '.webp': image.encodeWebP(sample),
    };

    for (final entry in inputs.entries) {
      final validated = const TryOnImageValidator().validate(entry.value);
      expect(validated.extension, entry.key);
      expect(validated.width, 8);
      expect(validated.height, 6);
    }

    expect(
      () => const TryOnImageValidator().validate(Uint8List.fromList([1, 2, 3])),
      throwsFormatException,
    );
  });

  test('rejects images above the pixel limit before full decoding', () {
    final oversized = _pngBytesWithDimensions(10000, 4001);

    expect(
      () => const TryOnImageValidator().validate(oversized),
      throwsFormatException,
    );
  });

  test('person and upper-body garment selection is validated before a job', () {
    final selection = const TryOnSelection()
        .selectPersonImage('person.png')
        .selectGarment(
          ClothingItem(
            id: 1,
            name: 'Blue shirt',
            category: ClothingCategory.tops,
            color: 'Blue',
            colorValue: 0xff657d9d,
            seasons: const [Season.spring],
            styles: const ['casual'],
            material: 'Cotton',
            createdAt: DateTime(2026, 1, 1),
            photoPath: 'garment.png',
          ),
        );

    expect(selection.canPrepareJob, isTrue);
    expect(
      () => selection.selectGarment(
        ClothingItem(
          id: 2,
          name: 'Trousers',
          category: ClothingCategory.bottoms,
          color: 'Black',
          colorValue: 0xff000000,
          seasons: const [Season.spring],
          styles: const ['casual'],
          material: 'Cotton',
          createdAt: DateTime(2026, 1, 1),
          photoPath: 'trousers.png',
        ),
      ),
      throwsFormatException,
    );
    expect(
      const TryOnSelection(personImagePath: 'person.png').canPrepareJob,
      isFalse,
    );
  });

  test('rejects oversized imports before attempting image decoding', () {
    final oversized = Uint8List(LocalImageStorage.maxImageBytes + 1);

    expect(
      () => const TryOnImageValidator().validate(oversized),
      throwsFormatException,
    );
  });

  test('validates binary masks against person image dimensions', () {
    const workflow = ManualTryOnWorkflow();
    workflow.validateMask(_maskBytes(), width: 8, height: 6);
    expect(
      () => workflow.validateMask(_pngBytes(), width: 8, height: 6),
      throwsFormatException,
    );
    expect(
      () => workflow.validateMask(_maskBytes(), width: 6, height: 8),
      throwsFormatException,
    );
  });

  test(
    'job transitions separate waiting, guidance, imported, and mock states',
    () {
      final waiting = TryOnJob.create(
        accountId: _accountA,
        personImagePath: 'person.jpg',
        garmentId: 7,
        garmentName: 'Blue shirt',
      );
      final guidance = waiting.transitionTo(
        TryOnJobStatus.notebookInstructions,
      );
      final imported = guidance.transitionTo(TryOnJobStatus.importedUserResult);

      expect(waiting.status, TryOnJobStatus.waitingForInference);
      expect(guidance.status, TryOnJobStatus.notebookInstructions);
      expect(imported.status, TryOnJobStatus.importedUserResult);
      expect(
        () => waiting.transitionTo(TryOnJobStatus.importedUserResult),
        throwsStateError,
      );
      expect(
        () =>
            _job(status: TryOnJobStatus.mockTestOutput)
                .transitionTo(TryOnJobStatus.importedUserResult),
        throwsStateError,
      );
    },
  );

  test(
    'creates one private ZIP with validated inputs and notebook assets',
    () async {
      final notebookData = await rootBundle.load(
        'ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb',
      );
      final instructionsData = await rootBundle.load(
        'ml/virtual_try_on/catvton/kaggle/KAGGLE_PACKAGE_README.txt',
      );
      final notebook = notebookData.buffer.asUint8List(
        notebookData.offsetInBytes,
        notebookData.lengthInBytes,
      );
      final instructions = instructionsData.buffer.asUint8List(
        instructionsData.offsetInBytes,
        instructionsData.lengthInBytes,
      );
      final package =
          await ManualTryOnWorkflow(
            temporaryDirectory: () async => temporaryDirectory,
          ).createSharePackage(
            personImage: _pngBytes(),
            garmentImage: _pngBytes(),
            maskImage: _maskBytes(),
            notebook: notebook,
            instructions: instructions,
            jobId: '12345',
          );

      expect(package.filePaths, hasLength(1));
      final zipPath = package.filePaths.single;
      expect(
        zipPath.split(Platform.pathSeparator).last,
        'dolabi_try_on_package_12345.zip',
      );
      final archive = ZipDecoder().decodeBytes(
        await File(zipPath).readAsBytes(),
      );
      expect(
        archive.files.map((file) => file.name),
        containsAll([
          'person.png',
          'garment.png',
          'manual_mask.png',
          'catvton_kaggle.ipynb',
          'README.txt',
        ]),
      );
      expect(
        image.decodeImage(
          Uint8List.fromList(
            List<int>.from(archive.findFile('person.png')!.content as List),
          ),
        ),
        isNotNull,
      );
      expect(
        archive.findFile('catvton_kaggle.ipynb')!.content,
        orderedEquals(notebook),
      );
      expect(
        utf8.decode(archive.findFile('README.txt')!.content as List<int>),
        contains('private Dataset'),
      );
      final notebookJson = jsonDecode(utf8.decode(notebook)) as Map;
      final notebookCode = (notebookJson['cells'] as List)
          .where((cell) => cell['cell_type'] == 'code')
          .map((cell) => (cell['source'] as List).join())
          .join('\n');
      expect(notebookCode, contains('INPUT_MODE = "dolabi_package"'));
      expect(notebookCode, contains('manual_mask.png'));
      expect(notebookCode, contains('catvton_result.png'));
      const workflow = ManualTryOnWorkflow();
      workflow.validateMask(
        Uint8List.fromList(
          List<int>.from(archive.findFile('manual_mask.png')!.content as List),
        ),
        width: 8,
        height: 6,
      );
      final packageDirectory = package.directory!;
      await package.delete();
      expect(await packageDirectory.exists(), isFalse);
    },
  );

  test(
    'prepares browser share files without using the local filesystem',
    () async {
      final package = await ManualTryOnWorkflow(isWeb: true).createSharePackage(
        personImage: _pngBytes(),
        garmentImage: _pngBytes(),
        maskImage: _maskBytes(),
        notebook: Uint8List.fromList([123, 125]),
        instructions: Uint8List.fromList([80, 75]),
        jobId: '12345',
      );

      expect(package.directory, isNull);
      expect(package.filePaths, isEmpty);
      expect(package.webFiles, hasLength(1));
      expect(package.webFiles.single.name, 'dolabi_try_on_package_12345.zip');
      final archive = ZipDecoder().decodeBytes(package.webFiles.single.bytes);
      expect(
        archive.files.map((file) => file.name),
        containsAll([
          'person.png',
          'garment.png',
          'manual_mask.png',
          'catvton_kaggle.ipynb',
          'README.txt',
        ]),
      );
    },
  );

  test(
    'saves only confirmed imported images and isolates account ownership',
    () async {
      final accountAStore = storeFor(_accountA);
      final saved = await accountAStore.saveImportedResult(
        bytes: _pngBytes(),
        job: _job(),
        userConfirmedOfficialNotebookOutput: true,
      );
      final accountBStore = storeFor(_accountB);

      expect(await File(saved.imagePath).exists(), isTrue);
      expect((await accountAStore.getResults()).single.id, saved.id);
      expect(await accountBStore.getResults(), isEmpty);
      await expectLater(accountBStore.deleteResult(saved.id), throwsStateError);
      expect(await File(saved.imagePath).exists(), isTrue);

      await accountAStore.deleteResult(saved.id);
      expect(await File(saved.imagePath).exists(), isFalse);
      expect(await accountAStore.getResults(), isEmpty);
    },
  );

  test('reopened store reads the persisted imported image bytes', () async {
    final saved = await storeFor(_accountA).saveImportedResult(
      bytes: _pngBytes(),
      job: _job(),
      userConfirmedOfficialNotebookOutput: true,
    );
    final reopenedStore = storeFor(_accountA);

    final results = await reopenedStore.getResults();
    expect(results, hasLength(1));
    expect(results.single.id, saved.id);
    expect(
      await reopenedStore.readResultImageBytes(results.single),
      _pngBytes(),
    );
  });

  test('saves remote results locally only for the active account', () async {
    final accountAStore = storeFor(_accountA);
    final saved = await accountAStore.saveRemoteResult(
      bytes: _pngBytes(),
      ownerId: _accountA,
      garmentName: 'Blue shirt',
    );

    expect(saved.ownerId, _accountA);
    expect(await File(saved.imagePath).exists(), isTrue);
    await expectLater(
      storeFor(_accountB).saveRemoteResult(
        bytes: _pngBytes(),
        ownerId: _accountA,
        garmentName: 'Blue shirt',
      ),
      throwsStateError,
    );
    await accountAStore.deleteResult(saved.id);
  });

  test(
    'guest results remain separate and unconfirmed or mock results cannot save',
    () async {
      final guestStore = storeFor(null);
      final guestResult = await guestStore.saveImportedResult(
        bytes: _pngBytes(),
        job: _job(accountId: null),
        userConfirmedOfficialNotebookOutput: true,
      );

      expect(guestResult.ownerId, isNull);
      expect(await storeFor(_accountA).getResults(), isEmpty);
      await expectLater(
        guestStore.saveImportedResult(
          bytes: _pngBytes(),
          job: _job(accountId: null),
          userConfirmedOfficialNotebookOutput: false,
        ),
        throwsStateError,
      );
      await expectLater(
        guestStore.saveImportedResult(
          bytes: _pngBytes(),
          job: _job(accountId: null, status: TryOnJobStatus.mockTestOutput),
          userConfirmedOfficialNotebookOutput: true,
        ),
        throwsStateError,
      );
    },
  );

  test('Web results persist image bytes and remain account-scoped', () async {
    final webImages = _MemoryWebTryOnImageStore();
    final accountAStore = storeFor(
      _accountA,
      isWeb: true,
      webImageStore: webImages,
    );
    final saved = await accountAStore.saveImportedResult(
      bytes: _pngBytes(),
      job: _job(),
      userConfirmedOfficialNotebookOutput: true,
    );
    final accountBStore = storeFor(
      _accountB,
      isWeb: true,
      webImageStore: webImages,
    );

    expect(await accountAStore.readResultImageBytes(saved), _pngBytes());
    final storedResults = await accountAStore.getResults();
    expect(storedResults, hasLength(1));
    expect(storedResults.single.id, saved.id);
    expect(storedResults.single.imagePath, saved.imagePath);
    expect(await accountBStore.getResults(), isEmpty);
    await expectLater(
      accountBStore.readResultImageBytes(saved),
      throwsStateError,
    );

    await accountAStore.deleteResult(saved.id);
    expect(await accountAStore.getResults(), isEmpty);
    expect(
      await webImages.read(
        LocalTryOnResultStore.webImageKeyFor(_accountA, saved.id),
      ),
      isNull,
    );
  });

  test(
    'rejects saving a job created under a different active account',
    () async {
      await expectLater(
        storeFor(_accountB).saveImportedResult(
          bytes: _pngBytes(),
          job: _job(accountId: _accountA),
          userConfirmedOfficialNotebookOutput: true,
        ),
        throwsStateError,
      );
    },
  );
}

class _MemoryWebTryOnImageStore implements WebTryOnImageStore {
  final Map<String, Uint8List> _images = {};

  @override
  Future<void> delete(String key) async {
    _images.remove(key);
  }

  @override
  Future<Uint8List?> read(String key) async {
    final bytes = _images[key];
    return bytes == null ? null : Uint8List.fromList(bytes);
  }

  @override
  Future<void> save(String key, Uint8List bytes) async {
    _images[key] = Uint8List.fromList(bytes);
  }
}
