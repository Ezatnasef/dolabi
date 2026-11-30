import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/generated/app_localizations.dart';
import '../../../core/services/local_image_storage.dart';
import '../../../core/services/manual_try_on_workflow.dart';
import '../../../core/services/photo_permission_service.dart';
import '../../../core/theme/app_spacing.dart';
import '../../closet/data/wardrobe_repository.dart';
import '../../../features/try_on/data/remote_try_on_job.dart';
import '../../../features/try_on/data/remote_try_on_repository.dart';
import '../../../providers/app_providers.dart';
import '../../../shared/models/models.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/photo_preview.dart';
import 'try_on_mask_editor.dart';

class TryOnScreen extends ConsumerStatefulWidget {
  const TryOnScreen({this.initialItemIds = const [], super.key});

  final List<int> initialItemIds;

  @override
  ConsumerState<TryOnScreen> createState() => _TryOnScreenState();
}

class _TryOnScreenState extends ConsumerState<TryOnScreen> {
  static const _kaggleNewNotebookUrl = 'https://www.kaggle.com/code/new';
  static const _notebookAsset =
      'ml/virtual_try_on/catvton/kaggle/catvton_kaggle.ipynb';
  static const _packageInstructionsAsset =
      'ml/virtual_try_on/catvton/kaggle/KAGGLE_PACKAGE_README.txt';

  final _picker = ImagePicker();
  final _workflow = const ManualTryOnWorkflow();
  int? _selectedItemId;
  String? _temporaryPersonPath;
  TryOnJob? _job;
  RemoteTryOnJob? _remoteJob;
  RemoteTryOnJob? _pendingRemoteJob;
  RemoteTryOnUploadIntent? _remoteUploadIntent;
  String? _remoteIdempotencyKey;
  String? _remoteGarmentName;
  String? _remoteAccountId;
  String? _tryOnStateAccountKey;
  bool _remoteUploadComplete = false;
  Uint8List? _jobPersonBytes;
  Uint8List? _jobGarmentBytes;
  Uint8List? _jobMaskBytes;
  Uint8List? _pendingResultBytes;
  bool _busy = false;

  ClothingItem? _selectedTop(List<ClothingItem> items) {
    final id =
        _selectedItemId ??
        items
            .where(
              (item) =>
                  item.category == ClothingCategory.tops &&
                  widget.initialItemIds.contains(item.id),
            )
            .map((item) => item.id)
            .firstOrNull;
    for (final item in items) {
      if (item.id == id) return item;
    }
    return null;
  }

  Future<void> _addPersonPhoto() async {
    final strings = AppLocalizations.of(context)!;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.permissionTitle),
        content: Text(strings.permissionPhotos),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.onboardingNext),
          ),
        ],
      ),
    );
    if (accepted != true) return;
    final permission = await PhotoPermissionService.request(camera: false);
    if (!permission.isGranted && !permission.isLimited) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(strings.permissionPhotos),
            action: permission.isPermanentlyDenied
                ? SnackBarAction(
                    label: strings.settings,
                    onPressed: openAppSettings,
                  )
                : null,
          ),
        );
      }
      return;
    }

    try {
      final selected = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 88,
        maxWidth: 2048,
        maxHeight: 3072,
      );
      if (selected == null || !mounted) return;
      setState(() {
        _clearBytes(_pendingResultBytes);
        _clearBytes(_jobPersonBytes);
        _clearBytes(_jobGarmentBytes);
        _clearBytes(_jobMaskBytes);
        _temporaryPersonPath = selected.path;
        _job = null;
        _jobPersonBytes = null;
        _jobGarmentBytes = null;
        _jobMaskBytes = null;
        _pendingResultBytes = null;
        _pendingRemoteJob = null;
        _remoteUploadIntent = null;
        _remoteIdempotencyKey = null;
        _remoteUploadComplete = false;
      });
    } catch (error) {
      if (mounted) {
        debugPrint(
          'Could not select a temporary try-on photo: ${error.runtimeType}.',
        );
        _showMessage(strings.errorGeneric);
      }
    }
  }

  Future<Uint8List> _readImage(String source) async {
    final uri = Uri.tryParse(source);
    if (uri != null &&
        (uri.scheme == 'http' ||
            uri.scheme == 'https' ||
            (kIsWeb && (uri.scheme == 'blob' || uri.scheme == 'data')))) {
      final data = await NetworkAssetBundle(uri).load(source);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    }
    final file = File(source);
    if (!await file.exists() ||
        await file.length() > LocalImageStorage.maxImageBytes) {
      throw const FormatException('Image file is missing or too large.');
    }
    return file.readAsBytes();
  }

  Future<void> _createJob(String personPath, ClothingItem garment) async {
    final strings = AppLocalizations.of(context)!;
    if (_busy) return;
    final selection = TryOnSelection(
      personImagePath: personPath,
      garment: garment,
    );
    if (!selection.canPrepareJob) {
      _showMessage(strings.tryOnInputNotSupported);
      return;
    }
    if (garment.photoPath == null) {
      _showMessage(strings.tryOnGarmentPhotoRequired);
      return;
    }

    late final Uint8List personBytes;
    late final Uint8List garmentBytes;
    Uint8List? preparedPersonBytes;
    try {
      preparedPersonBytes = _workflow.normalizeImage(
        await _readImage(personPath),
      );
      personBytes = preparedPersonBytes;
      garmentBytes = _workflow.normalizeImage(
        await _readImage(garment.photoPath!),
      );
    } catch (error) {
      _clearBytes(preparedPersonBytes);
      _showMessage(strings.tryOnInputNotSupported);
      debugPrint('Try-on input validation failed: ${error.runtimeType}.');
      return;
    }
    if (!mounted) {
      _clearBytes(personBytes);
      _clearBytes(garmentBytes);
      return;
    }

    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.tryOnConsentTitle),
        content: Text(strings.tryOnConsentMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.tryOnCreateJob),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) {
      _clearBytes(personBytes);
      _clearBytes(garmentBytes);
      return;
    }

    final maskBytes = await showTryOnMaskEditor(context, personBytes);
    if (maskBytes == null || !mounted) {
      _clearBytes(personBytes);
      _clearBytes(garmentBytes);
      _clearBytes(maskBytes);
      return;
    }
    try {
      final person = _workflow.validateImage(personBytes);
      _workflow.validateMask(
        maskBytes,
        width: person.width,
        height: person.height,
      );
    } on FormatException catch (error) {
      _clearBytes(personBytes);
      _clearBytes(garmentBytes);
      _clearBytes(maskBytes);
      _showMessage(error.message);
      return;
    }

    final job = TryOnJob.create(
      accountId: ref.read(accountIdProvider),
      personImagePath: personPath,
      garmentId: garment.id,
      garmentName: itemNameLabel(strings, garment.name),
    );
    setState(() {
      _clearBytes(_jobPersonBytes);
      _clearBytes(_jobGarmentBytes);
      _clearBytes(_jobMaskBytes);
      _clearBytes(_pendingResultBytes);
      _tryOnStateAccountKey = job.accountId ?? 'guest';
      _job = job;
      _jobPersonBytes = personBytes;
      _jobGarmentBytes = garmentBytes;
      _jobMaskBytes = maskBytes;
      _pendingResultBytes = null;
    });
  }

  Future<void> _createRemoteJob(String personPath, ClothingItem garment) async {
    final strings = AppLocalizations.of(context)!;
    if (_busy) return;
    final repository = ref.read(remoteTryOnRepositoryProvider);
    final accountId = ref.read(accountIdProvider);
    if (repository == null || accountId == null) {
      _showMessage(strings.tryOnRemoteUnavailable);
      return;
    }
    if (_temporaryPersonPath == null) {
      _showMessage(strings.tryOnRemoteNeedTemporaryPhoto);
      return;
    }
    if (garment.photoPath == null) {
      _showMessage(strings.tryOnGarmentPhotoRequired);
      return;
    }

    late final Uint8List personBytes;
    late final String contentType;
    try {
      final validatedPerson = _workflow.validateImage(
        await _readImage(personPath),
      );
      personBytes = validatedPerson.bytes;
      contentType = switch (validatedPerson.extension) {
        '.png' => 'image/png',
        '.jpg' => 'image/jpeg',
        '.webp' => 'image/webp',
        _ => throw const FormatException('Unsupported image type.'),
      };
      _workflow.validateImage(await _readImage(garment.photoPath!));
    } catch (error) {
      debugPrint(
        'Remote try-on image validation failed: ${error.runtimeType}.',
      );
      _showMessage(strings.tryOnInputNotSupported);
      return;
    }
    if (!mounted) return;

    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.tryOnRemoteConsentTitle),
        content: Text(strings.tryOnRemoteConsentMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.tryOnRemoteSubmit),
          ),
        ],
      ),
    );
    if (approved != true || !mounted) return;

    setState(() => _busy = true);
    try {
      _remoteAccountId = accountId;
      _tryOnStateAccountKey = accountId;
      final resolver = ref.read(wardrobeRepositoryProvider);
      final remoteResolver = switch (resolver) {
        RemoteGarmentIdResolver value => value,
        _ => null,
      };
      if (remoteResolver == null) {
        _showMessage(strings.tryOnRemoteSyncRequired);
        return;
      }
      final garmentId = await remoteResolver.resolveRemoteGarmentId(garment.id);
      if (garmentId == null) {
        _showMessage(strings.tryOnRemoteSyncRequired);
        return;
      }
      if (_remoteIdempotencyKey == null) {
        _remoteIdempotencyKey = RemoteTryOnRepository.newIdempotencyKey();
        _remoteUploadComplete = false;
      }
      final intent =
          _remoteUploadIntent ??
          await repository.createJob(
            garmentId: garmentId,
            idempotencyKey: _remoteIdempotencyKey!,
          );
      _remoteUploadIntent = intent;
      _remoteGarmentName = itemNameLabel(strings, garment.name);
      _remoteAccountId = accountId;
      if (mounted) setState(() => _remoteJob = intent.job);

      var job = intent.job;
      if (job.status == RemoteTryOnJobStatus.awaitingUpload) {
        if (_remoteUploadComplete) {
          job = await repository.submit(job.id);
        } else {
          try {
            job = await repository.submit(job.id);
          } on RemoteTryOnException catch (error) {
            if (error.code != 'PERSON_IMAGE_MISSING') rethrow;
            _showMessage(strings.tryOnRemoteUploading);
            await repository.uploadPersonImage(
              intent: intent,
              bytes: personBytes,
              contentType: contentType,
            );
            _remoteUploadComplete = true;
            job = await repository.submit(job.id);
          }
        }
      }
      _remoteUploadIntent = null;
      _remoteIdempotencyKey = null;
      if (mounted) {
        setState(() {
          _remoteJob = job;
          _busy = false;
        });
        ref.invalidate(remoteTryOnJobsProvider);
      }
      await _pollRemoteJob(repository, job);
    } on RemoteTryOnException catch (error) {
      if (mounted) _showMessage(_remoteFailureMessage(strings, error.code));
    } catch (error) {
      debugPrint('Remote try-on submission failed: ${error.runtimeType}.');
      if (mounted) _showMessage(strings.tryOnRemoteNetworkError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pollRemoteJob(
    RemoteTryOnRepository repository,
    RemoteTryOnJob initialJob,
  ) async {
    var job = initialJob;
    for (var attempt = 0; attempt < 60; attempt++) {
      if (!mounted || ref.read(accountIdProvider) != repository.accountId) {
        return;
      }
      if (job.status == RemoteTryOnJobStatus.completed) {
        await _loadRemoteResult(repository, job);
        return;
      }
      if (job.status == RemoteTryOnJobStatus.failed ||
          job.status == RemoteTryOnJobStatus.cancelled ||
          job.status == RemoteTryOnJobStatus.expired) {
        if (mounted) {
          _showMessage(
            _remoteStatusMessage(AppLocalizations.of(context)!, job.status),
          );
        }
        return;
      }
      await Future<void>.delayed(
        Duration(seconds: (2 + attempt ~/ 3).clamp(2, 15).toInt()),
      );
      if (!mounted || ref.read(accountIdProvider) != repository.accountId) {
        return;
      }
      try {
        job = await repository.getJob(job.id);
        if (mounted) setState(() => _remoteJob = job);
      } on RemoteTryOnException catch (error) {
        if (mounted) {
          _showMessage(
            _remoteFailureMessage(AppLocalizations.of(context)!, error.code),
          );
        }
        return;
      }
    }
    if (mounted) {
      _showMessage(AppLocalizations.of(context)!.tryOnRemoteNetworkError);
    }
  }

  Future<void> _loadRemoteResult(
    RemoteTryOnRepository repository,
    RemoteTryOnJob job,
  ) async {
    try {
      var current = job.resultUrl == null
          ? await repository.getJob(job.id)
          : job;
      if (current.resultUrl == null) {
        throw const RemoteTryOnException('RESULT_UNAVAILABLE');
      }
      Uint8List bytes;
      try {
        bytes = await _downloadRemoteImage(current.resultUrl!);
      } on Exception {
        current = await repository.getJob(job.id);
        if (current.resultUrl == null) rethrow;
        bytes = await _downloadRemoteImage(current.resultUrl!);
      }
      final validated = _workflow.validateImage(bytes);
      if (!mounted || ref.read(accountIdProvider) != repository.accountId) {
        _clearBytes(validated.bytes);
        return;
      }
      setState(() {
        _remoteJob = current;
        _pendingRemoteJob = current;
        _remoteAccountId = repository.accountId;
        _tryOnStateAccountKey = repository.accountId;
        _pendingResultBytes = validated.bytes;
      });
      _showMessage(AppLocalizations.of(context)!.tryOnRemoteCompleted);
    } on RemoteTryOnException catch (error) {
      if (mounted) {
        _showMessage(
          _remoteFailureMessage(AppLocalizations.of(context)!, error.code),
        );
      }
    } on Exception catch (error) {
      debugPrint(
        'Could not download the remote try-on result: ${error.runtimeType}.',
      );
      if (mounted) {
        _showMessage(AppLocalizations.of(context)!.tryOnRemoteNetworkError);
      }
    }
  }

  Future<Uint8List> _downloadRemoteImage(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https') {
      throw const FormatException('The result URL is invalid.');
    }
    final response = await NetworkAssetBundle(uri).load(url);
    return response.buffer.asUint8List(
      response.offsetInBytes,
      response.lengthInBytes,
    );
  }

  Future<void> _resumeRemoteJob(RemoteTryOnJob job) async {
    final strings = AppLocalizations.of(context)!;
    final repository = ref.read(remoteTryOnRepositoryProvider);
    if (repository == null) {
      _showMessage(strings.tryOnRemoteUnavailable);
      return;
    }
    setState(() => _busy = true);
    try {
      var current = await repository.getJob(job.id);
      _remoteAccountId = repository.accountId;
      _tryOnStateAccountKey = repository.accountId;
      if (current.status == RemoteTryOnJobStatus.awaitingUpload) {
        final personPath = _temporaryPersonPath;
        if (personPath == null) {
          _showMessage(strings.tryOnRemoteNeedTemporaryPhoto);
          return;
        }
        if (!mounted) return;
        final approved = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: Text(strings.tryOnRemoteConsentTitle),
            content: Text(strings.tryOnRemoteConsentMessage),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(strings.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(strings.tryOnRemoteSubmit),
              ),
            ],
          ),
        );
        if (approved != true || !mounted) return;
        final validated = _workflow.validateImage(await _readImage(personPath));
        final contentType = switch (validated.extension) {
          '.png' => 'image/png',
          '.jpg' => 'image/jpeg',
          '.webp' => 'image/webp',
          _ => throw const FormatException('Unsupported image type.'),
        };
        final intent = await repository.createUploadIntent(current.id);
        _remoteUploadIntent = intent;
        _remoteUploadComplete = false;
        try {
          current = await repository.submit(current.id);
        } on RemoteTryOnException catch (error) {
          if (error.code != 'PERSON_IMAGE_MISSING') rethrow;
          _showMessage(strings.tryOnRemoteUploading);
          await repository.uploadPersonImage(
            intent: intent,
            bytes: validated.bytes,
            contentType: contentType,
          );
          _remoteUploadComplete = true;
          current = await repository.submit(current.id);
        }
        _remoteUploadIntent = null;
      }
      if (mounted) setState(() => _remoteJob = current);
      if (current.status == RemoteTryOnJobStatus.completed) {
        await _loadRemoteResult(repository, current);
      } else {
        await _pollRemoteJob(repository, current);
      }
    } on RemoteTryOnException catch (error) {
      if (mounted) _showMessage(_remoteFailureMessage(strings, error.code));
    } on Exception catch (error) {
      debugPrint('Could not resume remote try-on: ${error.runtimeType}.');
      if (mounted) _showMessage(strings.tryOnRemoteNetworkError);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _cancelRemoteJob(RemoteTryOnJob job) async {
    final repository = ref.read(remoteTryOnRepositoryProvider);
    if (repository == null) return;
    try {
      await repository.cancel(job.id);
      if (mounted) {
        setState(() {
          _remoteJob = job.copyWithStatus(RemoteTryOnJobStatus.cancelled);
          _pendingRemoteJob = null;
          _clearBytes(_pendingResultBytes);
          _pendingResultBytes = null;
        });
        ref.invalidate(remoteTryOnJobsProvider);
        _showMessage(AppLocalizations.of(context)!.tryOnRemoteCancelled);
      }
    } on RemoteTryOnException catch (error) {
      if (mounted) {
        _showMessage(
          _remoteFailureMessage(AppLocalizations.of(context)!, error.code),
        );
      }
    }
  }

  Future<void> _deleteRemoteJob(RemoteTryOnJob job) async {
    final repository = ref.read(remoteTryOnRepositoryProvider);
    if (repository == null) return;
    try {
      await repository.delete(job.id);
      if (mounted) {
        if (_pendingRemoteJob?.id == job.id) {
          _clearBytes(_pendingResultBytes);
          _pendingResultBytes = null;
          _pendingRemoteJob = null;
        }
        ref.invalidate(remoteTryOnJobsProvider);
      }
    } on RemoteTryOnException catch (error) {
      if (mounted) {
        _showMessage(
          _remoteFailureMessage(AppLocalizations.of(context)!, error.code),
        );
      }
    }
  }

  String _remoteFailureMessage(AppLocalizations strings, String code) =>
      code == 'ACCOUNT_CHANGED'
      ? strings.tryOnRemoteAccountChanged
      : code == 'TOO_MANY_ACTIVE_JOBS'
      ? strings.tryOnRemoteUnavailable
      : code == 'NETWORK_ERROR'
      ? strings.tryOnRemoteNetworkError
      : code == 'GARMENT_NOT_FOUND'
      ? strings.tryOnRemoteSyncRequired
      : strings.tryOnRemoteFailed;

  String _remoteStatusMessage(
    AppLocalizations strings,
    RemoteTryOnJobStatus status,
  ) => switch (status) {
    RemoteTryOnJobStatus.awaitingUpload => strings.tryOnRemoteUploading,
    RemoteTryOnJobStatus.queued => strings.tryOnRemoteQueued,
    RemoteTryOnJobStatus.processing => strings.tryOnRemoteProcessing,
    RemoteTryOnJobStatus.completed => strings.tryOnRemoteCompleted,
    RemoteTryOnJobStatus.failed => strings.tryOnRemoteFailed,
    RemoteTryOnJobStatus.cancelled => strings.tryOnRemoteCancelled,
    RemoteTryOnJobStatus.expired => strings.tryOnRemoteExpired,
  };

  Future<void> _shareNotebookAndImages() async {
    final strings = AppLocalizations.of(context)!;
    final job = _job;
    final personBytes = _jobPersonBytes;
    final garmentBytes = _jobGarmentBytes;
    final maskBytes = _jobMaskBytes;
    if (_busy ||
        job == null ||
        personBytes == null ||
        garmentBytes == null ||
        maskBytes == null) {
      return;
    }
    TryOnSharePackage? package;
    setState(() => _busy = true);
    try {
      final notebook = await rootBundle.load(_notebookAsset);
      final instructions = await rootBundle.load(_packageInstructionsAsset);
      final sharePackage = await _workflow.createSharePackage(
        personImage: personBytes,
        garmentImage: garmentBytes,
        maskImage: maskBytes,
        notebook: notebook.buffer.asUint8List(
          notebook.offsetInBytes,
          notebook.lengthInBytes,
        ),
        instructions: instructions.buffer.asUint8List(
          instructions.offsetInBytes,
          instructions.lengthInBytes,
        ),
        jobId: job.id,
      );
      package = sharePackage;
      final files = sharePackage.filePaths.isNotEmpty
          ? sharePackage.filePaths.map((filePath) => XFile(filePath)).toList()
          : sharePackage.webFiles
                .map(
                  (file) => XFile.fromData(
                    file.bytes,
                    name: file.name,
                    mimeType: file.mimeType,
                  ),
                )
                .toList();
      final shareResult = await SharePlus.instance.share(
        ShareParams(files: files, downloadFallbackEnabled: kIsWeb),
      );
      if (shareResult.status == ShareResultStatus.dismissed) {
        if (mounted) _showMessage(strings.tryOnShareCancelled);
        return;
      }
      if (mounted && _job?.status == TryOnJobStatus.waitingForInference) {
        setState(
          () => _job = _job!.transitionTo(TryOnJobStatus.notebookInstructions),
        );
      }
    } catch (error) {
      debugPrint(
        'Could not prepare the Kaggle share package: ${error.runtimeType}.',
      );
      if (mounted) _showMessage(strings.tryOnJobFailed);
    } finally {
      try {
        await package?.delete();
      } on FileSystemException catch (error) {
        debugPrint(
          'Could not remove temporary try-on share files: ${error.runtimeType}.',
        );
        if (mounted) _showMessage(strings.tryOnJobFailed);
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openKaggle() async {
    final strings = AppLocalizations.of(context)!;
    try {
      final opened = await launchUrl(
        Uri.parse(_kaggleNewNotebookUrl),
        mode: LaunchMode.externalApplication,
      );
      if (!opened && mounted) _showMessage(strings.errorGeneric);
      if (opened &&
          mounted &&
          _job?.status == TryOnJobStatus.waitingForInference) {
        setState(
          () => _job = _job!.transitionTo(TryOnJobStatus.notebookInstructions),
        );
      }
    } catch (error) {
      debugPrint('Could not open Kaggle: ${error.runtimeType}.');
      if (mounted) _showMessage(strings.errorGeneric);
    }
  }

  Future<void> _importFromGallery() async {
    try {
      final selected = await _picker.pickImage(source: ImageSource.gallery);
      if (selected == null) return;
      await _confirmAndPreviewResult(await selected.readAsBytes());
    } catch (error) {
      debugPrint('Try-on result gallery import failed: ${error.runtimeType}.');
      if (mounted) {
        _showMessage(AppLocalizations.of(context)!.tryOnJobFailed);
      }
    }
  }

  Future<void> _importFromFiles() async {
    try {
      final selection = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      if (selection == null || selection.files.isEmpty) return;
      final file = selection.files.single;
      final bytes =
          file.bytes ??
          (file.path == null ? null : await File(file.path!).readAsBytes());
      if (bytes == null) throw const FormatException('No image data found.');
      await _confirmAndPreviewResult(bytes);
    } catch (error) {
      debugPrint('Try-on result file import failed: ${error.runtimeType}.');
      if (mounted) {
        _showMessage(AppLocalizations.of(context)!.tryOnJobFailed);
      }
    }
  }

  Future<void> _confirmAndPreviewResult(Uint8List bytes) async {
    final strings = AppLocalizations.of(context)!;
    late final ValidatedTryOnImage validated;
    try {
      validated = _workflow.validateImage(bytes);
    } on FormatException catch (error) {
      debugPrint('Rejected invalid try-on result: ${error.runtimeType}.');
      _showMessage(strings.tryOnInputNotSupported);
      return;
    }
    if (!mounted || _job == null) {
      _showMessage(strings.tryOnJobFailed);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.tryOnImportConsentTitle),
        content: Text(strings.tryOnImportConsentMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.tryOnImportGallery),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    var job = _job!;
    if (job.status == TryOnJobStatus.waitingForInference ||
        job.status == TryOnJobStatus.failed) {
      job = job.transitionTo(TryOnJobStatus.notebookInstructions);
    }
    setState(() {
      _pendingResultBytes = validated.bytes;
      _job = job.transitionTo(TryOnJobStatus.importedUserResult);
    });
  }

  Future<void> _saveImportedResult() async {
    final strings = AppLocalizations.of(context)!;
    final job = _job;
    final remoteJob = _pendingRemoteJob;
    final bytes = _pendingResultBytes;
    if (_busy || (job == null && remoteJob == null) || bytes == null) return;

    setState(() => _busy = true);
    try {
      if (remoteJob != null) {
        final ownerId = _remoteAccountId;
        if (ownerId == null || ref.read(accountIdProvider) != ownerId) {
          throw StateError(
            'The active account changed during this try-on job.',
          );
        }
        final repository = ref.read(remoteTryOnRepositoryProvider);
        if (repository == null) {
          throw const RemoteTryOnException('ACCOUNT_CHANGED');
        }
        await ref
            .read(tryOnResultStoreProvider)
            .saveRemoteResult(
              bytes: bytes,
              ownerId: ownerId,
              garmentName: _remoteGarmentName ?? strings.tryOnGenerated,
            );
        try {
          await repository.markSaved(remoteJob.id);
        } catch (error) {
          debugPrint(
            'Could not update remote try-on retention: ${error.runtimeType}.',
          );
          _clearBytes(bytes);
          if (mounted) {
            setState(() {
              _pendingResultBytes = null;
              _pendingRemoteJob = null;
            });
            ref.invalidate(tryOnSavedResultsProvider);
            ref.invalidate(remoteTryOnJobsProvider);
            _showMessage(strings.tryOnRemoteSaveSyncFailed);
          }
          return;
        }
        ref.invalidate(remoteTryOnJobsProvider);
      } else {
        if (ref.read(accountIdProvider) != job!.accountId) {
          throw StateError(
            'The active account changed during this try-on job.',
          );
        }
        await ref
            .read(tryOnResultStoreProvider)
            .saveImportedResult(
              bytes: bytes,
              job: job,
              userConfirmedOfficialNotebookOutput: true,
            );
      }
      _clearBytes(bytes);
      if (mounted) {
        setState(() {
          _pendingResultBytes = null;
          _pendingRemoteJob = null;
        });
        ref.invalidate(tryOnSavedResultsProvider);
        _showMessage(strings.tryOnResultSaved);
      }
    } catch (error) {
      debugPrint('Could not save try-on result: ${error.runtimeType}.');
      if (mounted) _showMessage(strings.tryOnJobFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _discardImportedResult() {
    final bytes = _pendingResultBytes;
    _clearBytes(bytes);
    if (!mounted) return;
    setState(() {
      _pendingResultBytes = null;
      _pendingRemoteJob = null;
      final job = _job;
      if (job?.status == TryOnJobStatus.importedUserResult) {
        _job = job!.transitionTo(TryOnJobStatus.notebookInstructions);
      }
    });
  }

  Future<void> _deleteSavedResult(SavedTryOnResult result) async {
    final strings = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(strings.tryOnDeleteResult),
        content: Text(strings.tryOnDeleteConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(strings.delete),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref.read(tryOnResultStoreProvider).deleteResult(result.id);
      ref.invalidate(tryOnSavedResultsProvider);
      if (mounted) _showMessage(strings.tryOnResultDeleted);
    } catch (error) {
      debugPrint('Could not delete try-on result: ${error.runtimeType}.');
      if (mounted) _showMessage(strings.errorGeneric);
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _clearBytes(Uint8List? bytes) {
    if (bytes != null) bytes.fillRange(0, bytes.length, 0);
  }

  void _clearRemoteState() {
    _clearBytes(_pendingResultBytes);
    if (!mounted) return;
    setState(() {
      _remoteJob = null;
      _pendingRemoteJob = null;
      _remoteUploadIntent = null;
      _remoteIdempotencyKey = null;
      _remoteGarmentName = null;
      _remoteAccountId = null;
      _tryOnStateAccountKey = null;
      _remoteUploadComplete = false;
      _temporaryPersonPath = null;
      _job = null;
      _clearBytes(_jobPersonBytes);
      _clearBytes(_jobGarmentBytes);
      _clearBytes(_jobMaskBytes);
      _jobPersonBytes = null;
      _jobGarmentBytes = null;
      _jobMaskBytes = null;
      _pendingResultBytes = null;
    });
  }

  @override
  void dispose() {
    _clearBytes(_jobPersonBytes);
    _clearBytes(_jobGarmentBytes);
    _clearBytes(_jobMaskBytes);
    _clearBytes(_pendingResultBytes);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context)!;
    final remoteEnabled = ref.watch(remoteTryOnEnabledProvider);
    final remoteJobs = ref.watch(remoteTryOnJobsProvider);
    final activeAccountId = ref.watch(accountIdProvider);
    final tryOnStateAccountMatches =
        _tryOnStateAccountKey == null ||
        _tryOnStateAccountKey == (activeAccountId ?? 'guest');
    ref.listen<String?>(accountIdProvider, (previous, next) {
      if (_tryOnStateAccountKey != null && previous != next) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          _clearRemoteState();
          _showMessage(strings.tryOnRemoteAccountChanged);
        });
      }
    });
    final profile = ref.watch(profileProvider);
    final items = ref.watch(itemsProvider);
    final savedResults = ref.watch(tryOnSavedResultsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(strings.tryOnTitle)),
      body: !tryOnStateAccountMatches
          ? const Center(child: CircularProgressIndicator())
          : profile.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, stack) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.page),
                  child: Text('${strings.errorGeneric}\n\n$error'),
                ),
              ),
              data: (user) {
                final person = _temporaryPersonPath ?? user.personPhotoPath;
                if (person == null) {
                  return EmptyState(
                    title: strings.noPersonPhoto,
                    subtitle: strings.privacyNote,
                    action: PrimaryButton(
                      expanded: false,
                      label: strings.addPersonPhoto,
                      onPressed: _addPersonPhoto,
                      icon: Icons.add_a_photo_outlined,
                    ),
                  );
                }
                return items.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, stack) =>
                      Center(child: Text(strings.errorGeneric)),
                  data: (wardrobe) {
                    final selectedTop = _selectedTop(wardrobe);
                    return ListView(
                      padding: const EdgeInsets.all(AppSpacing.page),
                      children: [
                        Text(
                          _pendingResultBytes == null
                              ? strings.tryOnPersonPhotoPreview
                              : strings.tryOnPreviewImported,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Container(
                          height: AppSpacing.tryOnPortraitHeight,
                          clipBehavior: Clip.antiAlias,
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.cardRadius,
                            ),
                          ),
                          child: _pendingResultBytes == null
                              ? buildPhotoPreview(
                                  person,
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Center(
                                        child: Text(strings.tryOnJobFailed),
                                      ),
                                )
                              : Image.memory(
                                  _pendingResultBytes!,
                                  fit: BoxFit.contain,
                                  errorBuilder: (context, error, stackTrace) =>
                                      Center(
                                        child: Text(strings.tryOnJobFailed),
                                      ),
                                ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _addPersonPhoto,
                          icon: const Icon(Icons.add_a_photo_outlined),
                          label: Text(strings.tryOnChooseTemporaryPhoto),
                        ),
                        if (_pendingResultBytes != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            strings.tryOnPreviewImported,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: FilledButton(
                                  onPressed: _busy ? null : _saveImportedResult,
                                  child: Text(
                                    _pendingRemoteJob == null
                                        ? strings.tryOnSaveResult
                                        : strings.tryOnRemoteSave,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: _busy
                                      ? null
                                      : _discardImportedResult,
                                  child: Text(strings.tryOnDiscardResult),
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        _NoticeCard(
                          icon: Icons.lock_outline,
                          text: strings.tryOnPrivacyNotice,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _NoticeCard(
                          icon: Icons.info_outline,
                          text: strings.tryOnModelLimit,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          strings.tryOnSelectTop,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (wardrobe.isEmpty)
                          Text(strings.noItemsSubtitle)
                        else
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: wardrobe.map((item) {
                              final selected = selectedTop?.id == item.id;
                              return FilterChip(
                                label: Text(itemNameLabel(strings, item.name)),
                                selected: selected,
                                onSelected: (value) {
                                  if (value &&
                                      !TryOnSelection.supportsGarment(
                                        item.category,
                                      )) {
                                    _showMessage(strings.tryOnModelLimit);
                                    return;
                                  }
                                  if (value && item.photoPath == null) {
                                    _showMessage(
                                      strings.tryOnGarmentPhotoRequired,
                                    );
                                    return;
                                  }
                                  setState(() {
                                    _selectedItemId = value
                                        ? item.id
                                        : (selected ? null : _selectedItemId);
                                  });
                                },
                              );
                            }).toList(),
                          ),
                        if (selectedTop?.photoPath != null) ...[
                          const SizedBox(height: AppSpacing.md),
                          Text(
                            strings.tryOnSelectedGarmentPreview,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            height: 180,
                            clipBehavior: Clip.antiAlias,
                            decoration: BoxDecoration(
                              color: Theme.of(context)
                                  .colorScheme
                                  .primaryContainer,
                              borderRadius: BorderRadius.circular(
                                AppSpacing.cardRadius,
                              ),
                            ),
                            child: buildPhotoPreview(
                              selectedTop!.photoPath!,
                              fit: BoxFit.contain,
                              errorBuilder: (context, error, stackTrace) =>
                                  Center(
                                    child: Text(strings.tryOnInputNotSupported),
                                  ),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        PrimaryButton(
                          label: strings.tryOnCreateJob,
                          onPressed:
                              _busy ||
                                  selectedTop == null ||
                                  selectedTop.photoPath == null
                              ? null
                              : () => _createJob(person, selectedTop),
                          icon: Icons.checkroom_rounded,
                        ),
                        if (remoteEnabled) ...[
                          const SizedBox(height: AppSpacing.sm),
                          OutlinedButton.icon(
                            onPressed:
                                _busy ||
                                    selectedTop == null ||
                                    _remoteJob?.status ==
                                        RemoteTryOnJobStatus.queued ||
                                    _remoteJob?.status ==
                                        RemoteTryOnJobStatus.processing ||
                                    selectedTop.photoPath == null
                                ? null
                                : () => _createRemoteJob(person, selectedTop),
                            icon: const Icon(Icons.cloud_upload_outlined),
                            label: Text(strings.tryOnRemoteSubmit),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          _buildRemoteJobs(strings, remoteJobs),
                        ],
                        if (_job != null) ...[
                          const SizedBox(height: AppSpacing.lg),
                          _buildJobGuidance(strings),
                        ],
                        const SizedBox(height: AppSpacing.lg),
                        _buildSavedResults(strings, savedResults),
                      ],
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildJobGuidance(AppLocalizations strings) {
    final job = _job!;
    final status = switch (job.status) {
      TryOnJobStatus.waitingForInference => strings.tryOnWaitingInference,
      TryOnJobStatus.notebookInstructions => strings.tryOnNotebookGuidance,
      TryOnJobStatus.importedUserResult => strings.tryOnPreviewImported,
      TryOnJobStatus.failed => strings.tryOnJobFailed,
      TryOnJobStatus.unavailable => strings.tryOnWaitingInference,
      TryOnJobStatus.mockTestOutput => strings.tryOnJobFailed,
    };
    final steps = [
      strings.tryOnStepOne,
      strings.tryOnStepTwo,
      strings.tryOnStepThree,
      strings.tryOnStepFour,
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(status, style: Theme.of(context).textTheme.titleMedium),
            if (job.status == TryOnJobStatus.notebookInstructions) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(strings.tryOnWaitingInference),
            ],
            const SizedBox(height: AppSpacing.sm),
            for (var index = 0; index < steps.length; index++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(child: Text('${index + 1}')),
                title: Text(steps[index]),
              ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _shareNotebookAndImages,
              icon: const Icon(Icons.ios_share),
              label: Text(strings.tryOnShareInputs),
            ),
            const SizedBox(height: AppSpacing.xs),
            FilledButton.tonalIcon(
              onPressed: _busy ? null : _openKaggle,
              icon: const Icon(Icons.open_in_new),
              label: Text(strings.tryOnOpenKaggle),
            ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: _busy ? null : _importFromGallery,
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(strings.tryOnImportGallery),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _importFromFiles,
              icon: const Icon(Icons.folder_open_outlined),
              label: Text(strings.tryOnImportFile),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              strings.tryOnKaggleUrlUnavailable,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRemoteJobs(
    AppLocalizations strings,
    AsyncValue<List<RemoteTryOnJob>> jobs,
  ) {
    return jobs.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(AppSpacing.sm),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stack) => Text(strings.tryOnRemoteUnavailable),
      data: (values) {
        if (values.isEmpty && _remoteJob == null) {
          return const SizedBox.shrink();
        }
        final currentJob = _remoteJob;
        final allJobs = <RemoteTryOnJob>[
          ?currentJob,
          ...values.where((job) => job.id != currentJob?.id),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (allJobs.isNotEmpty)
              Text(
                strings.tryOnRemoteProcessing,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            for (final job in allJobs)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _remoteStatusMessage(strings, job.status),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      Text(
                        job.errorMessage ?? job.createdAt.toLocal().toString(),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: [
                          if (job.status ==
                                  RemoteTryOnJobStatus.awaitingUpload ||
                              job.status == RemoteTryOnJobStatus.queued ||
                              job.status == RemoteTryOnJobStatus.processing ||
                              job.status == RemoteTryOnJobStatus.completed)
                            OutlinedButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _resumeRemoteJob(job),
                              icon: const Icon(Icons.open_in_new),
                              label: Text(strings.tryOnRemoteResume),
                            ),
                          if (job.status ==
                                  RemoteTryOnJobStatus.awaitingUpload ||
                              job.status == RemoteTryOnJobStatus.queued ||
                              job.status == RemoteTryOnJobStatus.processing)
                            TextButton.icon(
                              onPressed: _busy
                                  ? null
                                  : () => _cancelRemoteJob(job),
                              icon: const Icon(Icons.cancel_outlined),
                              label: Text(strings.cancel),
                            ),
                          TextButton.icon(
                            onPressed: _busy
                                ? null
                                : () => _deleteRemoteJob(job),
                            icon: const Icon(Icons.delete_outline),
                            label: Text(strings.tryOnRemoteDelete),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildSavedResults(
    AppLocalizations strings,
    AsyncValue<List<SavedTryOnResult>> savedResults,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          strings.tryOnLocalOnly,
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          strings.savedLooks,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        savedResults.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(AppSpacing.md),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, stack) => Text(strings.errorGeneric),
          data: (results) {
            if (results.isEmpty) return Text(strings.tryOnNoSavedResults);
            return Column(
              children: results.map((result) {
                return Card(
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(result.garmentName),
                        subtitle: Text(strings.tryOnPreviewImported),
                        trailing: IconButton(
                          tooltip: strings.tryOnDeleteResult,
                          onPressed: () => _deleteSavedResult(result),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                      FutureBuilder<Uint8List>(
                        future: ref
                            .read(tryOnResultStoreProvider)
                            .readResultImageBytes(result),
                        builder: (context, snapshot) {
                          if (!snapshot.hasData) {
                            if (snapshot.hasError) {
                              return Padding(
                                padding: const EdgeInsets.all(AppSpacing.md),
                                child: Text(strings.tryOnJobFailed),
                              );
                            }
                            return const Padding(
                              padding: EdgeInsets.all(AppSpacing.md),
                              child: Center(child: CircularProgressIndicator()),
                            );
                          }
                          return Image.memory(
                            snapshot.data!,
                            height: 240,
                            fit: BoxFit.contain,
                            errorBuilder: (context, error, stackTrace) =>
                                Padding(
                                  padding: const EdgeInsets.all(AppSpacing.md),
                                  child: Text(strings.tryOnJobFailed),
                                ),
                          );
                        },
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: Text(text)),
          ],
        ),
      ),
    );
  }
}
