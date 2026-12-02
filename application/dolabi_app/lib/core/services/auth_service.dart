import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dart:async';

class DemoAuthSession {
  DemoAuthSession._(this.preferences, this._currentUser);

  static const accountAId = 'd1111111-1111-4111-8111-111111111111';
  static const accountBId = 'd2222222-2222-4222-8222-222222222222';
  static const accountAEmail = 'dolabi.test.user1@example.com';
  static const accountBEmail = 'dolabi.test.user2@example.com';

  final SharedPreferences preferences;
  final _changes = StreamController<void>.broadcast();
  DolabiAuthUser? _currentUser;

  Stream<void> get changes => _changes.stream;
  DolabiAuthUser? get currentUser => _currentUser;

  static Future<DemoAuthSession> load(SharedPreferences preferences) async {
    final id = preferences.getString('dolabi_demo_current_account');
    return DemoAuthSession._(preferences, _userForId(id));
  }

  static DolabiAuthUser? _userForId(String? id) {
    if (id == accountAId) {
      return const DolabiAuthUser(
        id: accountAId,
        email: accountAEmail,
        displayName: 'Dolabi Demo User 1',
      );
    }
    if (id == accountBId) {
      return const DolabiAuthUser(
        id: accountBId,
        email: accountBEmail,
        displayName: 'Dolabi Demo User 2',
      );
    }
    return null;
  }

  Future<void> signIn(String email) async {
    final normalized = email.trim().toLowerCase();
    final id = normalized == accountAEmail
        ? accountAId
        : normalized == accountBEmail
        ? accountBId
        : null;
    if (id == null) throw ArgumentError.value(email, 'email');
    await preferences.setString('dolabi_demo_current_account', id);
    _currentUser = _userForId(id);
    _changes.add(null);
  }

  Future<void> signOut() async {
    await preferences.remove('dolabi_demo_current_account');
    _currentUser = null;
    _changes.add(null);
  }

  void dispose() => _changes.close();
}

class DolabiAuthUser {
  const DolabiAuthUser({
    required this.id,
    required this.email,
    required this.displayName,
  });

  final String id;
  final String? email;
  final String? displayName;

  factory DolabiAuthUser.fromSupabase(User user) {
    final metadataName = user.userMetadata?['display_name'];
    return DolabiAuthUser(
      id: user.id,
      email: user.email,
      displayName: metadataName is String ? metadataName : null,
    );
  }
}

class DolabiAuthService {
  const DolabiAuthService({this.client, this.demoSession});

  final SupabaseClient? client;
  final DemoAuthSession? demoSession;

  bool get isConfigured => client != null;
  bool get isDemoMode => client == null && demoSession != null;

  DolabiAuthUser? get currentUser {
    if (demoSession != null) return demoSession!.currentUser;
    final user = client?.auth.currentUser;
    return user == null ? null : DolabiAuthUser.fromSupabase(user);
  }

  Future<AuthResponse> createAccount({
    required String email,
    required String password,
    required String displayName,
  }) => _requireClient().auth.signUp(
    email: email.trim(),
    password: password,
    data: {'display_name': displayName.trim()},
  );

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    if (demoSession != null) {
      await demoSession!.signIn(email);
      return AuthResponse();
    }
    return _requireClient().auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> sendPasswordResetEmail(String email) =>
      _requireClient().auth.resetPasswordForEmail(email.trim());

  Future<void> signOut() async {
    if (demoSession != null) {
      await demoSession!.signOut();
      return;
    }
    await _requireClient().auth.signOut();
  }

  SupabaseClient _requireClient() {
    final supabase = client;
    if (supabase == null) {
      throw StateError('The account service has not been configured.');
    }
    return supabase;
  }
}
