import 'package:dolabi/core/services/account_deletion_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'reauthenticates and deletes remotely before clearing local data',
    () async {
      final events = <String>[];
      final service = AccountDeletionService(
        gateway: _FakeAccountDeletionGateway(events),
        clearLocalData: () async => events.add('clear-local'),
      );

      await service.deleteAccount('disposable-password');

      expect(events, [
        'reauthenticate',
        'delete-remote',
        'clear-local',
        'sign-out-local',
      ]);
    },
  );

  test('does not clear local data when remote deletion fails', () async {
    final events = <String>[];
    final gateway = _FakeAccountDeletionGateway(
      events,
      deleteError: StateError('remote deletion failed'),
    );
    final service = AccountDeletionService(
      gateway: gateway,
      clearLocalData: () async => events.add('clear-local'),
    );

    await expectLater(
      service.deleteAccount('disposable-password'),
      throwsA(isA<StateError>()),
    );
    expect(events, ['reauthenticate', 'delete-remote']);
  });

  test('signs out locally and reports local cleanup failure', () async {
    final events = <String>[];
    final service = AccountDeletionService(
      gateway: _FakeAccountDeletionGateway(events),
      clearLocalData: () async {
        events.add('clear-local');
        throw StateError('local cleanup failed');
      },
    );

    await expectLater(
      service.deleteAccount('disposable-password'),
      throwsA(isA<AccountDeletionFinalizationException>()),
    );
    expect(events, [
      'reauthenticate',
      'delete-remote',
      'clear-local',
      'sign-out-local',
    ]);
  });
}

class _FakeAccountDeletionGateway implements AccountDeletionGateway {
  _FakeAccountDeletionGateway(this.events, {this.deleteError});

  final List<String> events;
  final Object? deleteError;

  @override
  Future<void> reauthenticate(String password) async {
    expect(password, 'disposable-password');
    events.add('reauthenticate');
  }

  @override
  Future<void> deleteRemoteAccount() async {
    events.add('delete-remote');
    if (deleteError case final error?) throw error;
  }

  @override
  Future<void> signOutLocally() async => events.add('sign-out-local');
}
