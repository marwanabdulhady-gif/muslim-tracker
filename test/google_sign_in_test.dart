import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/config/supabase_config.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/login_screen.dart';
import 'package:muslim_leader/services/auth_service.dart';
import 'package:muslim_leader/theme/app_themes.dart';

import 'helpers/test_helper.dart';

class _FakeAuthService extends AuthService {
  int googleCalls = 0;

  @override
  Future<bool> signInWithGoogle() async {
    googleCalls++;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://example.supabase.co',
      anonKey: 'fake-anon-key',
      debug: false,
    );
  });

  testWidgets('login page shows the Google button and uses it on tap', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final fake = _FakeAuthService();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [authServiceProvider.overrideWithValue(fake)],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const LoginScreen(),
        ),
      ),
    );
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(find.text('ادخل بجوجل'), findsOneWidget);
    expect(find.text('أو'), findsOneWidget);

    await tester.ensureVisible(find.text('ادخل بجوجل'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('ادخل بجوجل'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(fake.googleCalls, 1);
  });

  test('the redirect the code asks for is the one Android listens for', () {
    final parsed = Uri.parse(SupabaseConfig.authRedirectUrl);
    expect(parsed.scheme, 'com.marwanabdulhady.korrasti');
    expect(parsed.host, 'login-callback');

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:scheme="${parsed.scheme}"'));
    expect(manifest, contains('android:host="${parsed.host}"'));
  });
}
