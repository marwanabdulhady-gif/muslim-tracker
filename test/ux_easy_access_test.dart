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
import 'package:muslim_leader/logic/health_source.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/onboarding_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/settings/connected_card.dart';

import 'helpers/test_helper.dart';

/// Easy-access round: permission priming before the OS prompt, and an
/// honest "What's connected" state card. Granting access should be as
/// easy — and as reversible — as it feels in trusted tools.
void main() {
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

  Widget host(Widget child, {String lang = 'en'}) => ProviderScope(
        overrides: [
          userRoleProvider.overrideWith(
              (ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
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
          home: Scaffold(body: SingleChildScrollView(child: child)),
        ),
      );

  testWidgets('connected card says guest, notifications off, manual city',
      (tester) async {
    await tester.pumpWidget(host(ConnectedCard(
      notificationsAllowed: () async => false,
      smsAllowed: () async => false,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Account'), findsOneWidget);
    expect(find.textContaining('No account'), findsOneWidget);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('Off'), findsWidgets);
    expect(find.text('Turn on'), findsWidgets); // notifications + bank messages
    expect(find.textContaining('picked by hand'), findsOneWidget);
    expect(find.textContaining('To undo'), findsOneWidget);
    expect(find.text('AI assistants'), findsOneWidget);
    expect(find.textContaining('nothing is saved until you tap confirm'),
        findsOneWidget);
  });

  testWidgets('connected card says notifications on when allowed',
      (tester) async {
    await tester.pumpWidget(host(ConnectedCard(
      notificationsAllowed: () async => true,
      smsAllowed: () async => false,
    )));
    await tester.pumpAndSettle();
    expect(find.text('On'), findsWidgets);
    expect(find.text('Turn on'), findsOneWidget); // bank messages still off
  });

  testWidgets('health row: not wired yet says so, no dead Turn on',
      (tester) async {
    await tester.pumpWidget(host(ConnectedCard(
      notificationsAllowed: () async => true,
      smsAllowed: () async => false,
      healthAvailability: () async => HealthAvailability.notWired,
      healthRequestPermission: () async => true,
    )));
    await tester.pumpAndSettle();
    expect(find.text('Health numbers'), findsOneWidget);
    expect(find.textContaining('Not reading HealthKit/Health Connect yet'),
        findsOneWidget);
    // Only bank messages offers Turn on; health has no reader to turn on.
    expect(find.text('Turn on'), findsOneWidget);
    expect(find.byKey(const ValueKey('conn-dot-Health numbers-off')),
        findsOneWidget);
  });

  testWidgets('health row: available explains first, one tap grants',
      (tester) async {
    var asks = 0;
    await tester.pumpWidget(host(ConnectedCard(
      notificationsAllowed: () async => true,
      smsAllowed: () async => false,
      healthAvailability: () async => HealthAvailability.available,
      healthRequestPermission: () async {
        asks++;
        return true;
      },
    )));
    await tester.pumpAndSettle();
    // Priming before the OS prompt, and no "On" claim before a grant.
    expect(find.textContaining('Nothing is read from HealthKit'),
        findsOneWidget);
    expect(find.textContaining('On —'), findsNothing);
    expect(find.text('Turn on'), findsNWidgets(2)); // bank + health

    await tester.tap(find.text('Turn on').last);
    await tester.pumpAndSettle();
    expect(asks, 1);
    expect(find.textContaining('On —'), findsOneWidget);
    expect(find.byKey(const ValueKey('conn-dot-Health numbers-on')),
        findsOneWidget);
    // Granted: the health button is gone, one next step was enough.
    expect(find.text('Turn on'), findsOneWidget);
  });

  testWidgets('health row: denied says nothing was read, way back stays',
      (tester) async {
    await tester.pumpWidget(host(ConnectedCard(
      notificationsAllowed: () async => true,
      smsAllowed: () async => false,
      healthAvailability: () async => HealthAvailability.available,
      healthRequestPermission: () async => false,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn on').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('permission was not granted'), findsOneWidget);
    expect(find.text('Turn on'), findsNWidgets(2),
        reason: 'the same one button remains as the way back');
    expect(find.byKey(const ValueKey('conn-dot-Health numbers-off')),
        findsOneWidget);
  });

  testWidgets('health row in Arabic RTL: state and one next step',
      (tester) async {
    await tester.pumpWidget(host(
      ConnectedCard(
        notificationsAllowed: () async => true,
        smsAllowed: () async => false,
        healthAvailability: () async => HealthAvailability.available,
        healthRequestPermission: () async => true,
      ),
      lang: 'ar',
    ));
    await tester.pumpAndSettle();
    expect(find.text('أرقام الصحة'), findsOneWidget);
    expect(find.textContaining('مفيش قراءة من HealthKit'), findsOneWidget);
    expect(find.text('شغّلها'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('location chip explains value before any OS prompt',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(const CityPicker()));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Use my location'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    // Priming dialog, not a bare OS prompt: value, privacy, manual way out.
    expect(find.textContaining('Use your location once?'), findsOneWidget);
    expect(find.textContaining('does not follow you'), findsOneWidget);
    expect(find.text('Pick my city myself'), findsOneWidget);
    await tester.tap(find.text('Pick my city myself'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Use your location once?'), findsNothing);
  });
}
