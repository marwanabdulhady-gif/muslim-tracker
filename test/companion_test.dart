import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/widgets/settings/coach_dialect_picker.dart';
import 'package:muslim_leader/widgets/journal/ink_text.dart';
import 'package:muslim_leader/widgets/family/relatives_widgets.dart';
import 'package:muslim_leader/screens/news_screen.dart';
import 'package:muslim_leader/screens/ideas_screen.dart';
import 'package:muslim_leader/screens/agreed_screen.dart';
import 'package:muslim_leader/logic/dialect_profile.dart';
import 'package:muslim_leader/logic/family_look.dart';
import 'package:muslim_leader/data/ideas.dart';
import 'package:muslim_leader/logic/day_score.dart';
import 'package:muslim_leader/providers/my_habits_provider.dart';
import 'package:muslim_leader/providers/us_provider.dart';
import 'package:muslim_leader/screens/habit_pack_screen.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/widgets/habits/my_habits_card.dart';
import 'package:muslim_leader/widgets/heart/us_card.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/data/docs/meetings.dart';
import 'package:muslim_leader/data/adhkar.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/heart.dart';
import 'package:muslim_leader/data/docs/moments.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/coach_look.dart';
import 'package:muslim_leader/logic/companion.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/companion_provider.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/screens/adhkar_screen.dart';
import 'package:muslim_leader/screens/coach_look_screen.dart';
import 'package:muslim_leader/screens/calm_screen.dart' show CalmScreen;
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/morning_screen.dart';
import 'package:muslim_leader/screens/reset_screen.dart' show ResetDoor, ResetScreen;
import 'package:muslim_leader/screens/welcome_back_screen.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/services/photos/photo_store.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/companion/companion_card.dart';
import 'package:muslim_leader/widgets/companion/photos.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide UserResponse;

import 'helpers/test_helper.dart';

/// Keeps photos in memory.
class _Photos implements PhotoStore {
  final kept = <String, Uint8List>{};
  @override
  Future<void> keep(String uid, String name, XFile from) async => kept['$uid/$name'] = await from.readAsBytes();
  @override
  Future<Uint8List?> read(String uid, String name) async => kept['$uid/$name'];
  @override
  Future<void> delete(String uid, String name) async => kept.remove('$uid/$name');
  @override
  Future<void> wipe(String uid) async => kept.clear();
}

final _dot = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  final now = DateTime.now();
  final s = PrayerSchedule.of(cityById(null), now);
  const minute = Duration(minutes: 1);
  final morning = s.fajr.add(const Duration(hours: 1));

  group('when the coach comes by', () {
    test('one visit for each part of the day, none before Fajr', () {
      expect(visitAt(s, s.fajr.subtract(minute)), isNull);
      expect(visitAt(s, s.fajr), Visit.morning);
      expect(visitAt(s, s.dhuhr), Visit.noon);
      expect(visitAt(s, s.asr), Visit.evening);
      expect(visitAt(s, s.isha), Visit.night);
    });

    test('good morning comes at the chosen hour, but after Fajr and before Dhuhr', () {
      DateTime wake(int at) => planVisits(s, at).first.$2;
      final fits = s.fajr.add(const Duration(hours: 2)).difference(s.day).inMinutes;
      expect(wake(fits), s.day.add(Duration(minutes: fits)));
      expect(wake(0), s.fajr.add(const Duration(minutes: 45)));
      expect(wake(23 * 60).isBefore(s.dhuhr), isTrue);
      final plan = planVisits(s, 7 * 60);
      for (final (visit, at) in plan) {
        expect(visitAt(s, at), visit, reason: '$visit is asked in its own time');
      }
    });

    test('every line is written in both languages, for a man and a woman, with and without a name', () {
      const told = [(kind: 'work', text: ''), (kind: 'note', text: 'اجتماع')];
      final lines = [
        for (var d = 0; d < 12; d++)
          for (final v in Visit.values) ...[
            opening(v, day: DateTime(2026, 1, 1 + d)),
            opening(v, day: DateTime(2026, 1, 1 + d), name: 'سلمى', task: 'عرض', told: told[d % 2], sleptBadly: d.isOdd),
          ],
        for (final a in [...activities, ...taskAnswers]) ...[a.name, ...a.replies],
        for (var i = 1; i <= 4; i++) ...[replyToMood(i, morning: true), replyToMood(i, morning: false)],
        ...noteReplies, afterHardDay, pleased('سلمى'), pleased(''),
      ];
      for (final l in lines) {
        for (final words in [l.ar, l.of('ar', her: true), l.en]) {
          expect(words, isNot(contains('{')), reason: words);
        }
        expect(l.ar, matches(RegExp('[\u0621-\u064A]')));
        expect(l.en, isNot(matches(RegExp('^[\u0621-\u064A]'))));
      }
    });

    test('it calls people by name, in their own gender, with other words each day', () {
      final days = [for (var d = 1; d <= 12; d++) DateTime(2026, 3, d)];
      final him = {for (final d in days) opening(Visit.evening, day: d, name: ' مروان ').of('ar')};
      final her = {for (final d in days) opening(Visit.evening, day: d, name: 'سارة').of('ar', her: true)};
      expect(him, contains('إزيك يا مروان؟ عملت إيه النهارده؟'));
      expect(her, contains('إزيك يا سارة؟ عملتِ إيه النهارده؟'));
      expect({for (final d in days) opening(Visit.morning, day: d, name: 'مروان').ar}, contains('صباح الفل يا مروان'));
      expect(him.length, greaterThan(2));
      expect(opening(Visit.noon, day: days[0]).ar, isNot(opening(Visit.noon, day: days[1]).ar));
      expect(opening(Visit.noon, day: days[0]).ar, isNot(contains(' يا ')));
    });

    test('it picks up on what it was told, and a long note is not read back', () {
      final day = DateTime(2026, 3, 1);
      expect(opening(Visit.evening, day: day, told: (kind: 'road', text: '')).en, contains('arrive safely'));
      expect(opening(Visit.evening, day: day, told: (kind: 'note', text: 'عندي اجتماع')).ar, contains('«عندي اجتماع»'));
      expect(opening(Visit.evening, day: day, told: (kind: 'note', text: 'x' * 80)).en, isNot(contains('xxx')));
      expect(opening(Visit.evening, day: day, task: 'Slides', told: (kind: 'road', text: '')).en, contains('Slides'));
      expect(opening(Visit.night, day: day, sleptBadly: true).en, contains("hadn't slept well"));
    });
  });

  group('messages through the day', () {
    final blank = DailyEntry.createDefault('');
    List<Touch> plan({TalkLevel level = TalkLevel.normal, DailyEntry? page, Set<Visit> met = const {}, Set<String> quiet = const {}, int wakeAt = 7 * 60}) =>
        planTouches(schedule: s, wakeAt: wakeAt, level: level, today: page ?? blank, role: UserRole.adultMale, met: met, quiet: quiet, name: 'مروان');

    test('as many as chosen, in order, never crowded, between Fajr and the night', () {
      for (final level in TalkLevel.values) {
        for (var h = 4; h < 14; h++) {
          final t = plan(level: level, wakeAt: h * 60);
          expect(t.length, lessThanOrEqualTo(level.perDay));
          for (var i = 1; i < t.length; i++) {
            expect(t[i].at.difference(t[i - 1].at), greaterThanOrEqualTo(const Duration(minutes: 30)), reason: '$level woke at $h');
          }
          expect(t.first.at.isAfter(s.fajr), isTrue);
          expect(t.last.at.isAfter(s.isha.add(const Duration(minutes: 80))), isFalse);
        }
      }
      expect(plan(level: TalkLevel.little).length, 3);
      expect(plan().length, 5);
      expect(plan(level: TalkLevel.lots).length, 7);
    });

    test('what is done, answered or reminded elsewhere is left alone', () {
      Iterable<String> steps(List<Touch> t) => t.map((x) => x.opens).where((o) => o.startsWith('step:'));
      expect(steps(plan(level: TalkLevel.lots)), contains('step:azkar_am'));
      final done = blank.copyWith(azkar: {'morning': true, 'evening': true}, quranRead: true, mainTask: 'x', waterIntake: 8);
      expect(steps(plan(level: TalkLevel.lots, page: done)), isEmpty);
      expect(steps(plan(level: TalkLevel.lots, quiet: {'azkar_am', 'azkar_pm'})).where((o) => o.contains('azkar')), isEmpty);
      expect(plan(met: {Visit.noon, Visit.evening}).length, 3);
    });

    test('nothing private is written on a locked phone', () {
      final page = blank.copyWith(mainTask: 'سر كبير', azkar: {'morning': true});
      for (final t in plan(level: TalkLevel.lots, page: page)) {
        expect('${t.title.ar}${t.body.ar}', isNot(contains('سر كبير')));
      }
    });
  });

  test('adhkar: every set holds together', () {
    for (final time in AdhkarTime.values) {
      final list = adhkarFor(time);
      expect(list.length, greaterThan(8));
      expect({for (final d in list) d.id}.length, list.length);
      expect(list.first.id, 'kursi');
      expect(list.every((d) => d.times > 0 && d.sourceAr.isNotEmpty && d.sourceEn.isNotEmpty), isTrue);
    }
    String letters(Iterable<Dhikr> l) => l.map((d) => d.text).join().replaceAll(RegExp('[^\u0621-\u064A ]'), '');
    expect(letters(adhkarFor(AdhkarTime.evening)), isNot(contains('أصبحنا وأصبح')));
    expect(letters(adhkarFor(AdhkarTime.morning)), isNot(contains('أمسينا وأمسى')));
  });

  group('in the app', () {
    late _Photos photos;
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
      Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99});
      NotificationService.opened.value = null;
      photos = _Photos();
    });
    tearDownAll(Hive.close);

    Future<ProviderContainer> open(WidgetTester tester, Widget home, DateTime at, {String lang = 'en'}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.7;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...clockAt(at),
          nextStepsProvider.overrideWith((ref) => const []),
          photoStoreProvider.overrideWithValue(photos),
          photosSupportedProvider.overrideWithValue(true),
          takePhotoProvider.overrideWithValue(({required camera}) async => XFile.fromData(_dot, name: 'x.png')),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          navigatorObservers: [paperRoutes],
          home: home,
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      return ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    }

    testWidgets('good morning comes up once, keeps the sleep and the task, and opens the day', (tester) async {
      final c = await open(tester, const HomeShell(), morning);
      await settle(tester);
      expect(find.byType(MorningScreen), findsOneWidget);
      await tester.tap(find.byType(AnswerChip).first);
      await tester.pump();
      expect(c.read(heartProvider).moodsOn(dayKey(now))['morning'], adultMoods.first.emoji);
      await tester.enterText(find.byType(TextField), 'Finish slides');
      expect(c.read(dailyEntryProvider).mainTask, 'Finish slides');
      final openDay = find.text('Open my day');
      await tester.scrollUntilVisible(openDay, 200, scrollable: find.byType(Scrollable).first);
      await tester.pump();
      await tester.tap(openDay);
      await settle(tester);
      expect(find.byType(MorningScreen), findsNothing);
      expect(c.read(visitProvider), isNull);
      expect(tester.takeException(), isNull);
      await close(tester);

      await open(tester, const HomeShell(), morning); // opened again the same morning
      await settle(tester);
      expect(find.byType(MorningScreen), findsNothing);
      await close(tester);
    });

    testWidgets('good morning closes quietly for someone who does not follow tasks', (tester) async {
      Hive.box('settings').put('habits', ['prayer']);
      addTearDown(() => Hive.box('settings').delete('habits'));
      await open(tester, const MorningScreen(), morning);
      expect(find.byType(MorningScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('on a narrow phone, no word of the greeting is broken in two', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Builder(builder: (context) {
          const line = 'Good morning Abdulrahman';
          double widest(TextStyle s) => (TextPainter(text: TextSpan(text: 'Abdulrahman', style: DefaultTextStyle.of(context).style.merge(s)), textDirection: TextDirection.ltr)..layout()).width;
          const big = TextStyle(fontSize: 34);
          expect(widest(big), greaterThan(90));
          expect(widest(wholeWords(context, line, big, 90)), lessThanOrEqualTo(90));
          expect(wholeWords(context, line, big, 2000), big);
          return const SizedBox();
        }),
      ));
    });

    testWidgets('a tapped adhkar notification opens them, over anything else', (tester) async {
      NotificationService.opened.value = 'azkar_morning';
      await open(tester, const HomeShell(), morning);
      await settle(tester);
      expect(find.byType(AdhkarScreen), findsOneWidget);
      expect(find.byType(MorningScreen), findsNothing);
      expect(NotificationService.opened.value, isNull);
      await close(tester);
    });

    testWidgets('the coach speaks the dialect picked, Egyptian until then', (tester) async {
      Hive.box('settings').putAll({'locale': 'ar', 'cityId': 'jeddah'});
      Hive.box('settings').delete('coachDialect');
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: CoachDialectPicker())), morning);
      expect(c.read(coachDialectProvider), Dialect.egyptian);
      expect(find.text('عامل إيه النهارده؟'), findsOneWidget);
      await tester.tap(find.text('شامية'));
      await settle(tester);
      expect(find.text('كيف كان نهارك؟'), findsOneWidget);
      expect(CoachDialectNotifier().state, Dialect.levantine); // kept
      Hive.box('settings').delete('coachDialect');
      await close(tester);
    });

    testWidgets('what is new shows once', (tester) async {
      Hive.box('settings').put('newsSeen', 0);
      await open(tester, const HomeShell(), s.fajr.subtract(const Duration(hours: 1))); // before the day's good morning
      await settle(tester);
      expect(find.byType(NewsScreen), findsOneWidget);
      expect(NewsScreen.waiting, isFalse);
      await close(tester);
    });

    testWidgets('a habit is picked from the pack, done with the coach, and never holds the day back', (tester) async {
      final c = await open(tester, const HabitPackScreen(), morning);
      final before = DayScore.of(c.read(dailyEntryProvider), UserRole.adultMale, habits: c.read(habitsProvider));
      expect(c.read(myHabitsProvider), isEmpty);
      await tester.tap(find.text('Brush my teeth'));
      await settle(tester);
      expect(c.read(myHabitsProvider).map((h) => h.id), ['habit:teeth']);
      int total() => DayScore.of(c.read(dailyEntryProvider), UserRole.adultMale, habits: c.read(habitsProvider)).total;
      expect(total(), before.total);
      await tester.pumpWidget(const SizedBox());
      await close(tester);

      final d = await open(tester, const Scaffold(body: SingleChildScrollView(child: MyHabitsCard())), morning);
      await settle(tester);
      expect(find.text("Let's brush our teeth together, just two minutes."), findsOneWidget);
      await tester.ensureVisible(find.text('Brush my teeth').last);
      await tester.tap(find.text('Brush my teeth').last);
      await settle(tester);
      expect(d.read(dailyEntryProvider).roleSpecificTasks['habit:teeth'], isTrue);
      expect(find.text('All done, well done!'), findsOneWidget);
      await close(tester);
    });

    testWidgets('a habit of the user\'s own keeps its name, drawing and hour', (tester) async {
      final c = await open(tester, const HabitPackScreen(), morning);
      await tester.scrollUntilVisible(find.textContaining('Make a habit of your own'), 300, scrollable: find.byType(Scrollable).first);
      await tester.tap(find.textContaining('Make a habit of your own'));
      await settle(tester);
      await tester.ensureVisible(find.text('Add it to my day'));
      await tester.tap(find.text('Add it to my day'));
      await settle(tester);
      expect(find.text('Write its name first'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Call mum');
      await tester.tap(find.text('Add it to my day'));
      await settle(tester);
      final mine = c.read(myHabitsProvider).single;
      expect((mine.name.en, mine.own, mine.private, mine.from), ('Call mum', true, true, 18 * 60));
      expect(HabitPrefsNotifier().state.own.single.name, 'Call mum');
      await close(tester);
    });

    testWidgets("a married woman's corner opens only when she asks, stays on the phone, and forgets when closed", (tester) async {
      Hive.box('settings').put('userRole', UserRole.adultFemale.index);
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: Column(children: [UsInvitation(), UsCard()]))), morning);
      expect(find.text('My husband and I'), findsNothing);
      await tester.tap(find.text('Open it'));
      await settle(tester);
      expect(find.text('My husband and I'), findsOneWidget);
      await tester.ensureVisible(find.text('Molokhia'));
      await tester.tap(find.text('Molokhia'));
      await tester.ensureVisible(find.text('I intend it'));
      await tester.tap(find.text('I intend it'));
      await settle(tester);
      final day = c.read(usProvider).day(dayKey(c.read(currentDateProvider)));
      expect((day.food, day.renewed), ('Molokhia', true));
      expect(CloudBackup.isBackedUp(UsNotifier.keyFor('guest')), isFalse);
      c.read(usProvider.notifier).home(17 * 60);
      expect(c.read(usProvider).remindsAt, isNull);
      c.read(usProvider.notifier).remind(true);
      expect(c.read(usProvider).remindsAt, 16 * 60 + 20);
      await settle(tester);
      await tester.ensureVisible(find.text('Close this corner'));
      await tester.tap(find.text('Close this corner'));
      await settle(tester);
      await tester.tap(find.text('Close this corner').last);
      await settle(tester);
      expect(c.read(usProvider).on, isFalse);
      expect('${Hive.box('settings').get(UsNotifier.keyFor('guest'))}', isNot(contains('Molokhia')));
      expect(untilHome(110, 'ar'), 'فاضل ساعة و50 دقيقة على رجوعه');
      expect(untilHome(185, 'ar'), 'فاضل 3 ساعات و5 دقايق على رجوعه');
      await close(tester);
    });

    testWidgets('an idea is turned over, and a liked one joins the day', (tester) async {
      final c = await open(tester, const IdeasScreen(), morning);
      final cards = c.read(ideasProvider).cards;
      final i = cards.indexWhere((x) => x.kind == IdeaKind.todo);
      for (var n = 0; n < i; n++) {
        await tester.tap(find.text('Another'));
        await settle(tester);
      }
      await tester.tap(find.text('I like it'));
      await settle(tester);
      expect(c.read(dailyEntryProvider).roleSpecificTasks[cards[i].text.en], isFalse);
      expect(find.text(cards[i].text.en), findsNothing);
      await close(tester);
    });

    testWidgets('a meeting is agreed from the sheet, and can be cancelled and undone', (tester) async {
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: RelativesPanel())), morning);
      c.read(relativesProvider.notifier).add('Mona', 'maternalAunt');
      await settle(tester);
      await tester.tap(find.textContaining('We set a time'));
      await settle(tester);
      await tester.tap(find.text('Agreed'));
      await settle(tester);
      expect(find.text('Write who it is with'), findsOneWidget);
      await tester.tap(find.text('Mona').last);
      await settle(tester);
      await tester.ensureVisible(find.text('Agreed'));
      await tester.tap(find.text('Agreed'));
      await settle(tester);
      expect(c.read(meetingsProvider).single.who, 'Mona');
      expect(find.byType(AgreedScreen), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(c.read(meetingsProvider), isEmpty);
      await tester.tap(find.text('Undo'));
      await settle(tester);
      expect(c.read(meetingsProvider), hasLength(1));
      await close(tester);
    });

    testWidgets('a relative is dressed before being added', (tester) async {
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: RelativesPanel())), morning);
      await tester.tap(find.textContaining('+ '));
      await settle(tester);
      await tester.enterText(find.byType(TextField), 'Grandma');
      await tester.tap(find.text('Change how they look'));
      await settle(tester);
      await tester.tap(find.text('Child'));
      await settle(tester);
      await tester.tap(find.text('Looks good'));
      await settle(tester);
      await tester.ensureVisible(find.text('Save'));
      await tester.tap(find.text('Save'));
      await settle(tester);
      expect(lookOf(c.read(relativesProvider).people.single).age, CoachAge.kid);
      expect(find.text('Grandma'), findsOneWidget);
      await close(tester);
    });

    testWidgets('dressing the coach is kept', (tester) async {
      final c = await open(tester, const CoachLookScreen(), morning);
      await tester.scrollUntilVisible(find.text('Short'), 100, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Short'));
      await tester.pump();
      await tester.tap(find.text('Short'));
      await tester.tap(find.text('Clothes'));
      await tester.pump();
      await tester.ensureVisible(find.text('Moroccan'));
      await tester.pump();
      await tester.tap(find.text('Moroccan'));
      await tester.pump();
      await tester.scrollUntilVisible(find.text('Glasses'), 100, scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text('Glasses'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 2));
      await tester.tap(find.text('Glasses'));
      await tester.pump();
      expect(c.read(coachLookProvider), const CoachLook(person: 2, height: -1, glasses: true));
      expect(CoachLook.decode(Hive.box('settings').get('coachLook') as String), c.read(coachLookProvider));
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('after days away it welcomes the user back once, instead of good morning', (tester) async {
      await Hive.box('settings').put('lastOpened', now.subtract(const Duration(days: 4)).toIso8601String());
      await open(tester, const HomeShell(), morning);
      await settle(tester);
      expect(find.byType(WelcomeBackScreen), findsOneWidget);
      await tester.tap(find.text("Let's start"));
      await settle(tester);
      expect(find.byType(WelcomeBackScreen), findsNothing);
      expect(find.byType(MorningScreen), findsNothing);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('the coach asks, answers, and writes it in the day', (tester) async {
      final asks = opening(Visit.noon, day: now).en;
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: Column(children: [CompanionCard(), MomentsCard()]))), s.dhuhr.add(minute));
      expect(find.text(asks), findsOneWidget);
      await tester.tap(find.text('Studying'));
      await settle(tester);
      expect(find.text(pickReply(activities[1].replies, now).en), findsOneWidget);
      expect(c.read(momentsProvider).on(dayKey(now)).single.kind, 'study');
      expect(find.byType(MomentTile), findsOneWidget);
      expect(find.text('Studying'), findsOneWidget); // now a line of the day
      await tester.tap(find.text('OK'));
      await settle(tester);
      expect(find.text(asks), findsNothing);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('in the evening it asks about the main task and ticks it', (tester) async {
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: CompanionCard())), s.asr.add(minute));
      c.read(dailyEntryProvider.notifier).updateMainTask('Finish slides');
      await settle(tester);
      expect(find.textContaining('Finish slides'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(c.read(dailyEntryProvider).mainTaskCompleted, isTrue);
      expect(find.text(taskAnswers.first.replies.first.en), findsOneWidget);
      await close(tester);
    });

    testWidgets('a hard day is met with an offer to talk; "not now" is respected', (tester) async {
      const card = Scaffold(body: SingleChildScrollView(child: CompanionCard()));
      final c = await open(tester, card, s.isha.add(minute));
      await tester.tap(find.byType(AnswerChip).last);
      await settle(tester);
      expect(find.text('Let’s talk'), findsOneWidget);
      expect(c.read(heartProvider).moodsOn(dayKey(now))['night'], adultMoods.last.emoji);
      await close(tester);

      await Hive.box('settings').clear();
      await Hive.box('settings').put('companionMet', true);
      await open(tester, card, s.isha.add(minute));
      await tester.tap(find.text('Not now'));
      await settle(tester);
      expect(find.byType(AnswerChip), findsNothing);
      await close(tester);
    });

    testWidgets('it asks for the name once, uses it, and offers to talk through the day', (tester) async {
      const card = Scaffold(body: SingleChildScrollView(child: CompanionCard()));
      await Hive.box('settings').put('companionMet', false);
      final c = await open(tester, card, s.dhuhr.add(minute));
      expect(find.byType(NameField), findsOneWidget);
      expect(find.byType(AnswerChip), findsNothing);
      await tester.enterText(find.byType(TextField), ' Marwan ');
      await tester.tap(find.byTooltip('Save'));
      await settle(tester);
      expect(find.textContaining('Lovely to meet you, Marwan'), findsOneWidget);
      await tester.tap(find.text('Yes, talk to me'));
      await settle(tester);
      expect(c.read(remindersProvider).companion, isTrue);
      expect(find.text(opening(Visit.noon, day: now, name: 'Marwan').en), findsOneWidget);
      await close(tester);

      await open(tester, card, s.dhuhr.add(minute));
      expect(find.byType(NameField), findsNothing);
      await close(tester);
    });

    testWidgets('left alone, the whole Today page stops drawing', (tester) async {
      await open(tester, const HomeShell(), s.dhuhr.add(minute));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(tester.binding.hasScheduledFrame, isFalse);
      await close(tester);
    });

    testWidgets('passing on the name is respected', (tester) async {
      await Hive.box('settings').put('companionMet', false);
      await open(tester, const Scaffold(body: SingleChildScrollView(child: CompanionCard())), s.dhuhr.add(minute));
      await tester.tap(find.text('No need for a name'));
      await settle(tester);
      expect(find.byType(NameField), findsNothing);
      expect(find.byType(AnswerChip), findsWidgets);
      await close(tester);
    });

    testWidgets('a woman is spoken to as a woman', (tester) async {
      await Hive.box('settings').putAll({'userRole': UserRole.adultFemale.index, 'companionName': 'سارة', 'locale': 'ar'});
      await open(tester, const Scaffold(body: SingleChildScrollView(child: CompanionCard())), s.asr.add(minute), lang: 'ar');
      expect(find.text(opening(Visit.evening, day: now, name: 'سارة').of('ar', her: true)), findsOneWidget);
      await close(tester);
    });

    testWidgets('a tapped message opens the talk, and "less" turns it down until it is quiet', (tester) async {
      await Hive.box('settings').put('remindCompanion', true);
      final c = await open(tester, const HomeShell(), s.dhuhr.add(minute));
      c.read(visitsProvider.notifier).close(Visit.noon, now);
      await settle(tester);
      expect(find.byType(CompanionCard), findsNothing); // the day opens on the room
      expect(find.byType(AnswerChip), findsNothing);
      NotificationService.opened.value = 'talk';
      await settle(tester);
      expect(find.byType(AnswerChip), findsWidgets);
      expect(tester.getRect(find.byType(CompanionCard)).top, lessThan(500)); // scrolled into view

      NotificationService.opened.value = NotificationService.less;
      await settle(tester);
      expect(c.read(remindersProvider).talk, TalkLevel.little);
      expect(c.read(remindersProvider).companion, isTrue);
      NotificationService.opened.value = NotificationService.less;
      await settle(tester);
      expect(c.read(remindersProvider).companion, isFalse);
      await close(tester);
    });

    testWidgets('a lantern of the floating coach opens its door of calm, also before good morning', (tester) async {
      for (final at in [morning, s.dhuhr.add(minute)]) {
        for (final door in ResetDoor.values.take(4)) {
          await open(tester, const HomeShell(), at);
          NotificationService.opened.value = 'ease:${door.name}';
          await settle(tester);
          expect(find.byType(MorningScreen), findsNothing);
          expect(find.byType(CalmScreen), door == ResetDoor.anger ? findsOneWidget : findsNothing);
          expect(find.byWidgetPredicate((w) => w is ResetScreen && w.door == door), door == ResetDoor.anger ? findsNothing : findsOneWidget);
          expect(tester.takeException(), isNull);
          await close(tester);
        }
      }
    });

    testWidgets('a photo of the day stays on the phone, shows, and goes when deleted', (tester) async {
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: MomentsCard())), s.dhuhr);
      await tester.tap(find.textContaining('Photo'));
      await settle(tester);
      await tester.tap(find.text('Take a photo'));
      await settle(tester);
      expect(photos.kept.length, 1);
      final m = c.read(momentsProvider).on(dayKey(now)).single;
      expect(jsonEncode(m.toJson()).length, lessThan(200)); // only its name goes online
      expect(find.byType(KeptPhoto), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byTooltip('Delete'));
      await settle(tester);
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(photos.kept, isEmpty);
      expect(c.read(momentsProvider).on(dayKey(now)), isEmpty);
      await close(tester);
    });

    testWidgets('a receipt is kept with its expense', (tester) async {
      final c = await open(
        tester,
        Scaffold(body: Consumer(builder: (context, ref, _) => TextButton(onPressed: () => showExpenseSheet(context, ref), child: const Text('open')))),
        s.dhuhr,
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, '45');
      await tester.tap(find.text('Photo of the receipt'));
      await settle(tester);
      await tester.tap(find.text('Take a photo'));
      await settle(tester);
      final add = find.byType(FilledButton).last;
      await tester.ensureVisible(add);
      await tester.pump();
      await tester.tap(add);
      await settle(tester);
      final id = c.read(expensesProvider).items.single.id;
      expect(photos.kept.keys.single, endsWith(receiptName(id)));
      await close(tester);
    });

    testWidgets('adhkar: tapping counts, ticks the day at the end, and picks up where it stopped', (tester) async {
      final c = await open(tester, const AdhkarScreen(AdhkarTime.morning), morning);
      final list = adhkarFor(AdhkarTime.morning);
      Future<void> say(int times) async {
        for (var i = 0; i < times; i++) {
          await tester.tapAt(tester.getCenter(find.byType(PageView)));
          await tester.pump(const Duration(milliseconds: 20));
        }
        await settle(tester);
      }

      await say(list[0].times);
      await close(tester);
      final again = await open(tester, const AdhkarScreen(AdhkarTime.morning), morning);
      expect(find.text('1 / ${list.length}'), findsOneWidget);
      for (final d in list.skip(1)) {
        await say(d.times);
      }
      expect(again.read(dailyEntryProvider).azkar['morning'], isTrue);
      expect(find.text('May Allah accept from you'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(c, isNotNull);
      await close(tester);
    });
  });

  group('back after a while', () {
    test('counts calendar days, not hours', () {
      expect(daysAway(DateTime(2026, 12, 20, 23, 50), DateTime(2026, 12, 21, 0, 10)), 1);
      expect(daysAway(DateTime(2026, 12, 20, 8), DateTime(2026, 12, 23, 6)), awayDays);
    });

    test('speaks to a man or a woman, by name or without', () {
      expect(welcomeBack.named('مروان').of('ar'), 'وحشتني يا مروان');
      expect(welcomeBack.named('سارة').of('ar', her: true), 'وحشتيني يا سارة');
      expect(welcomeBack.named('').of('ar'), 'وحشتني');
    });
  });

  group('the coach\'s look', () {
    test('is kept as it was chosen', () {
      const look = CoachLook(person: 4, skin: 0, clothes: 3, head: 2, headColor: 5, hair: 3, height: 1, build: -1,
          age: CoachAge.elder, beard: CoachBeard.long, glasses: true);
      expect(CoachLook.decode(look.encode()), look);
    });

    test('falls back to the usual one when what was saved makes no sense', () {
      expect(CoachLook.decode(''), const CoachLook());
      expect(CoachLook.decode('x,1,2'), const CoachLook());
      expect(CoachLook.decode('99,9,99,-7,9,9,5,-5,9,9,0'),
          const CoachLook(person: CoachLook.people - 1, head: 5, headColor: 7, skin: 5, hair: 5, height: 1, build: -1, age: CoachAge.elder, beard: CoachBeard.long));
    });
  });
}
