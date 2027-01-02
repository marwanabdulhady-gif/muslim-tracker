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
import 'package:muslim_leader/logic/seasonal_resolver.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/providers/rukhsah_provider.dart';
import 'package:muslim_leader/providers/seasonal_provider.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/screens/garden_screen.dart';
import 'package:muslim_leader/screens/section_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/flipbook.dart';
import 'package:muslim_leader/widgets/dashboard/coach_room.dart';
import 'package:muslim_leader/widgets/illustrations/base.dart';
import 'package:muslim_leader/widgets/illustrations/coach.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x', debug: false);
  });

  Future<ProviderContainer> open(WidgetTester t, {UserRole role = UserRole.adultMale, double width = 390, String lang = 'ar', bool still = false, SeasonalEvent season = SeasonalEvent.none, int hour = 12}) async {
    Hive.box('settings').putAll({'userRole': role.index, 'locale': lang, 'overviewMode': 'room'});
    t.view
      ..physicalSize = Size(width, 2400)
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final now = DateTime.now();
    await t.pumpWidget(ProviderScope(
      overrides: [
        ...clockAt(DateTime(now.year, now.month, now.day, hour)),
        seasonalProvider.overrideWithValue(SeasonalResolution(season, SeasonalPhase.none)),
      ],
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: lang),
        locale: Locale(lang),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('ar'), Locale('en')],
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: still), child: child!),
        home: const Scaffold(body: DashboardScreen()),
      ),
    ));
    await t.pump(const Duration(seconds: 1));
    return ProviderScope.containerOf(t.element(find.byType(DashboardScreen)));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  // the coach is the only drawing inside the room's picture
  Finder coach() => find.descendant(of: find.byWidgetPredicate((w) => w is SizedBox && w.width == roomSize.width && w.height == roomSize.height), matching: find.byType(Illustration));

  testWidgets('the coach walks to the corner that is tapped, and its page opens', (t) async {
    final c = await open(t);
    expect(find.text('افتح'), findsNothing);
    final start = t.getCenter(coach());
    // the prayer rug itself
    final room = t.getRect(find.byWidgetPredicate((w) => w is SizedBox && w.width == roomSize.width && w.height == roomSize.height));
    await t.tapAt(room.topLeft + RoomCorner.prayer.spot * (room.width / roomSize.width));
    await t.pump();
    expect(c.read(roomCornerProvider), RoomCorner.prayer);
    await t.pump(const Duration(milliseconds: 400));
    final halfway = t.getCenter(coach());
    await t.pump(const Duration(seconds: 3));
    final there = t.getCenter(coach());
    expect(halfway.dx, lessThan(start.dx));
    expect(there.dx, lessThan(halfway.dx));

    await t.tap(find.text('افتح'));
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(t.widget<SectionScreen>(find.byType(SectionScreen)).initialId, 'prayer');
    await close(t);
  });

  for (final still in [false, true]) {
    testWidgets('the window looks out on the garden, and a tap goes there and back, still: $still', (t) async {
      await open(t, still: still);
      final room = t.getRect(find.byWidgetPredicate((w) => w is SizedBox && w.width == roomSize.width && w.height == roomSize.height));
      await t.tapAt(room.topLeft + roomWindow.center * (room.width / roomSize.width));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(GardenScreen), findsOneWidget);
      expect(find.byType(SectionScreen), findsNothing);
      expect(t.getRect(find.byType(GardenScreen)).size, t.view.physicalSize);
      Navigator.of(t.element(find.byType(GardenScreen))).pop();
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(GardenScreen), findsNothing);
      expect(t.takeException(), isNull);
      await close(t);
    });
  }

  testWidgets('with animations off the coach is simply there', (t) async {
    final c = await open(t, still: true);
    c.read(roomCornerProvider.notifier).state = RoomCorner.fitness;
    await t.pump();
    final at = t.getCenter(coach());
    await t.pump(const Duration(seconds: 3));
    expect(t.getCenter(coach()), at);
    await close(t);
  });

  testWidgets('a habit that is put away has no corner', (t) async {
    final c = await open(t);
    c.read(roomCornerProvider.notifier).state = RoomCorner.water;
    await t.pump(const Duration(seconds: 3));
    expect(find.text('افتح'), findsOneWidget);
    c.read(habitsProvider.notifier).toggle(Habit.water);
    await t.pump(const Duration(seconds: 3));
    expect(find.text('افتح'), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^شرب الماء')), findsNothing);
    c.read(habitsProvider.notifier).toggle(Habit.water);
    await close(t);
  });

  testWidgets('speaks to women as women, and children keep their cards', (t) async {
    await open(t, role: UserRole.adultFemale);
    expect(find.textContaining('دوسي على أي ركن'), findsOneWidget);
    await close(t);
    await open(t, role: UserRole.child);
    expect(find.byType(CoachRoom), findsNothing);
    await close(t);
  });

  test('nobody drinks while the fast is on', () {
    final light = DayLight.at(PrayerSchedule.of(cityById(null), DateTime(2027, 2, 15)), DateTime(2027, 2, 15, 11));
    for (final corner in RoomCorner.values) {
      expect(corner.moodIn(Ambience(light: light, fasting: true)), isNot(anyOf(CoachMood.tea, CoachMood.water, CoachMood.dates)));
    }
    expect(RoomCorner.water.moodIn(Ambience(light: light, resting: true)), CoachMood.water);
  });

  test('the coach prays on the rug, but never on rest days', () {
    final light = DayLight.at(PrayerSchedule.of(cityById(null), DateTime(2027, 2, 15)), DateTime(2027, 2, 15, 11));
    expect(RoomCorner.prayer.moodIn(Ambience(light: light)), CoachMood.pray);
    for (final corner in RoomCorner.values) {
      expect(corner.moodIn(Ambience(light: light, resting: true)), isNot(CoachMood.pray));
    }
  });

  testWidgets('rest days are gentle, and never say why', (t) async {
    final c = await open(t, role: UserRole.adultFemale);
    c.read(rukhsahProvider.notifier).set(true);
    await t.pump(const Duration(seconds: 3));
    // she's already sitting comfortably; nobody chose that corner
    expect(c.read(roomCornerProvider), isNull);
    expect(find.text('افتحي'), findsOneWidget);
    c.read(roomCornerProvider.notifier).state = RoomCorner.prayer;
    await t.pump(const Duration(seconds: 3));
    expect(find.textContaining('خدي راحتك'), findsOneWidget);
    expect(find.descendant(of: find.byType(CoachRoom), matching: find.textContaining(RegExp('/ ?5|حيض|دورة|رخصة'))), findsNothing);
    await close(t);
    // left on, it changes nothing for a man
    await open(t);
    expect(find.text('افتح'), findsNothing);
    await close(t);
    Hive.box('settings').delete('rukhsahActive');
  });

  for (final season in SeasonalEvent.values) {
    testWidgets('the room is drawn for ${season.name}, day and night', (t) async {
      for (final hour in const [11, 23]) {
        await open(t, season: season, hour: hour);
        await t.pump(const Duration(seconds: 1));
        expect(t.takeException(), isNull);
        await close(t);
      }
    });
  }

  testWidgets('the cat and the coach answer a tap', (t) async {
    final c = await open(t);
    final room = t.getRect(find.byWidgetPredicate((w) => w is SizedBox && w.width == roomSize.width && w.height == roomSize.height));
    RoomLifePainter life() => t.widgetList<FlipPaint>(find.byType(FlipPaint)).map((w) => w.painter()).whereType<RoomLifePainter>().single;
    expect(life().petted, isNull);
    await t.tapAt(room.topLeft + roomCat * (room.width / roomSize.width));
    await t.pump(const Duration(milliseconds: 500));
    expect(life().petted, isNotNull);
    final before = t.widget(coach()).key;
    await t.tapAt(t.getCenter(coach()));
    await t.pump(const Duration(milliseconds: 200));
    expect(t.widget(coach()).key, isNot(before));
    expect(c.read(roomCornerProvider), isNull);
    await t.pump(const Duration(seconds: 8));
    expect(t.widget(coach()).key, before);
    expect(life().petted, isNull);
    await close(t);
  });

  for (final lang in const ['ar', 'en']) {
    testWidgets('fits a narrow phone ($lang)', (t) async {
      final c = await open(t, width: 320, lang: lang);
      for (final corner in RoomCorner.values) {
        c.read(roomCornerProvider.notifier).state = corner;
        await t.pump(const Duration(seconds: 3));
        expect(t.takeException(), isNull);
      }
      await close(t);
    });
  }
}
