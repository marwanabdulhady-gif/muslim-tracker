import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/screens/room_home.dart' show roomPageProvider;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/insights.dart';
import 'package:muslim_leader/logic/next_step.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ai/ai_widgets.dart';
import 'package:muslim_leader/widgets/ai/coach_orb.dart';
import 'package:muslim_leader/widgets/ai/next_step_card.dart';
import 'package:muslim_leader/widgets/ai/quick_actions.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  final day = DateTime(2026, 12, 21);
  final schedule = PrayerSchedule.of(cityById(null), day);
  final blank = DailyEntry.createDefault('2026-12-21_adultMale_guest');
  final afterFajr = schedule.fajr.add(const Duration(minutes: 30));
  final afterAsr = schedule.asr.add(const Duration(minutes: 5));
  final afterIsha = schedule.isha.add(const Duration(minutes: 5));

  List<NextStep> at(DateTime now, {DailyEntry? today, UserRole role = UserRole.adultMale, Set<String>? habits, List<Insight> insights = const []}) =>
      findNextSteps(today: today ?? blank, role: role, schedule: schedule, now: now, habits: habits, insights: insights);
  List<String> ids(List<NextStep> steps) => [for (final s in steps) s.id];

  group('what comes next', () {
    test('follows the day: morning azkar, then evening azkar, then the reflection', () {
      expect(ids(at(afterFajr)).take(2), ['azkar_am', 'task_set']);
      expect(ids(at(afterAsr)).first, 'azkar_pm');
      final evening = blank.copyWith(azkar: {'morning': true, 'evening': true});
      expect(ids(at(afterIsha, today: evening)).first, 'reflection');
    });

    test('offers the sleep azkar at bedtime, until they are said', () {
      final late = schedule.bedtime.add(const Duration(minutes: 5));
      expect(ids(at(afterIsha)), isNot(contains('azkar_sleep')));
      expect(ids(at(late)), contains('azkar_sleep'));
      expect(ids(at(late, today: blank.copyWith(azkar: {'sleep': true}))), isNot(contains('azkar_sleep')));
      expect(late.day, schedule.day.day);
    });

    test('drops what is done and asks about an unfinished task', () {
      final busy = blank.copyWith(mainTask: 'Slides', quranRead: true, waterIntake: 8, azkar: {'morning': true, 'evening': true});
      expect(ids(at(afterFajr, today: busy)), isEmpty);
      final asked = at(afterAsr, today: busy).single;
      expect(asked.id, 'task_done');
      expect(asked.args['t'], 'Slides');
      expect(at(afterAsr, today: busy.copyWith(mainTaskCompleted: true)), isEmpty);
    });

    test('never suggests an area the user does not track', () {
      expect(ids(at(afterIsha, habits: {Habit.prayer})), ['reflection']);
    });

    test('water only speaks up when well behind pace', () {
      expect(waterPace(DateTime(2026, 12, 21, 8)), 0);
      expect(waterPace(DateTime(2026, 12, 21, 22)), 8);
      final at4pm = DateTime(2026, 12, 21, 16);
      expect(waterPace(at4pm), 4);
      expect(ids(at(at4pm, today: blank.copyWith(waterIntake: 3))), isNot(contains('water')));
      expect(ids(at(at4pm, today: blank.copyWith(waterIntake: 2))), contains('water'));
    });

    test('children are asked about the prayer; adults have the prayer note', () {
      expect(ids(at(afterAsr, role: UserRole.child)).first, 'prayer_asr');
      expect(ids(at(afterAsr)).any((id) => id.startsWith('prayer_')), isFalse);
    });

    test('a Quran insight replaces the plain Quran step, and goes once it is read', () {
      const gap = Insight('quran', '📖', 'insQuranGap', {'n': 3}, priority: 4);
      expect(ids(at(afterAsr, insights: [gap])).where((id) => id.contains('quran')), ['ins_quran']);
      expect(ids(at(afterAsr, today: blank.copyWith(quranRead: true), insights: [gap])), isNot(contains('ins_quran')));
    });

    test('every sentence and button is written in both languages', () {
      final all = [
        for (final now in [afterFajr, afterAsr, afterIsha])
          for (final role in UserRole.values) ...at(now, role: role, today: role == UserRole.adultFemale ? blank.copyWith(mainTask: 'x') : blank),
      ];
      expect(ids(all).toSet(), containsAll(['azkar_am', 'azkar_pm', 'quran', 'task_set', 'task_done', 'water', 'reflection']));
      for (final lang in ['ar', 'en']) {
        final l10n = AppLocalizations(Locale(lang));
        for (final s in all) {
          expect(stepText(l10n, s), isNot(anyOf(contains('{'), startsWith('ns'))), reason: '$lang ${s.id}');
          expect(l10n.get(s.action!.label), isNot(s.action!.label), reason: '$lang ${s.id} button');
        }
      }
    });
  });

  group('in the app', () {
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
      await Hive.box<DailyEntry>('daily_entries').clear();
      Hive.box('settings').putAll({'onboarded': true, 'newsSeen': 99});
      PaperSounds.played = 0;
    });
    tearDownAll(Hive.close);

    const water = NextStep('water', '💧', 'nsWater', args: {'n': 2}, action: CoachAction(StepAction.addWater, 'nsAddCup', ''));
    const relative = NextStep('ins_x', '📞', 'insMoodSport', isInsight: true);
    final steps = StateProvider<List<NextStep>>((ref) => [water, relative]);

    Future<ProviderContainer> open(WidgetTester tester, Widget home, {bool live = false}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.7;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...clockAt(DateUtils.dateOnly(DateTime.now()).add(const Duration(hours: 13))),
          if (!live) nextStepsProvider.overrideWith((ref) => ref.watch(steps)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          navigatorObservers: [paperRoutes],
          builder: (context, child) => WritingSounds(child: child!),
          home: home,
        ),
      ));
      await tester.pump(const Duration(seconds: 2));
      return ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    }

    test('while a woman rests, prayer and Quran are left alone and the rest stays', () async {
      final box = Hive.box('settings');
      List<String> steps(UserRole role) {
        box.put('userRole', role.index);
        final c = ProviderContainer(overrides: clockAt(afterIsha));
        addTearDown(c.dispose);
        return [for (final s in c.read(nextStepsProvider)) s.id];
      }

      expect(steps(UserRole.adultFemale), contains('quran'));
      await box.put('rukhsahActive', true);
      expect(steps(UserRole.adultFemale), allOf(isNot(contains('quran')), contains('azkar_pm')));
      expect(steps(UserRole.adultMale), contains('quran'), reason: 'only women have the switch');
    });

    testWidgets('the note records with one tap, and undo takes it back', (tester) async {
      final c = await open(tester, const Scaffold(body: NextStepCard()));
      expect(find.textContaining('2 of 8 glasses'), findsOneWidget);
      await tester.tap(find.text('Had a glass'));
      await tester.pump(const Duration(seconds: 1));
      expect(c.read(dailyEntryProvider).waterIntake, 1);
      await tester.pump(const Duration(seconds: 1)); // the snack bar slides up
      await tester.tap(find.text('Undo'));
      await tester.pump(const Duration(seconds: 1));
      expect(c.read(dailyEntryProvider).waterIntake, 0);
      await close(tester);
    });

    testWidgets('"not now" rests a step for two hours and an insight for the day', (tester) async {
      final c = await open(tester, const Scaffold(body: NextStepCard()));
      final now = DateTime.now();
      await tester.tap(find.text('Not now'));
      c.read(stepSnoozeProvider.notifier).snooze(relative, now);
      final snoozed = StepSnoozeNotifier().state; // as after a restart
      expect(snoozed['water']!.difference(now).inMinutes, inInclusiveRange(119, 121));
      expect(snoozed['ins_x'], DateUtils.dateOnly(now).add(const Duration(days: 1)));
      await close(tester);
    });

    testWidgets('the coach is at hand on every tab and speaks up when the next step changes', (tester) async {
      final c = await open(tester, const HomeShell());
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500)); // the cover turns
      }
      // it opens on the room; the day's page has the coach at hand
      c.read(roomPageProvider.notifier).state = 'book';
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      // on Today the coach says it in its room
      c.read(steps.notifier).state = [relative];
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CoachBubble), findsNothing);

      expect(find.bySemanticsLabel('Coach'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('My stats'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CoachOrb), findsOneWidget);
      c.read(steps.notifier).state = [water];
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CoachBubble), findsOneWidget);
      await tester.pump(const Duration(seconds: 10)); // leaves by itself
      await tester.pump();
      expect(find.byType(CoachBubble), findsNothing);

      await tester.tap(find.byType(CoachOrb));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(CoachScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('typing scratches, passwords stay quiet, and a plain tap rustles once', (tester) async {
      final note = TextEditingController(), secret = TextEditingController();
      await open(
        tester,
        Scaffold(body: Column(children: [TextField(controller: note), TextField(controller: secret, obscureText: true)])),
      );
      await tester.enterText(find.byType(TextField).first, 'a');
      expect(PaperSounds.played, 1);
      await tester.enterText(find.byType(TextField).last, 'secret');
      expect(PaperSounds.played, 1);
      PaperSounds.tap(() {});
      expect(PaperSounds.played, 2);
      PaperSounds.tap(() => PaperSounds.play(PaperSound.check));
      expect(PaperSounds.played, 3);
      await close(tester);
    });

    testWidgets('holding the coach offers quick actions, and an urge passes in ninety seconds', (tester) async {
      await open(tester, const Scaffold(body: Center(child: CoachOrb())));
      Future<void> hold() async {
        await tester.longPress(find.byType(CoachOrb));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 600));
      }

      await hold();
      final cups = Hive.box<DailyEntry>('daily_entries').values.firstOrNull?.waterIntake ?? 0;
      await tester.tap(find.textContaining('+1'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(Hive.box<DailyEntry>('daily_entries').values.first.waterIntake, cups + 1);

      await hold();
      await tester.tap(find.text('Ride the urge'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(UrgeTimer), findsOneWidget);
      await tester.pump(const Duration(seconds: 90));
      await tester.pump();
      expect(find.text('0:00'), findsOneWidget);
      await tester.tap(find.text('It passed'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.byType(UrgeTimer), findsNothing);
    });
  });
}
