import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/analytics_screen.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';

import 'device_harness_test.dart' show loadAppFonts;
import 'helpers/test_helper.dart';

/// Real rendering for UX round 2 before/after: a return after five quiet
/// days (Today) and a calm weekly-review prompt (Insights).
/// SHOT=ux2-before flutter test --update-goldens test/ux_round2_screenshot_test.dart
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(
        url: 'https://example.supabase.co',
        anonKey: 'fake-anon-key',
        debug: false);
    final today = DateUtils.dateOnly(DateTime.now());
    for (final back in [5, 6, 8]) {
      final day = today.subtract(Duration(days: back));
      final id = '${DateFormat('yyyy-MM-dd').format(day)}_adultMale';
      await Hive.box<DailyEntry>('daily_entries').put(
        id,
        DailyEntry(id: id, waterIntake: 4, quranPages: 2, quranRead: true),
      );
    }
    // The one-time saved-days note was already seen long ago.
    await Hive.box('settings').put('savedDaysNoteSeen', true);
  });

  Widget app(Widget home) => ProviderScope(
        overrides: [
          userRoleProvider.overrideWith(
              (ref) => UserRoleNotifier()..setRole(UserRole.adultMale)),
          localeProvider
              .overrideWith((ref) => LocaleNotifier()..setLocale('ar')),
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
          home: Scaffold(body: home),
        ),
      );

  testWidgets('today after a quiet gap', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMessageHandler(
            'com.llfbandit.app_links/events',
            (message) async =>
                const StandardMethodCodec().encodeSuccessEnvelope(null));
    await tester.pumpWidget(app(const DashboardScreen()));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    tester.takeException();
    final shot = Platform.environment['SHOT'] ?? 'ux2';
    await expectLater(find.byType(DashboardScreen),
        matchesGoldenFile('../screenshots/$shot-return.png'));
  });

  testWidgets('insights weekly prompt', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const AnalyticsScreen()));
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    tester.takeException();
    final shot = Platform.environment['SHOT'] ?? 'ux2';
    await expectLater(find.byType(AnalyticsScreen),
        matchesGoldenFile('../screenshots/$shot-insights.png'));
  });
}
