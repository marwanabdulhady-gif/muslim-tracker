import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import 'account_deletion.dart';
import 'photos/photo_store_stub.dart' if (dart.library.io) 'photos/photo_store_io.dart';
import 'voice/voice_files_stub.dart' if (dart.library.io) 'voice/voice_files_io.dart';

/// Opens the app from the link in the password reset email. It must match the
/// intent filter in AndroidManifest.xml and be listed under Authentication >
/// URL Configuration > Redirect URLs in Supabase.
const passwordResetLink = 'com.marwanabdulhady.korrasti://reset-password';

class AuthService {
  final SupabaseClient _client;

  AuthService({SupabaseClient? client}) : _client = client ?? Supabase.instance.client;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;
  User? get currentUser => _client.auth.currentUser;

  Future<AuthResponse> signUp({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signUp(
      email: email,
      password: password,
    );
  }

  Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    return await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
  }

  /// Opens Google's sign-in in the browser and comes back to the app.
  ///
  /// The Google provider is switched on in the Supabase dashboard
  /// (Authentication → Providers → Google) with the web client; this only
  /// needs the app's deep link back, which is in the dashboard's redirect
  /// allow list and in the Android manifest. On the web the browser
  /// returns to this origin instead.
  ///
  /// Returns whether the browser was opened. On success the session
  /// arrives through [authStateChanges] once the browser returns.
  Future<bool> signInWithGoogle() async {
    return _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: kIsWeb ? Uri.base.origin : SupabaseConfig.authRedirectUrl,
      authScreenLaunchMode: LaunchMode.externalApplication,
    );
  }

  Future<void> signOut() async {
    await _client.auth.signOut();
  }

  /// Checks the current password, then sets a new one.
  /// Throws [AuthException] (bad current password, weak password, offline…).
  Future<void> changePassword({required String current, required String next}) async {
    final email = _client.auth.currentUser?.email;
    if (email == null) throw const AuthException('not signed in');
    await _client.auth.signInWithPassword(email: email, password: current);
    await _client.auth.updateUser(UserAttributes(password: next));
  }

  /// Emails a link that opens the app to choose a new password.
  /// It only works on the phone that asked for it.
  Future<void> sendPasswordReset(String email) async {
    await _client.auth.resetPasswordForEmail(email, redirectTo: passwordResetLink);
  }

  /// Sets a new password for the user who opened the reset link.
  Future<void> setNewPassword(String next) async {
    await _client.auth.updateUser(UserAttributes(password: next));
  }

  /// Checks the password, deletes the account with everything saved online,
  /// then signs out and clears this phone.
  /// Throws, leaving everything as it was, if the password is wrong or the
  /// server could not delete the account.
  Future<void> deleteAccount({required String password}) async {
    final user = _client.auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) throw const AuthException('not signed in');
    await _client.auth.signInWithPassword(email: email, password: password);
    await _client.rpc('delete_my_account');
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // The account is already gone; the session on this phone is dropped anyway.
    }
    // Last, so nothing still open writes the old data back.
    await wipePhoneData(user.id);
    await createVoiceFiles().wipe(user.id);
    await createPhotoStore().wipe(user.id);
  }
}
