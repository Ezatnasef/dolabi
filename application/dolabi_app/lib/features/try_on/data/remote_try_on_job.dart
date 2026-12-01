class RemoteTryOnJob {
  const RemoteTryOnJob({
    required this.id,
    required this.garmentId,
    required this.status,
    required this.createdAt,
    this.errorCode,
    this.errorMessage,
    this.attempts = 0,
    this.startedAt,
    this.completedAt,
    this.expiresAt,
    this.savedAt,
    this.resultUrl,
  });

  factory RemoteTryOnJob.fromJson(Map<String, dynamic> json) {
    final status = RemoteTryOnJobStatus.values.where(
      (value) => value.wireValue == json['status'],
    );
    if (json['id'] is! String ||
        status.isEmpty ||
        json['created_at'] is! String) {
      throw const FormatException('The remote try-on job response is invalid.');
    }
    return RemoteTryOnJob(
      id: json['id'] as String,
      garmentId: json['garment_id'] as String? ?? '',
      status: status.first,
      createdAt: DateTime.parse(json['created_at'] as String),
      errorCode: json['error_code'] as String?,
      errorMessage: json['error_message'] as String?,
      attempts: json['attempts'] as int? ?? 0,
      startedAt: _date(json['started_at']),
      completedAt: _date(json['completed_at']),
      expiresAt: _date(json['expires_at']),
      savedAt: _date(json['saved_at']),
      resultUrl: json['result_url'] as String?,
    );
  }

  final String id;
  final String garmentId;
  final RemoteTryOnJobStatus status;
  final DateTime createdAt;
  final String? errorCode;
  final String? errorMessage;
  final int attempts;
  final DateTime? startedAt;
  final DateTime? completedAt;
  final DateTime? expiresAt;
  final DateTime? savedAt;
  final String? resultUrl;

  RemoteTryOnJob copyWithStatus(RemoteTryOnJobStatus value) => RemoteTryOnJob(
    id: id,
    garmentId: garmentId,
    status: value,
    createdAt: createdAt,
    errorCode: errorCode,
    errorMessage: errorMessage,
    attempts: attempts,
    startedAt: startedAt,
    completedAt: completedAt,
    expiresAt: expiresAt,
    savedAt: savedAt,
    resultUrl: resultUrl,
  );

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}

enum RemoteTryOnJobStatus {
  awaitingUpload,
  queued,
  processing,
  completed,
  failed,
  cancelled,
  expired,
}

extension RemoteTryOnJobStatusWireValue on RemoteTryOnJobStatus {
  String get wireValue => switch (this) {
    RemoteTryOnJobStatus.awaitingUpload => 'awaiting_upload',
    RemoteTryOnJobStatus.queued => 'queued',
    RemoteTryOnJobStatus.processing => 'processing',
    RemoteTryOnJobStatus.completed => 'completed',
    RemoteTryOnJobStatus.failed => 'failed',
    RemoteTryOnJobStatus.cancelled => 'cancelled',
    RemoteTryOnJobStatus.expired => 'expired',
  };
}

class RemoteTryOnUploadIntent {
  const RemoteTryOnUploadIntent({
    required this.job,
    required this.uploadPath,
  });

  final RemoteTryOnJob job;
  final String uploadPath;
}

class RemoteTryOnException implements Exception {
  const RemoteTryOnException(this.code);

  final String code;

  @override
  String toString() => 'RemoteTryOnException($code)';
}
