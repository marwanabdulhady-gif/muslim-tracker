import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/screens/auth_wrapper.dart';
import 'package:muslim_leader/screens/forgot_password_screen.dart';
import 'package:muslim_leader/screens/login_screen.dart';
import 'package:muslim_leader/screens/new_password_screen.dart';
import 'package:muslim_leader/services/auth_service.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

class _MemoryStorage extends GotrueAsyncStorage {
  final _items = <String, String>{};
  @override
  Future<String?> getItem({required String key}) async => _items[key];
  @override
  Future<void> removeItem({required String key}) async => _items.remove(key);
  @override
  Future<void> setItem({required String key, required String value}) async => _items[key] = value;
}

const _user = {
  'id': 'me',
  'aud': 'authenticated',
  'email': 'a@b.co',
  'app_metadata': <String, dynamic>{},
  'user_metadata': <String, dynamic>{},
  'created_at': '2026-11-28T00:00:00Z',
};

final _session = Session.fromJson({
  'access_token': 'x.${base64Url.encode(utf8.encode('{"exp":4102444800}'))}.x',
  'refresh_token': 'r',
  'token_type': 'bearer',
  'expires_in': 3600,
  'user': _user,
})!;

/// Stands in for the server: records what the screens ask for.
class _FakeAuth extends Fake implements AuthService {
  final events = StreamController<AuthState>();
  final sentTo = <String>[];
  final saved = <String>[];
  Object? error;
  bool signedOut = false;

  @override
  Stream<AuthState> get authStateChanges => events.stream;

  @override
  Session? currentSession;

  @override
  Future<void> sendPasswordReset(String email) async {
    if (error != null) throw error!;
    sentTo.add(email);
  }

  @override
  Future<void> setNewPassword(String next) async {
    if (error != null) throw error!;
    saved.add(next);
  }

  @override
  Future<void> signOut() async => signedOut = true;
}

Future<void> _pump(WidgetTester tester, _FakeAuth auth, Widget home) async {
  await tester.binding.setSurfaceSize(const Size(400, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    overrides: [authServiceProvider.overrideWithValue(auth)],
    child: MaterialApp(
      theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    ),
  ));
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUpAll(() async {
    HttpOverrides.global = TestHttpOverrides();
    // The coach shown while the session loads is dressed from the settings.
    await openTestBoxes();
  });

  test('asks the server for a reset link that opens the app, then changes the password', () async {
    final requests = <http.Request>[];
    final client = SupabaseClient(
      'https://example.supabase.co',
      'anon',
      authOptions: AuthClientOptions(autoRefreshToken: false, pkceAsyncStorage: _MemoryStorage()),
      httpClient: MockClient((r) async {
        requests.add(r);
        final body = switch (r.url.path) {
          '/auth/v1/recover' => <String, dynamic>{},
          '/auth/v1/token' => _session.toJson(),
          _ => _user,
        };
        return http.Response(jsonEncode(body), 200, headers: {'content-type': 'application/json'}, request: r);
      }),
    );
    final auth = AuthService(client: client);

    await auth.sendPasswordReset('a@b.co');
    expect(requests.last.url.path, '/auth/v1/recover');
    expect(requests.last.url.queryParameters['redirect_to'], 'com.marwanabdulhady.korrasti://reset-password');
    expect(jsonDecode(requests.last.body)['email'], 'a@b.co');

    // What the app does when the link in the email opens it.
    await client.auth.getSessionFromUrl(Uri.parse('com.marwanabdulhady.korrasti://reset-password?code=abc'));
    await expectLater(
      auth.authStateChanges.map((s) => s.event),
      emitsThrough(AuthChangeEvent.passwordRecovery),
    );

    await auth.setNewPassword('new-password');
    expect(requests.last.method, 'PUT');
    expect(requests.last.url.path, '/auth/v1/user');
    expect(jsonDecode(requests.last.body)['password'], 'new-password');
    await client.dispose();
  });

  test('the Android app opens the reset link', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final link = Uri.parse(passwordResetLink);
    expect(manifest, contains('android:scheme="${link.scheme}" android:host="${link.host}"'));
    // Otherwise Flutter also tries to open the link as a page of its own.
    expect(manifest, matches(RegExp(r'flutter_deeplinking_enabled"\s+android:value="false"')));
  });

  testWidgets('sign-in offers the reset and carries the typed email over', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth, const LoginScreen());
    await tester.enterText(find.byType(TextFormField).first, ' a@b.co ');
    await tester.ensureVisible(find.text('نسيت الباسورد؟'));
    await tester.tap(find.text('نسيت الباسورد؟'));
    await _settle(tester);
    expect(find.byType(ForgotPasswordScreen), findsOneWidget);

    await tester.ensureVisible(find.text('ابعتلي اللينك'));
    await tester.tap(find.text('ابعتلي اللينك'));
    await _settle(tester);
    expect(auth.sentTo, ['a@b.co']);
    expect(find.textContaining('افتح إيميلك'), findsOneWidget);
  });

  testWidgets('says when too many emails were asked for', (tester) async {
    final auth = _FakeAuth()..error = const AuthException('email rate limit exceeded', statusCode: '429', code: 'over_email_send_rate_limit');
    await _pump(tester, auth, const ForgotPasswordScreen(email: 'a@b.co'));
    await tester.ensureVisible(find.text('ابعتلي اللينك'));
    await tester.tap(find.text('ابعتلي اللينك'));
    await _settle(tester);
    expect(find.textContaining('استنى ساعة'), findsOneWidget);
    expect(find.textContaining('افتح إيميلك'), findsNothing);
  });

  testWidgets('opening the link shows the new password page, over any open page', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth, const AuthWrapper());
    auth.events.add(const AuthState(AuthChangeEvent.initialSession, null));
    await _settle(tester);
    await tester.ensureVisible(find.text('نسيت الباسورد؟'));
    await tester.tap(find.text('نسيت الباسورد؟'));
    await _settle(tester);

    auth.events.add(AuthState(AuthChangeEvent.passwordRecovery, _session));
    auth.events.add(AuthState(AuthChangeEvent.tokenRefreshed, _session));
    await _settle(tester);
    expect(find.byType(NewPasswordScreen), findsOneWidget);
    expect(find.byType(ForgotPasswordScreen), findsNothing);

    auth.events.add(const AuthState(AuthChangeEvent.signedOut, null));
    await _settle(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('an expired link says so and stays on sign-in', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth, const AuthWrapper());
    auth.events.add(const AuthState(AuthChangeEvent.initialSession, null));
    auth.events.addError(const AuthException('Email link is invalid or has expired', statusCode: 'otp_expired', code: 'access_denied'));
    await _settle(tester);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.textContaining('اللينك ده قديم'), findsOneWidget);
  });

  test('only link problems count as a bad reset link', () {
    expect(isBadResetLink(const AuthException('expired', statusCode: 'otp_expired', code: 'access_denied')), isTrue);
    expect(isBadResetLink(const AuthException('Code verifier could not be found in local storage.')), isTrue);
    expect(isBadResetLink(const AuthException('x', statusCode: '400', code: 'bad_code_verifier')), isTrue);
    expect(isBadResetLink(const AuthException('x', statusCode: '400', code: 'refresh_token_not_found')), isFalse);
    expect(isBadResetLink(Exception('offline')), isFalse);
  });

  testWidgets('checks the new password before saving it', (tester) async {
    final auth = _FakeAuth();
    await _pump(tester, auth, const NewPasswordScreen());
    Future<void> save(String next, String confirm) async {
      await tester.enterText(find.byType(TextFormField).at(0), next);
      await tester.enterText(find.byType(TextFormField).at(1), confirm);
      await tester.ensureVisible(find.text('احفظ الباسورد الجديد'));
      await tester.tap(find.text('احفظ الباسورد الجديد'));
      await _settle(tester);
    }

    await save('short', 'short');
    await save('long-enough', 'different');
    expect(find.text('الباسوردين مش زي بعض'), findsOneWidget);
    expect(auth.saved, isEmpty);
    await save('long-enough', 'long-enough');
    expect(auth.saved, ['long-enough']);
  });

  test('the new password page closes only once the password is saved or the user signs out', () {
    expect(recoveringAfter(false, AuthChangeEvent.passwordRecovery), isTrue);
    expect(recoveringAfter(true, AuthChangeEvent.tokenRefreshed), isTrue);
    expect(recoveringAfter(true, AuthChangeEvent.userUpdated), isFalse);
    expect(recoveringAfter(true, AuthChangeEvent.signedOut), isFalse);
    expect(recoveringAfter(false, AuthChangeEvent.signedIn), isFalse);
  });
}
