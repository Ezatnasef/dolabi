import 'dart:math';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'remote_try_on_job.dart';

class RemoteTryOnRepository {
  RemoteTryOnRepository({
    required this.client,
    required this.accountId,
  });

  final SupabaseClient client;
  final String accountId;
  static const _bucket = 'try-on-media';

  bool get _hasActiveAccount =>
      client.auth.currentUser?.id == accountId;

  Future<RemoteTryOnUploadIntent> createJob({
    required String garmentId,
    required String idempotencyKey,
  }) async {
    _requireAccount();
    final response = await _invoke('create', {
      'garment_id': garmentId,
      'idempotency_key': idempotencyKey,
    });
    final job = _jobFromResponse(response);
    final uploadPath = response['upload_path'];
    if (uploadPath is! String ||
        uploadPath != '$accountId/${job.id}/person.png') {
      throw const RemoteTryOnException('INVALID_RESPONSE');
    }
    return RemoteTryOnUploadIntent(job: job, uploadPath: uploadPath);
  }

  Future<void> uploadPersonImage({
    required RemoteTryOnUploadIntent intent,
    required Uint8List bytes,
    required String contentType,
  }) async {
    _requireAccount();
    if (!const {'image/png', 'image/jpeg', 'image/webp'}.contains(contentType)) {
      throw const RemoteTryOnException('UNSUPPORTED_IMAGE');
    }
    try {
      await client.storage.from(_bucket).uploadBinary(
        intent.uploadPath,
        bytes,
        fileOptions: FileOptions(contentType: contentType, upsert: false),
      );
    } on StorageException {
      throw const RemoteTryOnException('UPLOAD_FAILED');
    }
    _requireAccount();
  }

  Future<RemoteTryOnUploadIntent> createUploadIntent(String jobId) async {
    _requireAccount();
    final response = await _invoke('upload_intent', {'job_id': jobId});
    final job = _jobFromResponse(response);
    final uploadPath = response['upload_path'];
    if (uploadPath is! String ||
        uploadPath != '$accountId/${job.id}/person.png') {
      throw const RemoteTryOnException('INVALID_RESPONSE');
    }
    return RemoteTryOnUploadIntent(job: job, uploadPath: uploadPath);
  }

  Future<RemoteTryOnJob> submit(String jobId) async {
    _requireAccount();
    return _jobFromResponse(await _invoke('submit', {'job_id': jobId}));
  }

  Future<RemoteTryOnJob> getJob(String jobId) async {
    _requireAccount();
    return _jobFromResponse(await _invoke('get', {'job_id': jobId}));
  }

  Future<List<RemoteTryOnJob>> listJobs() async {
    _requireAccount();
    final response = await _invoke('list', const {});
    final jobs = response['jobs'];
    if (jobs is! List) throw const RemoteTryOnException('INVALID_RESPONSE');
    return jobs
        .whereType<Map>()
        .map((job) => RemoteTryOnJob.fromJson(Map<String, dynamic>.from(job)))
        .toList(growable: false);
  }

  Future<void> cancel(String jobId) async {
    _requireAccount();
    await _invoke('cancel', {'job_id': jobId});
  }

  Future<void> delete(String jobId) async {
    _requireAccount();
    await _invoke('delete', {'job_id': jobId});
  }

  Future<void> markSaved(String jobId) async {
    _requireAccount();
    await _invoke('save', {'job_id': jobId});
  }

  static String newIdempotencyKey() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<Map<String, dynamic>> _invoke(
    String action,
    Map<String, Object?> body,
  ) async {
    try {
      final response = await client.functions.invoke(
        'try-on-jobs',
        body: {'action': action, ...body},
      );
      if (response.data is! Map<String, dynamic>) {
        throw const RemoteTryOnException('INVALID_RESPONSE');
      }
      final data = response.data as Map<String, dynamic>;
      if (response.status >= 400) {
        throw RemoteTryOnException(data['error'] as String? ?? 'REQUEST_FAILED');
      }
      return data;
    } on FunctionException catch (error) {
      final details = error.details;
      final code = details is Map<String, dynamic>
          ? details['error'] as String?
          : null;
      throw RemoteTryOnException(code ?? 'NETWORK_ERROR');
    } on RemoteTryOnException {
      rethrow;
    } catch (_) {
      throw const RemoteTryOnException('NETWORK_ERROR');
    }
  }

  RemoteTryOnJob _jobFromResponse(Map<String, dynamic> response) {
    final value = response['job'];
    if (value is! Map<String, dynamic>) {
      throw const RemoteTryOnException('INVALID_RESPONSE');
    }
    return RemoteTryOnJob.fromJson(value);
  }

  void _requireAccount() {
    if (!_hasActiveAccount) {
      throw const RemoteTryOnException('ACCOUNT_CHANGED');
    }
  }
}
