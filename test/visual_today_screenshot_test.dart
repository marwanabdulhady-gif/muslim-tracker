import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';

import 'device_harness_test.dart' show loadAppFonts;
import 'helpers/test_helper.dart';

/// Real rendering of today's screen for before/after visual review.
/// Run with: SHOT=before flutter test --update-goldens test/visual_today_screenshot_test.dart
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });

  testWidgets('today screen screenshot', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler('com.llfbandit.app_links/events',
            (message) async => const StandardMethodCodec().encodeSuccessEnvelope(null));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultMale)),
        localeProvider.overrideWith((ref) => LocaleNotifier()..setLocale('ar')),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: const Scaffold(body: DashboardScreen()),
      ),
    ));
    // Let entrance animations settle to their final frame.
    for (var i = 0; i < 25; i++) { await tester.pump(const Duration(milliseconds: 200)); }
    final shot = Platform.environment['SHOT'] ?? 'today';
    if (shot.contains('grid') || shot.contains('room')) {
      await tester.drag(find.byType(SingleChildScrollView),
          Offset(0, shot.contains('room') ? -1350 : -3400));
      for (var i = 0; i < 15; i++) { await tester.pump(const Duration(milliseconds: 200)); }
    }
    tester.takeException(); // app_links platform stream has no test implementation
    await expectLater(find.byType(DashboardScreen), matchesGoldenFile('../screenshots/today-$shot.png'));
  });
}
