import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/logic/day_light.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/data/page_lines.dart';
import 'package:muslim_leader/logic/seasonal_resolver.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/flipbook.dart';
import 'package:muslim_leader/widgets/illustrations/figures.dart';
import 'package:muslim_leader/widgets/sky/coach_stage.dart';
import 'package:muslim_leader/widgets/sky/page_air.dart';
import 'package:muslim_leader/widgets/sky/page_scene.dart';
import 'package:muslim_leader/widgets/sky/sky_strip.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  final day = DateTime(2026, 6, 10);
  final s = PrayerSchedule.of(cities.first, day);
  final noon = DayLight.at(s, s.dhuhr), night = DayLight.at(s, s.isha.add(const Duration(hours: 1)));

  group('what the app goes by', () {
    test('the hour and the season choose what floats by', () {
      expect(Ambience(light: noon).drift, Drift.motes);
      expect(Ambience(light: night).drift, Drift.fireflies);
      expect(Ambience(light: noon, weather: Weather.autumn).drift, Drift.leaves);
      expect(Ambience(light: noon, season: SeasonalEvent.ramadan).drift, Drift.stars);
      expect(Ambience(light: noon, season: SeasonalEvent.eidFitr).drift, Drift.confetti);
      expect(Ambience(light: noon, season: SeasonalEvent.eidAdha).drift, isNot(Drift.confetti));
    });

    test('a day of rest is the calmest, in any season', () {
      for (final e in SeasonalEvent.values) {
        final a = Ambience(light: noon, season: e, resting: true);
        expect(a.drift, Drift.petals);
        expect(a.pace, lessThan(1));
      }
    });

    test('on a day of rest the coach is never praying', () {
      for (final id in pageLines.keys) {
        expect(moodForPage(id, resting: true), isNot(CoachMood.dua), reason: id);
      }
    });

    test('while fasting the coach never drinks', () {
      for (final id in pageLines.keys) {
        expect(moodForPage(id, fasting: true), isNot(anyOf(CoachMood.water, CoachMood.tea, CoachMood.dates)), reason: id);
      }
    });

    test('fasting is Fajr to Maghrib, in Ramadan only', () {
      // 1 Ramadan 1448 is about 8 February 2027
      final t = DateTime(2027, 2, 20), r = PrayerSchedule.of(cities.first, t);
      bool at(DateTime x) => SeasonalResolver.isFastingTime(x, fajr: r.fajr, maghrib: r.maghrib);
      expect(at(r.dhuhr), isTrue);
      expect(at(r.fajr.subtract(const Duration(minutes: 5))), isFalse);
      expect(at(r.maghrib), isFalse);
      expect(SeasonalResolver.isFastingTime(s.dhuhr, fajr: s.fajr, maghrib: s.maghrib), isFalse);
    });
  });

  group('the top of a page', () {
    setUpAll(() async {
      SharedPreferences.setMockInitialValues({});
      await initializeDateFormatting();
      await openTestBoxes();
      Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
    });
    tearDownAll(Hive.close);

    Widget app(Widget child, {String lang = 'ar', double keyboard = 0, double text = 1, bool still = true}) => ProviderScope(
          child: MaterialApp(
            theme: AppThemes.getTheme(UserRole.adultMale, lang: lang),
            locale: Locale(lang),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  disableAnimations: still,
                  textScaler: TextScaler.linear(text),
                  viewInsets: EdgeInsets.only(bottom: keyboard),
                ),
                child: Scaffold(resizeToAvoidBottomInset: false, body: child),
              ),
            ),
          ),
        );

    testWidgets('the coach says a line when tapped, on a small phone with large text', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      for (final lang in ['ar', 'en']) {
        await tester.pumpWidget(app(Column(children: [PageScene(key: ValueKey(lang), page: 'tasks')]), lang: lang, text: 1.5));
        await tester.pump();
        expect(find.byType(SkySpeech), findsNothing);
        await tester.tapAt(tester.state<PageSceneState>(find.byType(PageScene)).coachRect!.center);
        await tester.pump(const Duration(milliseconds: 600));
        expect(find.byType(SkySpeech), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 8));
        await tester.pump(const Duration(seconds: 1));
        expect(find.byType(SkySpeech), findsNothing);
      }
    });

    testWidgets('it comes down beside what is recorded, and goes back to its room', (tester) async {
      await tester.pumpWidget(app(
        CoachStage(
          page: 'water',
          child: Column(children: [
            const PageScene(page: 'water'),
            Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => ref.read(dailyEntryProvider.notifier).updateWaterIntake(ref.read(dailyEntryProvider).waterIntake + 1),
                child: const Text('cup'),
              ),
            ),
          ]),
        ),
        still: false,
      ));
      await tester.pump(const Duration(milliseconds: 100));
      final stage = tester.state<CoachStageState>(find.byType(CoachStage));
      expect(find.byType(CoachWhole), findsOneWidget);
      await tester.tap(find.text('cup'));
      await tester.pump();
      expect(stage.out.value, isTrue);
      expect(find.byType(CoachWhole), findsOneWidget); // never two of them
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(SkySpeech), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 50));
      expect(stage.out.value, isFalse);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('praying together is recorded once it is over, and not when put off', (tester) async {
      final noonToday = PrayerSchedule.of(cities.first, DateTime.now()).dhuhr.add(const Duration(minutes: 5));
      Hive.box('settings').put('rukhsahActive', false);
      Hive.box('settings').put('locale', 'ar');
      Hive.box('settings').put('userRole', UserRole.adultMale.index);
      final scope = ProviderContainer(overrides: [nowProvider.overrideWith((ref) => Stream.value(noonToday))]);
      addTearDown(scope.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: scope,
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
          home: const Scaffold(body: CoachStage(page: 'prayer', child: Column(children: [PageScene(page: 'prayer')]))),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      bool fard() => scope.read(dailyEntryProvider).prayerStatus['dhuhr']?.fard == true;
      Future<void> settle() async {
        for (var i = 0; i < 8; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      expect(fard(), isFalse);
      await tester.tap(find.text('نصلّي سوا'));
      await settle();
      await tester.tap(find.text('مش دلوقتي'));
      await settle();
      expect(fard(), isFalse);
      await tester.tap(find.text('نصلّي سوا'));
      await settle();
      await tester.tap(find.text('صلّيت الحمد لله'));
      await settle();
      expect(fard(), isTrue);
      expect(find.text('نصلّي سوا'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 6));
    });

    testWidgets('it comes once to invite, and not for prayer on a day of rest', (tester) async {
      Future<bool> comes(String page, {bool resting = false}) async {
        Hive.box('settings').put('rukhsahActive', resting);
        Hive.box('settings').put('userRole', resting ? UserRole.adultFemale.index : UserRole.adultMale.index);
        await tester.pumpWidget(app(CoachStage(key: ValueKey((page, resting)), page: page, unfinished: true, child: Column(children: [PageScene(page: page)])), still: false));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pump(const Duration(seconds: 10));
        final out = tester.state<CoachStageState>(find.byType(CoachStage)).out.value;
        await tester.pumpWidget(const SizedBox());
        return out;
      }

      expect(await comes('tasks'), isTrue);
      expect(await comes('prayer', resting: true), isFalse);
      Hive.box('settings').delete('rukhsahActive');
      Hive.box('settings').delete('userRole');
    });

    testWidgets('it stays in its room when animations are off, but is still glad', (tester) async {
      await tester.pumpWidget(app(const CoachStage(page: 'water', child: Column(children: [PageScene(page: 'water')]))));
      await tester.pump();
      ProviderScope.containerOf(tester.element(find.byType(PageScene))).read(dailyEntryProvider.notifier).updateWaterIntake(3);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.state<CoachStageState>(find.byType(CoachStage)).out.value, isFalse);
      expect(find.byType(SkySpeech), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
    });

    testWidgets('it makes room for the keyboard', (tester) async {
      await tester.pumpWidget(app(const Column(children: [PageScene(page: 'tasks')]), keyboard: 300));
      await tester.pump();
      expect(tester.getSize(find.byType(PageScene)).height, 0);
    });

    testWidgets('nothing drifts when the phone has animations off', (tester) async {
      Finder drift() => find.byWidgetPredicate((w) => w is FlipPaint && w.painter() is DriftPainter);
      await tester.pumpWidget(app(const PageAir()));
      expect(drift(), findsNothing);
      await tester.pumpWidget(app(const PageAir(), still: false));
      await tester.pump();
      expect(drift(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
