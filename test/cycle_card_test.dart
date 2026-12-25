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
import 'package:muslim_leader/logic/cycle_care.dart';
import 'package:muslim_leader/logic/self_care.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/selfcare/cycle_card.dart';

import 'helpers/test_helper.dart';

/// Her days — the widget, in both languages.
///
/// The promises being checked: one big tap logs the day, the app's existing
/// rukhsah flag follows it, the assurances are actually on screen, and the
/// partner block appears for a married *and* an engaged woman.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });

  setUp(() async {
    await Hive.box('settings').clear();
    // Typed: the box was opened as Box<DailyEntry>, so an untyped lookup throws.
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Widget host({String lang = 'ar'}) => ProviderScope(
        overrides: [
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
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
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Directionality(
                textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
                child: const CycleCard(),
              ),
            ),
          ),
        ),
      );

  void bigScreen(WidgetTester tester, {double height = 5200}) {
    tester.view.physicalSize = Size(1600, height);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    // dailyEntryNotifier re-checks the previous day asynchronously on first
    // build, so give the frame a moment before tapping anything.
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));
  }

  final ar = AppLocalizations(const Locale('ar'));

  testWidgets('Arabic: the card shows the blocks and the three assurances', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await settle(tester);

    expect(find.text(ar.get('cycleTodayTitle')), findsOneWidget);
    expect(find.text(ar.get('cycleMarkOn')), findsOneWidget);
    expect(find.text(ar.get('cycleCareTitle')), findsOneWidget);
    expect(find.text(ar.get('cycleWorshipTitle')), findsOneWidget);
    expect(find.text(ar.get('cycleLoadTitle')), findsOneWidget);

    // The three things a woman is most likely to be carrying as fear.
    expect(find.text(ar.get('cycleNotNajis')), findsOneWidget);
    expect(find.text(ar.get('cycleNoQada')), findsOneWidget);
    expect(find.text(ar.get('cycleReward')), findsOneWidget);

    expect(find.text(ar.get('cycleNotMedical')), findsOneWidget);
    expect(find.text(ar.get('cyclePrivate')), findsOneWidget);
  });

  testWidgets('nothing logged yet: it says so kindly, with no number and no warning', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await settle(tester);

    expect(find.text(ar.get('cycleNeverLogged')), findsOneWidget);
    final line = ar.get(cycleLineKeyFor(CyclePhase.untracked, DateTime.now()));
    expect(find.text(line), findsOneWidget, reason: 'the kind line for today');

    // And it must not contain a percentage anywhere — this is not a score.
    expect(find.textContaining('%'), findsNothing);
    for (final bad in ['فاتك', 'فشل', 'متأخرة']) {
      expect(find.textContaining(bad), findsNothing);
    }
  });

  testWidgets('one big tap logs today, saves it locally, and turns rukhsah on', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await settle(tester);

    expect(Hive.box('settings').get('rukhsahActive'), isNot(true));

    await tester.tap(find.text(ar.get('cycleMarkOn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // It tells her warmly…
    expect(find.text(ar.get('cycleMarkedDone')), findsOneWidget);

    // …it is saved on the phone…
    final saved = Hive.box('settings').get('cycleLog');
    expect(saved, isA<Map>());
    final days = (saved as Map)['days'] as List;
    expect(days, contains(cycleDayKey(DateTime.now())));

    // …and the app's existing rukhsah flag follows, so the streak grace and
    // the reframed worship start working without a second switch.
    expect(Hive.box('settings').get('rukhsahActive'), isTrue);

    // And now it reads "day 1 of your days" instead of "nothing logged".
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(ar.get('cycleDayN').replaceAll('{n}', '1')), findsOneWidget);
  });

  testWidgets('tapping again takes it back off — nothing looks irreversible', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await settle(tester);

    await tester.tap(find.text(ar.get('cycleMarkOn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(Hive.box('settings').get('rukhsahActive'), isTrue);

    await tester.tap(find.text(ar.get('cycleMarkOn')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text(ar.get('cycleUnmarkedDone')), findsOneWidget);
    expect(Hive.box('settings').get('rukhsahActive'), isFalse);
    final saved = Hive.box('settings').get('cycleLog');
    expect((saved as Map)['days'], isEmpty);
  });

  testWidgets('no partner block when she has not said she is married or engaged', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await settle(tester);

    expect(find.text(ar.get('cyclePartnerTitle')), findsNothing);
    expect(find.text(ar.get('cycleSay1')), findsNothing);
  });

  testWidgets('married: she gets sentences she can say and small things he can do', (tester) async {
    bigScreen(tester);
    await Hive.box('settings').put('careContext', const CareContext(married: true).toJson());
    await tester.pumpWidget(host());
    await settle(tester);

    expect(find.text(ar.get('cyclePartnerTitle')), findsOneWidget);
    expect(find.text(ar.get('cycleSayTitle')), findsOneWidget);
    expect(find.text(ar.get('cycleHeTitle')), findsOneWidget);
    for (final k in cycleSayLines) {
      expect(find.text(ar.get(k)), findsOneWidget, reason: k);
    }
    for (final k in cycleHeLines) {
      expect(find.text(ar.get(k)), findsOneWidget, reason: k);
    }
  });

  testWidgets('engaged: she gets them too — this was asked for explicitly', (tester) async {
    bigScreen(tester);
    await Hive.box('settings').put('careContext', const CareContext(engaged: true).toJson());
    await tester.pumpWidget(host());
    await settle(tester);

    expect(find.text(ar.get('cyclePartnerTitle')), findsOneWidget);
    expect(find.text(ar.get('cycleSay1')), findsOneWidget);
  });

  testWidgets('the load line follows her actual day', (tester) async {
    bigScreen(tester);
    await Hive.box('settings').put('careContext', const CareContext(hasKids: true, hasWork: true).toJson());
    await tester.pumpWidget(host());
    await settle(tester);

    expect(find.text(ar.get('cycleLoadBoth')), findsOneWidget);
    expect(find.text(ar.get('cycleLoadPlain')), findsNothing);
  });

  testWidgets('English renders too, with no Arabic left behind in the assurances', (tester) async {
    bigScreen(tester);
    final en = AppLocalizations(const Locale('en'));
    await tester.pumpWidget(host(lang: 'en'));
    await settle(tester);

    expect(find.text(en.get('cycleMarkOn')), findsOneWidget);
    expect(find.text(en.get('cycleNotNajis')), findsOneWidget);
    expect(find.text(en.get('cycleNoQada')), findsOneWidget);
    expect(find.text(en.get('cycleReward')), findsOneWidget);
    // No word in the English copy should be a judgement.
    for (final bad in ['late', 'abnormal', 'hormonal']) {
      expect(find.textContaining(bad), findsNothing);
    }
  });

  testWidgets('the gentle note appears on the day page only when it is meant to', (tester) async {
    bigScreen(tester, height: 2400);
    // Nothing logged → the note stays silent.
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'ar'),
          locale: const Locale('ar'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: const Scaffold(body: CycleGentleNote()),
        ),
      ),
    );
    await settle(tester);
    expect(find.text(ar.get('cycleGentleNoteTitle')), findsNothing,
        reason: 'a card that appears every day stops being kind and starts being nagging');

    // Now log today, and it speaks up.
    await Hive.box('settings').put('cycleLog', CycleLog.empty.setDay(DateTime.now(), true).toJson());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'ar'),
          locale: const Locale('ar'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: const Scaffold(body: CycleGentleNote()),
        ),
      ),
    );
    await settle(tester);
    expect(find.text(ar.get('cycleGentleNoteTitle')), findsOneWidget);
    expect(find.text(ar.get('cycleOpen')), findsOneWidget);
  });

  testWidgets('the male profile never sees the gentle note', (tester) async {
    bigScreen(tester, height: 2400);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultMale)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
          locale: const Locale('ar'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: const Scaffold(body: CycleGentleNote()),
        ),
      ),
    );
    await settle(tester);
    expect(find.text(ar.get('cycleGentleNoteTitle')), findsNothing);
  });
}
