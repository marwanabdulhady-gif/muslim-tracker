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
import 'package:muslim_leader/logic/self_care.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/self_care_provider.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/selfcare/care_card.dart';
import 'helpers/test_helper.dart';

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
    // Must name the type: the box was opened as Box<DailyEntry>, so an
    // untyped Hive.box('daily_entries') throws "already open and of type …".
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Widget host({String lang = 'en'}) => ProviderScope(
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
                child: const CareCard(),
              ),
            ),
          ),
        ),
      );

  Future<void> settle(WidgetTester tester) async {
    // The tiles animate in a loop on purpose, so pumpAndSettle never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('care card shows the three blocks in English', (tester) async {
    tester.view.physicalSize = const Size(1600, 4400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host());
    await settle(tester);

    expect(find.text('Simple care today'), findsOneWidget);
    expect(find.text('Pamper dates (not daily)'), findsOneWidget);
    expect(find.text('Balance'), findsOneWidget);
    // daily tiles
    expect(find.text('Morning skin'), findsOneWidget);
    expect(find.text('I pampered myself'), findsOneWidget);
    // rhythm rows
    expect(find.text('Manicure (hands)'), findsOneWidget);
    expect(find.text('Pedicure (feet)'), findsOneWidget);
    expect(find.text('Not logged yet — tap when you do it'), findsNWidgets(4));
    // balance toggles are private and inside the card
    expect(find.text('Married'), findsOneWidget);
    expect(find.text('I have children'), findsOneWidget);
    expect(find.text('I work'), findsOneWidget);
    // she + her home by default, no husband/kids/work until she says so
    expect(find.text('Myself'), findsOneWidget);
    expect(find.text('My home'), findsOneWidget);
    expect(find.text('My husband'), findsNothing);
    expect(find.text('My children'), findsNothing);
    expect(find.text('My work'), findsNothing);
    // kind closing line, no score anywhere
    expect(find.textContaining('not perfection'), findsOneWidget);
    // never a streak, never a percentage
    expect(find.textContaining('%'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('tapping a care tile is stored on today and nothing is scored', (tester) async {
    tester.view.physicalSize = const Size(1600, 4400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host());
    await settle(tester);
    // let the notifier finish loading the (empty) day before touching it
    await tester.pump(const Duration(seconds: 1));

    final container = ProviderScope.containerOf(tester.element(find.byType(CareCard)));
    expect(container.read(dailyEntryProvider).roleSpecificTasks[CareDaily.pamper], isNot(true));

    await tester.tap(find.text('I pampered myself'));
    await settle(tester);
    expect(container.read(dailyEntryProvider).roleSpecificTasks[CareDaily.pamper], isTrue);

    // tapping again simply unticks it — fully reversible
    await tester.tap(find.text('I pampered myself'));
    await settle(tester);
    expect(container.read(dailyEntryProvider).roleSpecificTasks[CareDaily.pamper], isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"Did it" logs the treatment today and offers undo', (tester) async {
    tester.view.physicalSize = const Size(1600, 4400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host());
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));

    final container = ProviderScope.containerOf(tester.element(find.byType(CareCard)));
    expect(container.read(careRhythmProvider).last(TreatmentKind.manicure), isNull);

    await tester.tap(find.text('Did it').first);
    await settle(tester);
    expect(container.read(careRhythmProvider).last(TreatmentKind.manicure), isNotNull);
    expect(find.textContaining('logged for today'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(container.read(careRhythmProvider).last(TreatmentKind.manicure), isNull);
    // let the 6-second undo snackbar expire inside the test, not after it
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('turning on married/kids/work reveals those balance areas', (tester) async {
    tester.view.physicalSize = const Size(1600, 4400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host());
    await settle(tester);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('My husband'), findsNothing);

    await tester.tap(find.text('Married'));
    await settle(tester);
    await tester.tap(find.text('I have children'));
    await settle(tester);
    await tester.tap(find.text('I work'));
    await settle(tester);

    expect(find.text('My husband'), findsOneWidget);
    expect(find.text('My children'), findsOneWidget);
    expect(find.text('My work'), findsOneWidget);
    expect(find.text('Myself'), findsOneWidget);

    final container = ProviderScope.containerOf(tester.element(find.byType(CareCard)));
    final ctx = container.read(careContextProvider);
    expect(ctx.married, isTrue);
    expect(ctx.hasKids, isTrue);
    expect(ctx.hasWork, isTrue);

    // and it is remembered on the device (settings box), nowhere else
    final raw = Hive.box('settings').get('careContext');
    expect(raw, isA<Map>());
    expect((raw as Map)['married'], isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Arabic card renders with the hadith and the verse', (tester) async {
    tester.view.physicalSize = const Size(1600, 4800);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(lang: 'ar'));
    await settle(tester);

    // The three block titles as CareCard itself renders them (the section
    // title lives in CareSection — checked in its own test below).
    expect(find.text('عناية بسيطة النهارده'), findsOneWidget);
    expect(find.text('مواعيد الدلع (مش كل يوم)'), findsOneWidget);
    expect(find.text('التوازن'), findsOneWidget);
    expect(find.textContaining('وإن لجسدك عليك حقًا'), findsOneWidget);
    expect(find.textContaining('وَلَهُنَّ مِثْلُ الَّذِي عَلَيْهِنَّ بِالْمَعْرُوفِ'), findsOneWidget);
    expect(find.text('مانيكير (الأيد)'), findsOneWidget);
    expect(find.text('باديكير (الرجلين)'), findsOneWidget);
    expect(find.text('عملته'), findsNWidgets(4));
    expect(find.text('متجوزة'), findsOneWidget);
    expect(find.text('التوازن مش كمال. حتى دقايق لنفسك بتفرق.'), findsOneWidget);
    // Egyptian colloquial, no stiff MSA "يجب عليك"
    expect(find.textContaining('يجب'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the section itself carries the title and the gentle subtitle', (tester) async {
    tester.view.physicalSize = const Size(1600, 4400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
      ],
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'en'),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: const Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: CareSection(),
          ),
        ),
      ),
    ));
    await settle(tester);

    expect(find.text('Pamper & balance'), findsOneWidget);
    expect(find.text('Your right, not a luxury'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
