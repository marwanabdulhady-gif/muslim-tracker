import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/family/doors.dart';
import 'account_deletion.dart';
import 'knock_watch.dart';
import 'floating_coach.dart';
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
  Session? get currentSession => _client.auth.currentSession;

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

  /// ونس's web client in Google Cloud (project Wanas). Google puts it in the ID
  /// token it gives the phone, and Supabase's Google provider accepts only
  /// tokens meant for it. An identifier, not a secret.
  static const googleWebClientId = '506003936857-afeh4os9ld1qiaj81navmma2756kitb3.apps.googleusercontent.com';
  static Future<void>? _googleReady;

  /// Signs in with the Google account the person picks on the phone.
  /// Returns null when they close the picker; throws on any other failure.
  Future<AuthResponse?> signInWithGoogle() async {
    final idToken = await _googleIdToken();
    if (idToken == null) return null;
    return _client.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken);
  }

  /// The Google picker; null when the person closes it.
  Future<String?> _googleIdToken() async {
    final google = GoogleSignIn.instance;
    await (_googleReady ??= google.initialize(serverClientId: googleWebClientId));
    final GoogleSignInAccount account;
    try {
      account = await google.authenticate();
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled || e.code == GoogleSignInExceptionCode.interrupted) return null;
      rethrow;
    }
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AuthException('Google gave no sign-in token');
    return idToken;
  }

  /// Google's own id for the person in an ID token (its `sub`).
  static String? googleSubject(String idToken) {
    try {
      final part = idToken.split('.')[1];
      final claims = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(part)))) as Map<String, dynamic>;
      return claims['sub'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// Whether the signed-in account has a password of its own, or came in
  /// only through Google and so has nothing to type.
  bool get hasPassword {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    final providers = [for (final i in user.identities ?? const <UserIdentity>[]) i.provider];
    if (providers.isEmpty) return (user.appMetadata['provider'] ?? 'email') == 'email';
    return providers.contains('email');
  }

  /// Signed in with Google and no password to type, so the password steps don't apply.
  bool get googleOnly => usesGoogle && !hasPassword;

  bool get usesGoogle {
    final user = _client.auth.currentUser;
    if (user == null) return false;
    return [for (final i in user.identities ?? const <UserIdentity>[]) i.provider].contains('google') || user.appMetadata['provider'] == 'google';
  }

  Future<void> signOut() async {
    await KnockWatch.stop(SupabaseDoorsBackend()); // while the account can still end its key
    await _client.auth.signOut();
    if (_googleReady != null) {
      try {
        await GoogleSignIn.instance.signOut(); // so the next person picks their own account
      } catch (_) {}
    }
    await FloatingCoach.clear(); // the day must not stay on screen for the next person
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
  /// With no password (a Google account), the person confirms by picking the
  /// same Google account again; it must be the one signed in.
  Future<void> deleteAccount({String? password}) async {
    final user = _client.auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) throw const AuthException('not signed in');
    if (password != null) {
      await _client.auth.signInWithPassword(email: email, password: password);
    } else {
      // Checked before signing in with it, so a different account can't take this one's place.
      final idToken = await _googleIdToken();
      if (idToken == null) throw const AuthException('cancelled');
      final mine = [for (final i in user.identities ?? const <UserIdentity>[]) if (i.provider == 'google') i.id];
      if (!mine.contains(googleSubject(idToken))) throw const AuthException('a different Google account');
      await _client.auth.signInWithIdToken(provider: OAuthProvider.google, idToken: idToken);
    }
    await _client.rpc('delete_my_account');
    try {
      await _client.auth.signOut(scope: SignOutScope.local);
    } catch (_) {
      // The account is already gone; the session on this phone is dropped anyway.
    }
    await KnockWatch.stop(SupabaseDoorsBackend());
    // Last, so nothing still open writes the old data back.
    await wipePhoneData(user.id);
    await createVoiceFiles().wipe(user.id);
    await createPhotoStore().wipe(user.id);
    await FloatingCoach.clear();
  }
}
