import 'package:supabase_flutter/supabase_flutter.dart';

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
  const DolabiAuthService({this.client});

  final SupabaseClient? client;

  bool get isConfigured => client != null;

  DolabiAuthUser? get currentUser {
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
  }) => _requireClient().auth.signInWithPassword(
    email: email.trim(),
    password: password,
  );

  Future<void> sendPasswordResetEmail(String email) =>
      _requireClient().auth.resetPasswordForEmail(email.trim());

  Future<void> signOut() => _requireClient().auth.signOut();

  SupabaseClient _requireClient() {
    final supabase = client;
    if (supabase == null) {
      throw StateError('The account service has not been configured.');
    }
    return supabase;
  }
}
