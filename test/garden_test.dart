import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_score.dart';
import 'package:muslim_leader/logic/garden.dart';
import 'package:muslim_leader/logic/rest_days.dart';
import 'package:muslim_leader/logic/small_step.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/gamification_stats.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/garden_provider.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/screens/garden_screen.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/garden/garden_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  final real = DateTime.now(), noon = DateTime(real.year, real.month, real.day, 12, 30);
  DateTime ago(int n) => DateTime(noon.year, noon.month, noon.day - n);
  DailyEntry page(int daysAgo, {bool fajr = true, UserRole role = UserRole.adultMale}) {
    final e = DailyEntry.createDefault('${dayKey(ago(daysAgo))}_${role.name}_guest');
    e.prayerStatus['fajr'] = PrayerDetails(fard: fajr);
    return e;
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x', debug: false);
    PaperSounds.muted = true;
  });
  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  Future<ProviderContainer> open(WidgetTester t, Widget home, {UserRole role = UserRole.adultMale, String lang = 'ar'}) async {
    Hive.box('settings').putAll({'userRole': role.index, 'locale': lang});
    t.view
      ..physicalSize = const Size(390, 3200)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: clockAt(noon),
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: lang),
        locale: Locale(lang),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('ar'), Locale('en')],
        home: Scaffold(body: home),
      ),
    ));
    await t.pump(const Duration(seconds: 1));
    return ProviderScope.containerOf(t.element(find.byWidget(home)));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  }

  test('a step counts its days in any order, from the day it began, and loses none to a gap', () {
    final step = SmallStep(StepKind.fajr, 3, dayKey(ago(9)));
    expect(step.doneIn([page(12), page(9), page(8, fajr: false)]), 1);
    expect(step.doneIn([page(9), page(4), page(0)]), 3);
    expect(step.doneIn([page(9), page(9)]), 1, reason: 'one day, saved twice');
    expect(step.doneIn([for (var i = 0; i < 9; i++) page(i)]), 3, reason: 'never past its goal');
  });

  test('steps grow slowly, each kind on its own, and trees stay', () {
    var s = const SmallSteps().begin(StepKind.fajr, noon);
    expect(s.now!.goal, 3);
    s = s.plant();
    expect([s.now, s.sizeFor(StepKind.fajr), s.sizeFor(StepKind.quran)], [null, 5, 3]);
    for (var i = 0; i < 6; i++) {
      s = s.begin(StepKind.fajr, noon).plant();
    }
    expect(s.planted.last.$2, 21);
    expect(s.sizeFor(StepKind.fajr), 21, reason: 'the biggest stays');
    s = s.begin(StepKind.azkar, noon);
    final back = SmallSteps.decode(s.encode());
    expect([back.now!.kind, back.now!.from, back.planted], [StepKind.azkar, dayKey(noon), s.planted]);
    expect(back.leave().planted.length, 7);
    expect(SmallSteps.decode('broken').planted, isEmpty);
    expect(CloudBackup.isBackedUp(SmallSteps.key), isTrue);
  });

  test('the window shows the last week and the newest trees', () {
    final plots = buildGarden(today: noon, progressByDay: {ago(0): 0.4, ago(1): 1, ago(20): 1});
    final seen = GardenGlimpse.of(plots, GardenTree.values);
    expect(seen.week, [null, null, null, null, null, 1, 0.4]);
    expect(seen.trees, GardenTree.values.sublist(GardenTree.values.length - 3));
    expect(seen, GardenGlimpse.of(plots, GardenTree.values), reason: 'so the room is not drawn again for nothing');
  });

  testWidgets('children have no garden at the window', (t) async {
    final c = await open(t, const SizedBox(), role: UserRole.child);
    expect(c.read(gardenGlimpseProvider), isNull);
    await close(t);
  });

  test('a day of rest looks like any light day', () {
    final rest = RestDays(spans: [RestSpan(ago(5), to: ago(2))]);
    final plots = buildGarden(today: noon, progressByDay: {ago(4): 0.6}, days: 7, rested: rest.touches);
    expect([for (final p in plots) p.grown], [false, true, true, true, false, false, false]);
    expect(plots[2].state, GardenPlotState.full, reason: 'what was done still counts');
  });

  testWidgets('no points, levels or streaks on the page; the plant grows as the day is written', (t) async {
    await Hive.box<GamificationStats>('gamification_stats').put('user_stats', GamificationStats(totalXP: 900, currentStreak: 6));
    final c = await open(t, const DashboardScreen());
    expect(t.widget<DayPlant>(find.byType(DayPlant)).growth, 0);
    for (final gone in ['حسنات', 'المستوى', 'متتالي', '🔥']) {
      expect(find.textContaining(gone), findsNothing, reason: gone);
    }
    for (final k in fardPrayers) {
      c.read(dailyEntryProvider.notifier).updatePrayer(k, PrayerDetails(fard: true));
    }
    await t.pump(const Duration(seconds: 2));
    expect(t.widget<DayPlant>(find.byType(DayPlant)).growth, greaterThan(0));
    expect(c.read(gardenProvider).last.grown, isTrue);
    expect(Hive.box<GamificationStats>('gamification_stats').get('user_stats')!.totalXP, 900, reason: 'the old history is kept as it was');
    await close(t);
  });

  testWidgets('pick a step, finish it, plant its tree, and go on a little bigger', (t) async {
    final c = await open(t, const GardenScreen());
    await t.tap(find.text('صلاة الفجر'));
    await t.pump(const Duration(seconds: 1));
    expect(c.read(smallStepsProvider).now!.goal, 3);
    expect(find.byType(StepDots), findsOneWidget);

    for (final n in [1, 2]) {
      final e = page(n);
      await t.runAsync(() => Hive.box<DailyEntry>('daily_entries').put(e.id, e));
    }
    c.read(smallStepsProvider.notifier).put(SmallSteps(now: SmallStep(StepKind.fajr, 3, dayKey(ago(4)))));
    c.read(dailyEntryProvider.notifier).updatePrayer('fajr', PrayerDetails(fard: true));
    await t.pump(const Duration(seconds: 1));
    expect(c.read(stepDoneProvider), 3);
    await t.tap(find.text('ازرعها'));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('اتزرعت زيتونة'), findsOneWidget);
    expect(c.read(smallStepsProvider).planted, [(StepKind.fajr, 3)]);

    await t.tap(find.textContaining('كبّرها شوية'));
    await t.pump(const Duration(seconds: 1));
    expect(c.read(smallStepsProvider).now!.goal, 5);
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('on days of rest the prayer steps wait and are not offered', (t) async {
    Hive.box('settings').put('rukhsahActive', true);
    final c = await open(t, const GardenScreen(), role: UserRole.adultFemale);
    expect(find.text('صلاة الفجر'), findsNothing);
    expect(find.text('أذكار الصباح أو المساء'), findsOneWidget);
    c.read(smallStepsProvider.notifier).put(const SmallSteps().begin(StepKind.fajr, noon));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('مستنياك على مهلك.'), findsOneWidget);
    expect(find.byType(StepDots), findsNothing);
    await close(t);
  });

  for (final lang in ['ar', 'en']) {
    test('every line is there: $lang', () {
      final l = AppLocalizations(Locale(lang));
      for (final k in [
        for (final s in PlantStage.values) s.line,
        for (final k in StepKind.values) 'step_${k.name}',
        for (final x in GardenTree.values) 'tree_${x.name}',
      ]) {
        expect(l.get(k), isNot(k));
      }
    });
  }
}
