import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_score.dart';
import 'package:muslim_leader/logic/light_day.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/companion_provider.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/providers/seasonal_provider.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/light_day_view.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  final real = DateTime.now(), noon = DateTime(real.year, real.month, real.day, 12, 30);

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

  test('ends by itself, crosses a month, and keeps the days gone by', () {
    final n = LightDaysNotifier()..start(DateTime(2026, 12, 30, 23), days: 3);
    int left(int month, int day, [int year = 2026]) => LightDays.left(n.state, DateTime(year, month, day, 9));
    expect([left(12, 29), left(12, 30), left(12, 31), left(1, 1, 2027), left(1, 2, 2027)], [0, 3, 2, 1, 0]);
    n.stop(DateTime(2026, 12, 31, 8));
    expect(n.state, {'2026-12-30'});
    expect(LightDaysNotifier().state, {'2026-12-30'}, reason: 'remembered');
    n.start(DateTime(2027, 2, 1), days: 40);
    expect(LightDays.left(n.state, DateTime(2027, 2, 1)), LightDays.most);
    expect(CloudBackup.isBackedUp(LightDays.key), isFalse, reason: 'stays on the phone');
  });

  test('the score asks for the five and two small things, and takes no hasanat away', () {
    final day = DailyEntry.createDefault('2026-12-21_adultMale_guest').copyWith(quranRead: true, waterIntake: 1, azkar: {'morning': true});
    for (final k in fardPrayers) {
      day.prayerStatus[k] = PrayerDetails(fard: true);
    }
    final full = DayScore.of(day, UserRole.adultMale);
    expect(full.percent, lessThan(100));
    LightDaysNotifier().start(DateTime(2026, 12, 21));
    final light = DayScore.of(day, UserRole.adultMale);
    expect((light.completed, light.total, light.percent), (7, 7, 100));
    expect(light.hasanat, full.hasanat);
    expect(DayScore.of(DailyEntry.createDefault('2026-12-22_adultMale_guest'), UserRole.adultMale).total, full.total, reason: 'only that day');
  });

  Future<ProviderContainer> open(WidgetTester t, {UserRole role = UserRole.adultMale, bool rest = false, bool fast = false, Size size = const Size(400, 1900)}) async {
    Hive.box('settings').putAll({'userRole': role.index, 'locale': 'ar', 'rukhsahActive': rest});
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [...clockAt(noon), fastingProvider.overrideWithValue(fast)],
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('ar')],
        home: const Scaffold(body: DashboardScreen()),
      ),
    ));
    await t.pump(const Duration(seconds: 1));
    return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  testWidgets('from the door on the page to a light day, and back', (t) async {
    final c = await open(t);
    await t.tap(find.text('يومك تقيل؟ خلّيه خفيف'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text('النهارده بس'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(LightDayView), findsOneWidget);
    expect(find.byType(LightDayDoor), findsNothing);
    expect(c.read(gentleProvider), isTrue);
    expect(c.read(nextStepsProvider).where((s) => !LightDays.keeps(s.id)), isEmpty);

    await t.tap(find.text('الظهر'));
    await t.tap(find.text('كوباية مياه'));
    await t.pump(const Duration(milliseconds: 300));
    final day = c.read(dailyEntryProvider);
    expect((day.prayerStatus['dhuhr']!.fard, day.waterIntake), (true, 1));

    await t.ensureVisible(find.text('رجّعلي يومي الكامل'));
    await t.tap(find.text('رجّعلي يومي الكامل'));
    await t.pump(const Duration(seconds: 1));
    expect(find.byType(LightDayView), findsNothing);
    expect(c.read(dailyEntryProvider).waterIntake, 1, reason: 'nothing written is lost');
    await close(t);
  });

  testWidgets('a rest day has no lanterns, and a fasting day no glass', (t) async {
    LightDaysNotifier().start(noon);
    await open(t, role: UserRole.adultFemale, rest: true);
    final view = find.byType(LightDayView);
    expect(find.descendant(of: view, matching: find.text('الظهر')), findsNothing);
    expect(find.descendant(of: view, matching: find.text('كوباية مياه')), findsOneWidget);
    await close(t);
    await open(t, fast: true);
    expect(find.descendant(of: view, matching: find.text('الظهر')), findsOneWidget);
    expect(find.descendant(of: view, matching: find.text('كوباية مياه')), findsNothing);
    expect(find.descendant(of: view, matching: find.text('أذكار النوم')), findsOneWidget);
    await close(t);
  });

  testWidgets('children keep their day, and it fits a narrow phone', (t) async {
    LightDaysNotifier().start(noon);
    await open(t, role: UserRole.child);
    expect(find.byType(LightDayView), findsNothing);
    await close(t);
    await open(t, size: const Size(320, 1900));
    expect(find.byType(LightDayView), findsOneWidget);
    expect(t.takeException(), isNull);
    await close(t);
  });
}
