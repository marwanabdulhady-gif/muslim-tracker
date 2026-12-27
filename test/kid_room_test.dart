import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/kid_room.dart';
import 'package:muslim_leader/data/kid_lines.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_score.dart';
import 'package:muslim_leader/logic/doodle.dart';
import 'package:muslim_leader/logic/ink.dart';
import 'package:muslim_leader/logic/kid_room.dart';
import 'package:muslim_leader/logic/paper_photo.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/kid_room.dart';
import 'package:muslim_leader/screens/kid_timetable_screen.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/services/paper_sounds.dart' show paperRoutes;
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/kid/kid_scene.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  final now = DateTime.now(), schedule = PrayerSchedule.of(cityById(null), now);

  group('the child\'s day', () {
    final plan = KidRoomDoc(girl: true, week: {
      for (var d = 1; d <= 7; d++) d: const KidDay(lessons: [KidLesson.arabic, KidLesson.drawing], study: 4, sport: KidSport.swim, sportAt: 6),
    });
    DailyEntry day([Map<String, bool>? tasks]) => DailyEntry(id: 'x', roleSpecificTasks: tasks);
    List<KidDeed> next(DateTime at, [DailyEntry? d, KidRoomDoc? room]) => kidNext(day: d ?? day(), room: room ?? plan, schedule: schedule, now: at);

    test('the room is kept whole', () {
      final back = KidRoomDoc.fromJson(jsonDecode(jsonEncode(plan.copyWith(surah: 'الفيل', stories: ['نوح']).toJson())) as Map<String, dynamic>);
      expect(back.toJson(), plan.copyWith(surah: 'الفيل', stories: ['نوح']).toJson());
      expect(KidRoomDoc.fromJson(const {'week': {'9': {}, '1': {'lessons': ['gone', 'maths'], 'sport': 'gone'}}}).on(1).lessons, [KidLesson.maths]);
      expect(const KidRoomDoc().days, hasLength(5), reason: 'the days off show only when something is on');
      expect(plan.days, hasLength(7));
    });

    test('what the coach asks for goes with the hour', () {
      expect(next(schedule.fajr.subtract(const Duration(minutes: 5))), isEmpty, reason: 'the child is asleep');
      final morning = schedule.fajr.add(const Duration(minutes: 20));
      expect(next(morning).take(2), [KidDeed.prayer, KidDeed.bed]);
      final prayed = day({'kid:bed': true})..prayerStatus['fajr'] = PrayerDetails(fard: true);
      expect(next(morning, prayed).first, KidDeed.teethAm);
      expect(next(DateTime(now.year, now.month, now.day, 16, 5)), contains(KidDeed.study));
      expect(next(DateTime(now.year, now.month, now.day, 18, 5)), contains(KidDeed.training));
      expect(next(DateTime(now.year, now.month, now.day, 16, 5), null, const KidRoomDoc()), isNot(contains(KidDeed.study)));
      final night = next(schedule.isha.add(const Duration(minutes: 5)));
      expect(night, containsAllInOrder([KidDeed.prayer, KidDeed.bag, KidDeed.teethPm, KidDeed.adhkarSleep]));
      expect(night, isNot(contains(KidDeed.water)));
      expect(kidNext(day: day(), room: plan, schedule: schedule, now: schedule.asr, fasting: true), isNot(contains(KidDeed.water)));
    });

    test('the bag is for today in the morning, and for tomorrow later', () {
      expect(bagDay(DateTime(2026, 12, 27, 7)), DateTime.sunday);
      expect(bagDay(DateTime(2026, 12, 27, 20)), DateTime.monday);
      expect(bagDay(DateTime(2026, 12, 26, 20)), DateTime.sunday);
    });

    test('a star for each good thing, and these are never to-dos', () {
      final d = day({'kid:bed': true, 'homework': true, 'kid:bag': false, 'something else': true})
        ..prayerStatus['asr'] = PrayerDetails(fard: true)
        ..quranRead = true
        ..waterIntake = 4;
      expect(kidStars(d), 5);
      expect([for (final k in KidDeed.values) k.key].nonNulls.where(isCustomTodoKey), isEmpty);
    });

    test('there is a line for everything, with nothing left to fill in', () {
      expect(kidWords.keys.toSet(), KidDeed.values.toSet());
      for (final p in KidPlace.values) {
        if (p != KidPlace.kid && p != KidPlace.rug) expect(kidPlaceNames, contains(p.name));
      }
    });
  });

  group('a paper drawing', () {
    // a white sheet lying askew on a brown table, with a red mark near its top left
    const corners = [Offset(0.2, 0.15), Offset(0.85, 0.22), Offset(0.78, 0.8), Offset(0.12, 0.7)];
    Pixels table() {
      const w = 320, h = 240;
      final px = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final p = Offset(x / w, y / h);
          var inside = true;
          for (var i = 0; i < 4; i++) {
            final a = corners[i], b = corners[(i + 1) % 4];
            if ((b - a).dx * (p - a).dy - (b - a).dy * (p - a).dx < 0) inside = false;
          }
          final red = (p - const Offset(0.3, 0.27)).distance < 0.03, c = !inside ? const [120, 80, 50] : (red ? const [200, 40, 40] : const [225, 215, 195]);
          px.setAll((y * w + x) * 4, [...c, 255]);
        }
      }
      return Pixels(w, h, px);
    }

    test('its corners are found, and it lies flat and white', () {
      final photo = table(), found = paperCorners(photo);
      for (var i = 0; i < 4; i++) {
        expect((found[i] - corners[i]).distance, lessThan(0.03), reason: 'corner $i');
      }
      final flat = flatten(photo, found, most: 200);
      List<int> at(double x, double y) => flat.rgba.sublist(((y * flat.height).floor() * flat.width + (x * flat.width).floor()) * 4).take(3).toList();
      expect(at(0.8, 0.8).every((v) => v > 240), isTrue, reason: 'the paper is white');
      expect(at(0.03, 0.03)[2], greaterThan(200), reason: 'none of the table is left');
      final reds = [for (var y = 0; y < 20; y++) for (var x = 0; x < 20; x++) if (at(x / 20, y / 20)[1] < 120) Offset(x / 20, y / 20)];
      expect(reds, isNotEmpty);
      expect(reds.every((o) => o.dx < 0.35 && o.dy < 0.4), isTrue, reason: 'the mark is where it was drawn');
    });

    test('without a clear sheet nearly the whole photo is taken', () {
      final plain = Pixels(50, 50, Uint8List(50 * 50 * 4));
      expect(paperArea(paperCorners(plain)), greaterThan(0.6));
    });

    test('it is kept with the drawings', () {
      const d = Drawing(id: '1', strokes: [], hung: true, photo: 'w_1.png');
      expect(Drawing.read(d.toJson())?.photo, 'w_1.png');
      expect(Drawing.read(d.copyWith(hung: false).toJson())?.photo, 'w_1.png');
    });
  });

  group('the room', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      HttpOverrides.global = TestHttpOverrides();
      await initializeDateFormatting();
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
      await openTestBoxes();
    });
    setUp(() async {
      await Hive.box('settings').clear();
      await Hive.box('user_docs').clear();
      await Hive.box<DailyEntry>('daily_entries').clear();
      Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99, 'userRole': UserRole.child.index});
    });
    tearDownAll(Hive.close);

    final asr = schedule.asr.add(const Duration(minutes: 10));

    Future<ProviderContainer> open(WidgetTester tester, {bool fresh = false, Size size = const Size(390, 844), double text = 1, String lang = 'en', bool still = false}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Hive.box('settings').put('locale', lang);
      if (!fresh) {
        Hive.box('user_docs').put('guest_kidRoom', jsonEncode({
          'updatedAt': now.toIso8601String(),
          'data': KidRoomDoc(girl: false, week: {for (var d = 1; d <= 7; d++) d: const KidDay(lessons: [KidLesson.maths])}, surah: 'الفيل').toJson(),
        }));
      }
      await tester.pumpWidget(ProviderScope(
        overrides: [...clockAt(asr), nextStepsProvider.overrideWith((ref) => const [])],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.child, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          navigatorObservers: [paperRoutes],
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text), disableAnimations: still), child: child!),
          home: const HomeShell(),
        ),
      ));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      return ProviderScope.containerOf(tester.element(find.byType(HomeShell)));
    }

    // the flip book turns a beat at a time
    Future<void> wait(WidgetTester tester, [double seconds = 2]) async {
      for (var i = 0; i < seconds * 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> close(WidgetTester tester) async {
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    }

    Future<void> say(WidgetTester tester, String word) async {
      await tester.tap(find.text(word));
      await wait(tester);
    }

    KidRoomScreenState room(WidgetTester tester) => tester.state(find.byType(KidRoomScreen));
    Future<void> touch(WidgetTester tester, KidPlace place, [int at = 0]) async {
      room(tester).touch((place: place, at: at));
      await wait(tester);
    }

    testWidgets('opens on the room, first asking whose it is', (tester) async {
      final c = await open(tester, fresh: true);
      expect(find.byType(KidRoomScreen), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
      expect(find.text(kidWhose.en), findsOneWidget);
      await say(tester, kidGirl.en);
      expect(c.read(kidRoomProvider).girl, isTrue);
      await wait(tester, 8);
      expect(find.text(kidYes.en), findsOneWidget, reason: 'then the coach asks for one thing');
      await close(tester);
    });

    testWidgets('they pray together, the lantern is lit, and the eraser puts it out', (tester) async {
      final c = await open(tester);
      expect(find.textContaining("It's time for Asr"), findsOneWidget);
      await say(tester, kidYes.en);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true), reason: 'only the child says it is done');
      await say(tester, kidWords[KidDeed.prayer]!.end.en);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.onTime, isTrue);
      expect(kidStars(c.read(dailyEntryProvider)), 1);
      await tester.tap(find.bySemanticsLabel(kidUndo.en));
      await wait(tester);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isFalse);
      await close(tester);
    });

    testWidgets('a lantern whose time has passed asks, and one to come waits', (tester) async {
      final c = await open(tester);
      await touch(tester, KidPlace.lantern, 3);
      expect(find.textContaining('has not come yet'), findsOneWidget);
      await touch(tester, KidPlace.lantern, 0);
      await say(tester, kidDidIt.en);
      expect(c.read(dailyEntryProvider).prayerStatus['fajr']?.fard, isTrue);
      expect(c.read(dailyEntryProvider).prayerStatus['fajr']?.onTime, isFalse);
      await close(tester);
    });

    testWidgets('a touch on the fish itself drinks, glass by glass', (tester) async {
      final c = await open(tester), box = tester.getSize(find.byType(KidRoomScreen));
      // a real finger, where the bowl is on the page
      final st = room(tester), painter = tester.widget<CustomPaint>(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is KidRoomPainter)).painter! as KidRoomPainter;
      final at = st.stage.toView(painter.placeOf((place: KidPlace.bowl, at: 0)));
      expect((Offset.zero & box).contains(at), isTrue);
      await tester.tapAt(at);
      await wait(tester);
      await say(tester, kidWords[KidDeed.water]!.end.en);
      await touch(tester, KidPlace.bowl);
      await say(tester, kidWords[KidDeed.water]!.end.en);
      expect(c.read(dailyEntryProvider).waterIntake, 2);
      await close(tester);
    });

    testWidgets('the toys go home one by one, and tidying counts with the last', (tester) async {
      final c = await open(tester);
      for (var i = 0; i < KidStage.toys.length; i++) {
        expect(c.read(dailyEntryProvider).roleSpecificTasks[KidDeed.tidy.key], isNot(true));
        await touch(tester, KidPlace.toy, i);
      }
      expect(c.read(dailyEntryProvider).roleSpecificTasks[KidDeed.tidy.key], isTrue);
      await close(tester);
    });

    testWidgets('leaving something in the middle records nothing', (tester) async {
      final c = await open(tester);
      await touch(tester, KidPlace.table);
      await say(tester, kidStudyWord.en);
      await say(tester, kidLater.en);
      expect(c.read(dailyEntryProvider).roleSpecificTasks[KidDeed.study.key], isNot(true));
      await touch(tester, KidPlace.bed);
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.byType(KidRoomScreen), findsOneWidget);
      expect(room(tester).stage.doing, isNull);
      expect(c.read(dailyEntryProvider).roleSpecificTasks[KidDeed.bed.key], isNot(true));
      await close(tester);
    });

    testWidgets('a finished story joins the pile, and can be taken back', (tester) async {
      final c = await open(tester);
      await touch(tester, KidPlace.tent);
      await say(tester, kidReadStory.en);
      await say(tester, kidWords[KidDeed.story]!.end.en);
      await say(tester, 'Yunus');
      expect(c.read(kidRoomProvider).stories, ['Yunus']);
      expect(c.read(dailyEntryProvider).roleSpecificTasks['reading'], isTrue);
      await tester.tap(find.bySemanticsLabel(kidUndo.en));
      await wait(tester);
      expect(c.read(kidRoomProvider).stories, isEmpty);
      await close(tester);
    });

    testWidgets('the coach hides, is not where it isn\'t, and is found', (tester) async {
      await open(tester);
      await touch(tester, KidPlace.coach);
      await say(tester, kidHide.en);
      await wait(tester, 4);
      expect(room(tester).stage.hiding, isNot(-1));
      await touch(tester, KidPlace.bowl);
      expect(room(tester).stage.hiding, isNot(-1));
      await touch(tester, KidPlace.coach);
      expect(find.text(kidHideFound.en), findsOneWidget);
      await close(tester);
    });

    testWidgets('the timetable is filled in by touch', (tester) async {
      final c = await open(tester);
      await touch(tester, KidPlace.timetable);
      await say(tester, kidEditPlan.en);
      expect(find.byType(KidTimetableScreen), findsOneWidget);
      await say(tester, 'Tue');
      await say(tester, 'Drawing');
      await tester.scrollUntilVisible(find.text('Karate'), 80, scrollable: find.descendant(of: find.byType(KidTimetableScreen), matching: find.byType(Scrollable)).first);
      await say(tester, 'Karate');
      final tue = c.read(kidRoomProvider).on(DateTime.tuesday);
      expect(tue.lessons, [KidLesson.maths, KidLesson.drawing]);
      expect(tue.sport, KidSport.karate);
      await close(tester);
    });

    testWidgets('a drawing of theirs hangs in the room, apart from the grown-ups\' own', (tester) async {
      final c = await open(tester);
      c.read(kidDoodlesProvider.notifier).keep(const Drawing(id: 'a', hung: true, strokes: [InkStroke(InkTool.crayon, Color(0xFFD9584F), 30, [Offset(100, 100), Offset(800, 700)])]));
      await wait(tester);
      expect(c.read(doodlesProvider), isEmpty);
      await touch(tester, KidPlace.wall);
      await say(tester, kidDraw.en);
      expect(find.text('Asr'), findsNothing);
      await close(tester);
    });

    testWidgets('the cards are one touch away, and so is the way back', (tester) async {
      await open(tester);
      await tester.tap(find.bySemanticsLabel('Cards'));
      await wait(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Room').first);
      await wait(tester);
      expect(find.byType(KidRoomScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('the adhan opens the lanterns', (tester) async {
      await open(tester);
      await say(tester, kidLater.en);
      NotificationService.opened.value = 'adhan:asr';
      await wait(tester);
      expect(find.textContaining("It's time for Asr"), findsOneWidget);
      await close(tester);
    });

    testWidgets('everything works with nothing moving', (tester) async {
      final c = await open(tester, still: true);
      await say(tester, kidYes.en);
      await say(tester, kidWords[KidDeed.prayer]!.end.en);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      for (var i = 0; i < KidStage.toys.length; i++) {
        await touch(tester, KidPlace.toy, i);
      }
      expect(c.read(dailyEntryProvider).roleSpecificTasks[KidDeed.tidy.key], isTrue);
      await touch(tester, KidPlace.coach);
      await say(tester, kidHide.en);
      await touch(tester, KidPlace.coach);
      expect(find.text(kidHideFound.en), findsOneWidget);
      await close(tester);
    });

    for (final (size, text, lang) in const [(Size(320, 568), 1.6, 'ar'), (Size(320, 568), 1.0, 'en'), (Size(1280, 800), 1.0, 'ar'), (Size(844, 390), 1.3, 'en')]) {
      testWidgets('fits $size at $text in $lang', (tester) async {
        await open(tester, size: size, text: text, lang: lang);
        for (final p in const [KidPlace.teddy, KidPlace.tent, KidPlace.timetable, KidPlace.basin, KidPlace.wall]) {
          await touch(tester, p);
          expect(tester.takeException(), isNull);
        }
        await tester.dragFrom(size.center(Offset.zero) - Offset(0, size.height * 0.2), const Offset(-300, 200));
        await wait(tester);
        await close(tester);
      });
    }
  });
}
