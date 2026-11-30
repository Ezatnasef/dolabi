import 'package:dolabi/features/try_on/data/remote_try_on_job.dart';
import 'package:dolabi/features/try_on/data/remote_try_on_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses server job states without mixing local workflow states', () {
    final job = RemoteTryOnJob.fromJson({
      'id': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'garment_id': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      'status': 'processing',
      'created_at': '2026-11-15T12:00:00Z',
      'attempts': 1,
    });

    expect(job.status, RemoteTryOnJobStatus.processing);
    expect(job.attempts, 1);
    expect(
      job.copyWithStatus(RemoteTryOnJobStatus.cancelled).status,
      RemoteTryOnJobStatus.cancelled,
    );
    expect(
      () => RemoteTryOnJob.fromJson({
        'id': 'invalid',
        'garment_id': null,
        'status': 'mockTestOutput',
        'created_at': 'not-a-date',
      }),
      throwsFormatException,
    );
  });

  test('creates a UUID-shaped retry key', () {
    final key = RemoteTryOnRepository.newIdempotencyKey();

    expect(
      key,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
  });
}
