import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'account_deletion.dart';

/// Android hands the completed OAuth sign-in back to this app link.
///
/// This exact URL must be listed in Supabase Auth's Redirect URLs as well as
/// being handled by AndroidManifest.xml.
const googleSignInRedirectUrl = 'com.marwanabdulhady.korrasti://login-callback/';

class AuthService {
  final SupabaseClient _client = Supabase.instance.client;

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

  /// Starts Supabase's Google OAuth flow in the browser.
  ///
  /// Supabase Flutter receives the Android app link after the browser has
  /// finished. The auth-state stream then moves [AuthWrapper] into the app.
  /// Other platforms use the redirect configured by Supabase for that platform.
  Future<bool> signInWithGoogle() {
    final redirectTo = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? googleSignInRedirectUrl
        : null;
    return _client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectTo,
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
  }
}
