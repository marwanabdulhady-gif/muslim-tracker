import 'dart:io';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/wellbeing.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/wellbeing_provider.dart';
import 'package:muslim_leader/screens/wellbeing_screen.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/wellbeing/wellbeing_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  const channel = MethodChannel('muslim_leader/wellbeing');
  final messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late List<String> calls;
  var guide = false;

  setUpAll(() async {
    HttpOverrides.global = TestHttpOverrides();
    await initializeDateFormatting();
    messenger.setMockMethodCallHandler(const MethodChannel('com.llfbandit.app_links/events'), (_) async => null);
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
    await openTestBoxes();
  });
  tearDownAll(Hive.close);
  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('settings').putAll({'locale': 'en', 'userRole': UserRole.adultMale.index});
    calls = [];
    guide = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) { 'supported' => true, 'allowed' => false, 'guideSpeaks' => guide, _ => null };
    });
  });

  late WidgetRef ref;
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
        localizationsDelegates: const [AppLocalizations.delegate, DefaultMaterialLocalizations.delegate, DefaultWidgetsLocalizations.delegate],
        home: Scaffold(body: Consumer(builder: (_, r, __) {
          ref = r;
          return const SingleChildScrollView(child: WellbeingCard());
        })),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  }

  testWidgets('invites, explains the permission, and opens the phone’s page only after a yes', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await open(tester);
    expect(calls, isNot(contains('askAccess')));
    await tester.tap(find.text("Let's start"));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('not what you opened'), findsOneWidget);
    expect(calls, isNot(contains('askAccess')));
    await tester.tap(find.text('Open the page'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(calls, contains('askAccess'));
    // Refused: the app's page is waiting with the steps that unlock it.
    expect(find.textContaining('Allow restricted settings'), findsOneWidget);
    expect(find.text('App info'), findsOneWidget);
    await tester.pageBack();
    await tester.pump(const Duration(seconds: 1));
    expect(ref.read(wellbeingProvider).on, isTrue);
    await close(tester);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('"not now" takes the invitation away for good', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await open(tester);
    await tester.tap(find.text('Not now'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text("Let's start"), findsNothing);
    await close(tester);
    await open(tester);
    expect(find.text("Let's start"), findsNothing);
    await close(tester);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a guessed night is asked about once, and a yes keeps it', (tester) async {
    await open(tester);
    final now = DateTime.now(), today = DateTime(now.year, now.month, now.day);
    final night = Night(from: today.subtract(const Duration(hours: 1)), to: today, asleep: const Duration(hours: 1));
    ref.read(wellbeingProvider.notifier).set(WellbeingState(on: true, access: true, nights: {dayKey(now): night}));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text("That's right"));
    await tester.pump(const Duration(seconds: 1));
    expect(ref.read(wellbeingProvider).nightOf(now)!.sure, isTrue);
    expect(find.text("That's right"), findsNothing);
    await close(tester);
  });

  testWidgets('leaves long phone use to the coach over other apps, when that one speaks of it', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    for (guide in [false, true]) {
      await open(tester);
      ref.read(wellbeingProvider.notifier).set(const WellbeingState(on: true, access: true));
      await tester.pump(const Duration(seconds: 1));
      WellbeingScreen.open(tester.element(find.byType(WellbeingCard)));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.scrollUntilVisible(find.text('Sleeping on time'), 200, scrollable: find.byType(Scrollable).last);
      await tester.drag(find.byType(Scrollable).last, const Offset(0, -250));
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Breaks from the phone'), guide ? findsNothing : findsOneWidget);
      expect(find.textContaining('The coach over other apps'), guide ? findsOneWidget : findsNothing);
      await close(tester);
    }
    debugDefaultTargetPlatformOverride = null;
  });

  test('none of it goes into the cloud backup', () {
    expect(CloudBackup.isBackedUp(WellbeingNotifier.storeKey), isFalse);
  });
}
