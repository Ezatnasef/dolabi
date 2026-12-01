import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class AccountDeletionGateway {
  Future<void> reauthenticate(String password);
  Future<void> deleteRemoteAccount();
  Future<void> signOutLocally();
}

class SupabaseAccountDeletionGateway implements AccountDeletionGateway {
  const SupabaseAccountDeletionGateway({
    required this.client,
    required this.accountId,
    required this.email,
  });

  final SupabaseClient client;
  final String accountId;
  final String email;

  @override
  Future<void> reauthenticate(String password) async {
    final response = await client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    if (response.user?.id != accountId ||
        client.auth.currentUser?.id != accountId) {
      throw StateError('The signed-in account could not be verified.');
    }
  }

  @override
  Future<void> deleteRemoteAccount() async {
    final response = await client.functions.invoke('delete-account');
    final data = response.data;
    if (data is! Map || data['deleted'] != true) {
      throw StateError(
        'The account deletion service did not confirm deletion.',
      );
    }
  }

  @override
  Future<void> signOutLocally() =>
      client.auth.signOut(scope: SignOutScope.local);
}

class AccountDeletionService {
  const AccountDeletionService({
    required this.gateway,
    required this.clearLocalData,
  });

  final AccountDeletionGateway gateway;
  final Future<void> Function() clearLocalData;

  Future<void> deleteAccount(String password) async {
    await gateway.reauthenticate(password);
    await gateway.deleteRemoteAccount();

    Object? localCleanupError;
    try {
      await clearLocalData();
    } catch (error, stackTrace) {
      localCleanupError = error;
      debugPrint('Account deletion local cleanup failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    Object? signOutError;
    try {
      await gateway.signOutLocally();
    } catch (error, stackTrace) {
      signOutError = error;
      debugPrint('Account deletion local sign-out failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    }

    if (localCleanupError != null || signOutError != null) {
      throw const AccountDeletionFinalizationException();
    }
  }
}

class AccountDeletionFinalizationException implements Exception {
  const AccountDeletionFinalizationException();
}
