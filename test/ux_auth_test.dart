import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/auth_validation.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/login_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';

import 'helpers/test_helper.dart';

/// UX hill-climb round: auth friction — forgot password exists, email shape
/// is checked locally, and server errors become calm translated text.
void main() {
  group('email validation', () {
    test('accepts ordinary addresses', () {
      expect(isValidEmail('marwan@example.com'), isTrue);
      expect(isValidEmail(' a.b+tag@sub.domain.co '), isTrue);
      expect(emailErrorKey('marwan@example.com'), isNull);
    });

    test('catches the common typos before a server round trip', () {
      for (final bad in [
        'marwan',
        'marwan@',
        '@example.com',
        'marwan@example',
        'marwan@@example.com',
        'mar wan@example.com',
        'marwan@example.',
      ]) {
        expect(isValidEmail(bad), isFalse, reason: bad);
        expect(emailErrorKey(bad), 'invalidEmail', reason: bad);
      }
      expect(emailErrorKey(''), 'enterEmail');
      expect(emailErrorKey(null), 'enterEmail');
    });
  });

  group('new password validation', () {
    test('empty and short map to their keys', () {
      expect(newPasswordErrorKey(''), 'enterPassword');
      expect(newPasswordErrorKey('12345'), 'passwordShort');
      expect(newPasswordErrorKey('123456'), isNull);
    });
  });

  group('server error mapping', () {
    test('known Supabase messages become translated keys', () {
      expect(
          authErrorKey('Invalid login credentials'), 'authInvalidCredentials');
      expect(authErrorKey('User already registered'), 'authAlreadyRegistered');
      expect(authErrorKey('Email not confirmed'), 'authEmailNotConfirmed');
      expect(authErrorKey('Password should be at least 6 characters'),
          'authWeakPassword');
      expect(
          authErrorKey(
              'For security purposes, you can only request this after 60 seconds'),
          'authRateLimited');
      expect(
          authErrorKey('SocketException: Failed host lookup'), 'authNetwork');
      expect(authErrorKey('Unable to validate email address: invalid format'),
          'invalidEmail');
    });

    test('unknown errors never leak raw server text', () {
      expect(authErrorKey('some brand new server wording'), 'unexpectedError');
    });
  });

  group('login screen', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      HttpOverrides.global = TestHttpOverrides();
      SharedPreferences.setMockInitialValues({});
      await initializeDateFormatting();
      await openTestBoxes();
      await Supabase.initialize(
          url: 'https://example.supabase.co',
          anonKey: 'fake-anon-key',
          debug: false);
    });

    setUp(() async {
      await Hive.box('settings').clear();
      await Hive.box<DailyEntry>('daily_entries').clear();
    });

    tearDownAll(() async => Hive.close());

    Widget host(Widget child, {String lang = 'ar'}) => ProviderScope(
          overrides: [
            localeProvider
                .overrideWith((ref) => LocaleNotifier()..setLocale(lang)),
          ],
          child: MaterialApp(
            theme: AppThemes.getTheme(UserRole.adultFemale, lang: lang),
            locale: Locale(lang),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('ar')],
            home: child,
          ),
        );

    testWidgets('forgot password is reachable and opens the reset dialog',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(const LoginScreen()));
      await tester.pump(const Duration(milliseconds: 600));

      final forgot = find.text('نسيت كلمة السر؟');
      expect(forgot, findsOneWidget);
      await tester.ensureVisible(forgot);
      await tester.tap(forgot);
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('ابعت رابط الاستعادة'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('a typo email is flagged locally, in Arabic', (tester) async {
      tester.view.physicalSize = const Size(1200, 2600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(const LoginScreen()));
      await tester.pump(const Duration(milliseconds: 600));

      final emailField = find.byType(TextFormField).first;
      await tester.ensureVisible(emailField);
      await tester.enterText(emailField, 'marwan@');
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('البريد شكله ناقص — راجعه وحاول تاني'), findsOneWidget);
    });
  });
}
