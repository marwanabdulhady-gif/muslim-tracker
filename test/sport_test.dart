import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/cities.dart' show cityById;
import 'package:muslim_leader/data/docs/fitness.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/data/sport_moves.dart';
import 'package:muslim_leader/data/sport_plans.dart';
import 'package:muslim_leader/data/training_plans.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/companion.dart' show Say;
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/sport_day.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/session_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/fitness/sport_panel.dart';
import 'package:muslim_leader/widgets/journal/sketch.dart' show OnPage;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide UserAttributes;

import 'helpers/test_helper.dart';

final sat = DateTime(2026, 12, 26, 17), sun = DateTime(2026, 12, 27, 17), mon = DateTime(2026, 12, 28, 17), tue = DateTime(2026, 12, 29, 17);
FitnessDoc on(String plan, DateTime from, {List<int> done = const [], Map<String, DoneWorkout> sessions = const {}, Map<String, bool> passed = const {}}) => FitnessDoc(
    plan: ActivePlan(planId: plan, start: from, done: done),
    sessions: sessions,
    passed: passed,
    workouts: {for (final e in sessions.entries) e.key: {'gym': e.value.minutes}});
List<String> ids(ReadyWorkout w) => [for (final s in w.steps) s.move];

void main() {
  final plans = {for (final p in guidedPlans) p.id: p}, gymA = plans['gym_full']!.workouts.first;

  group('the plans', () {
    test('each has as many sessions as its weeks and days, in order, and every move exists', () {
      for (final p in guidedPlans) {
        expect(p.workouts.length, p.weeks * p.days.length, reason: p.id);
        for (final w in p.workouts) {
          expect(w.lightMinutes, lessThan(w.minutes), reason: '${p.id} ${w.title.en}');
          for (final s in [...w.steps, ...w.light, ...warmUp, ...stretching, ...salahMoves.values]) {
            expect(sportMoves, contains(s.move));
            expect(s.reps + s.secs + s.mins + (s.as == null ? 0 : 1), greaterThan(0), reason: '${p.id} ${s.move}');
          }
        }
      }
      for (final m in sportMoves.values) {
        for (final id in [m.lighter, ...m.instead.values]) {
          if (id != null && id.isNotEmpty) expect(sportMoves, contains(id));
        }
      }
    });

    test('walking and running never jump by more than a third in a week', () {
      for (final id in ['walk_start', 'run_start']) {
        final p = plans[id]!, longest = [for (var w = 0; w < p.weeks; w++) p.workouts.skip(w * p.days.length).take(p.days.length).map((x) => x.minutes).reduce((a, b) => a > b ? a : b)];
        for (var i = 1; i < longest.length; i++) {
          expect(longest[i], lessThanOrEqualTo(longest[i - 1] * 1.34), reason: '$id week ${i + 1}');
        }
      }
      final run = plans['run_start']!.days;
      expect([for (var i = 1; i < run.length; i++) run[i] - run[i - 1]].every((d) => d != 1 || run.contains(7)), isTrue);
    });

    test('whoever is on an older plan keeps it, but it is no longer offered', () {
      expect(planById('walk21'), isNotNull);
      expect(offeredPlans(null).map((p) => p.id), isNot(contains('walk21')));
      expect(offeredPlans('walk21').map((p) => p.id), contains('walk21'));
      expect(offeredPlans(null).map((p) => p.id), containsAll(['stretch14', 'strength30', ...plans.keys]));
    });

    test('nobody is told their weight, and no one is told they failed', () {
      final all = [for (final p in guidedPlans) ...[p.note?.ar, p.desc['ar']], for (final m in sportMoves.values) ...[m.how.ar, m.name.ar]].nonNulls.join(' ');
      for (final word in ['90', 'فشل', 'ناقص', 'كسرت']) {
        expect(all, isNot(contains(word)));
      }
    });
  });

  group('today', () {
    test('a sore part never meets what strains it, in any plan', () {
      const strains = {
        Sore.back: {'rdl', 'squat', 'gobletSquat', 'backExtension', 'oneArmRow'},
        Sore.knee: {'jog', 'stairs', 'hill', 'lunge', 'lungeHeld', 'walkingLunge', 'splitSquat', 'squat', 'gobletSquat', 'stepUp', 'chairSquat'},
        Sore.shoulder: {'shoulderPress', 'arnoldPress', 'lateralRaise', 'pushUp', 'benchPress', 'inclinePress', 'pullUp', 'pulldown'},
      };
      for (final sore in [{Sore.back}, {Sore.knee}, {Sore.shoulder}, Sore.values.toSet()]) {
        for (final p in guidedPlans) {
          for (final w in p.workouts) {
            for (final mood in const [SportMood(), SportMood(light: true), SportMood(minutes: 20)]) {
              final moves = ids(readyFor(w, mood, sore: sore));
              expect(moves, isNotEmpty, reason: '${p.id} $sore');
              for (final s in sore) {
                expect(moves.toSet().intersection(strains[s]!), isEmpty, reason: '${p.id} ${w.title.en} $s');
              }
            }
          }
        }
        for (final m in sportMoves.keys) {
          final light = easier(SportStep(m, reps: 1), sore);
          if (light != null) expect([for (final s in sore) ...strains[s]!], isNot(contains(light.move)));
        }
      }
    });

    test('sleep and time change the session, and a choice by hand comes first', () {
      expect(readyFor(gymA, const SportMood(slept: Slept.well)).minutes, 45);
      final short = readyFor(gymA, const SportMood(slept: Slept.short));
      expect(short.steps.every((s) => s.sets <= 2), isTrue);
      expect(short.steps.length, gymA.steps.length);
      expect(readyFor(gymA, const SportMood(slept: Slept.badly)).light, isTrue);
      expect(readyFor(gymA, const SportMood(slept: Slept.badly, light: false)).light, isFalse);
      final forty = readyFor(gymA, const SportMood(minutes: 40));
      expect(ids(forty), isNot(contains('hill')));
      expect(forty.steps.every((s) => s.rest <= 60), isTrue);
      final twenty = readyFor(gymA, const SportMood(minutes: 20));
      expect((twenty.steps.length, twenty.quick, twenty.minutes), (3, true, 20));
      expect(readyFor(gymA, const SportMood(minutes: 10)).light, isTrue);
      expect(readyFor(gymA, const SportMood(), easyWeek: true).light, isTrue);
      expect(readyFor(gymA, const SportMood(), fasting: true).steps.every((s) => s.sets <= 2), isTrue);
      final walk = plans['walk_start']!.workouts[25]; // week 6
      expect(readyFor(walk, const SportMood(minutes: 20)).minutes, lessThanOrEqualTo(20));
    });

    test('a plan falls on its days, in order, and one missed is simply next', () {
      final doc = on('gym_full', sat);
      expect(planDayOf(doc, sat)!.workout.title.en, 'Gym A');
      expect(planDayOf(doc, sun)!.planned, isFalse);
      expect(planDayOf(doc, mon)!.workout.title.en, 'Gym A');
      final after = on('gym_full', sat, done: [0], sessions: {dayKey(sat): const DoneWorkout(0, 45)});
      expect(planDayOf(after, sat)!.done, isNotNull);
      expect(planDayOf(after, mon)!.workout.title.en, 'Gym B');
      expect(planDayOf(on('gym_full', sat, done: [for (var i = 0; i < 12; i++) i]), mon)!.over, isTrue);
    });

    test('the mixed week goes by the day of the week', () {
      final doc = on('mixed_week', sun);
      expect(planDayOf(doc, sun)!.workout.title.en, 'A move after each prayer');
      expect(planDayOf(doc, DateTime(2027, 1, 1, 10))!.workout.title.en, contains('Long walk'));
      expect(planDayOf(doc, DateTime(2027, 1, 2, 10))!.week, 2);
      expect(planDayOf(doc, DateTime(2027, 6, 1))!.over, isTrue);
    });

    test('a passed session is offered a walk, once, and never on days of rest', () {
      final doc = on('gym_full', sat);
      final p = passedSession(doc, DateUtils.dateOnly(sun))!;
      expect((p.title.en, p.makingUp, p.makeUpOn), ('Gym A', null, DateUtils.dateOnly(sun)));
      expect(passedSession(doc, DateUtils.dateOnly(mon))!.makeUpOn, DateUtils.dateOnly(tue), reason: 'Monday has its own session');
      expect(passedSession(doc, DateUtils.dateOnly(sun), resting: (_) => true), isNull);
      expect(passedSession(on('gym_full', sat, passed: {dayKey(sat): false}), DateUtils.dateOnly(sun)), isNull);
      expect(passedSession(on('gym_full', sat, sessions: {dayKey(sat): const DoneWorkout(0, 25)}), DateUtils.dateOnly(sun)), isNull);
      expect(passedSession(on('gym_full', sun), DateUtils.dateOnly(sun)), isNull, reason: 'before it began');
    });

    test('three light days running offer an easier week, once', () {
      final light = {for (final d in [sat, sun, mon]) dayKey(d): const DoneWorkout(0, 25, light: true)};
      expect(needsEasierWeek(on('gym_full', sat, sessions: light), DateUtils.dateOnly(mon)), isTrue);
      expect(needsEasierWeek(on('gym_full', sat, sessions: {...light, dayKey(mon): const DoneWorkout(2, 45)}), DateUtils.dateOnly(mon)), isFalse);
      expect(needsEasierWeek(on('gym_full', sat, sessions: light).copyWith(easyUntil: dayKey(tue)), DateUtils.dateOnly(tue)), isFalse);
    });

    test('the week: half a square for a light day, a wave for a rest', () {
      final doc = on('gym_full', sat, sessions: {dayKey(sat): const DoneWorkout(0, 25, light: true)});
      final w = weekOf(doc, mon);
      expect((w[0].sport, w[0].light, w[1].rest, w[2].rest), ('gym', true, true, false));
      expect(w.first.day.weekday, DateTime.saturday);
      expect(minutesInWeek(doc, mon), 25);
    });
  });

  group('on the page', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
      await openTestBoxes();
    });
    setUp(() async {
      for (final b in ['settings', 'user_docs']) {
        await Hive.box(b).clear();
      }
      await Hive.box<DailyEntry>('daily_entries').clear();
    });
    tearDownAll(Hive.close);

    Future<ProviderContainer> open(WidgetTester tester, {Widget child = const FitnessPanel(color: Colors.green), String lang = 'en', UserRole role = UserRole.adultMale, DateTime? at, double text = 1, double width = 340, void Function(ProviderContainer c)? first}) async {
      tester.view.physicalSize = Size(width + 20, 2600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Hive.box('settings').put('userRole', role.index);
      final c = ProviderContainer(overrides: [...clockAt(at ?? sat), currentDateProvider.overrideWith((ref) => at ?? sat)]);
      addTearDown(c.dispose);
      first?.call(c);
      await tester.pumpWidget(UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text), disableAnimations: true), child: child!),
          home: Scaffold(body: SingleChildScrollView(child: SizedBox(width: width, child: OnPage(child: child)))),
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
      return c;
    }

    Future<void> tap(WidgetTester tester, String words) async {
      await tester.ensureVisible(find.text(words).first);
      await tester.pump();
      await tester.tap(find.text(words).first);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    testWidgets('one question leads to a first plan, and the plan to its session', (tester) async {
      final c = await open(tester);
      await tap(tester, 'Losing weight');
      await tap(tester, 'Start');
      expect(c.read(fitnessProvider).plan!.planId, 'walk_start');
      expect(find.textContaining('Today: Walk 20 min'), findsOneWidget);
      expect(find.textContaining('%'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a session done set by set is written down, with its minutes', (tester) async {
      final c = await open(tester, first: (c) => c.read(fitnessProvider.notifier).startPlan('gym_full', from: sat));
      await tap(tester, 'Let us start');
      expect(find.byType(SessionScreen), findsOneWidget);
      await tap(tester, 'I am warm already');
      expect(find.text('Goblet squat'), findsOneWidget);
      await tap(tester, 'An easier one');
      expect(find.text('Leg press'), findsOneWidget);
      await tap(tester, 'Done');
      expect(find.text('Rest'), findsOneWidget);
      await tap(tester, 'Ready, go on');
      await tap(tester, 'Something hurts');
      expect(find.textContaining('call an ambulance'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(seconds: 1));
      await tap(tester, 'Enough for now');
      await tap(tester, 'Working, the muscle was warm');
      await tap(tester, 'Write it down');
      final done = c.read(fitnessProvider).sessions[dayKey(sat)]!;
      expect((done.index, done.light, done.effort), (0, true, 2), reason: 'most of it was left, so it was a light one');
      expect(c.read(dailyEntryProvider).fitnessDuration, done.minutes);
      expect(c.read(fitnessProvider).plan!.next, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    });

    testWidgets('a circuit goes round by round, with a rest after each', (tester) async {
      await open(tester, first: (c) => c.read(fitnessProvider.notifier).startPlan('home_body', from: sat));
      await tap(tester, 'Let us start');
      await tap(tester, 'I am warm already');
      for (final m in ['Chair squat', 'Push-up', 'Glute bridge', 'Towel row at a door', 'Reverse lunge', 'Bird dog']) {
        expect(find.text(m), findsOneWidget);
        await tap(tester, 'Done');
        expect(find.text('Rest'), findsNothing);
      }
      expect(find.text('Plank'), findsOneWidget);
      expect(find.text('Start the count'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    });

    testWidgets('leaving before anything was done writes nothing', (tester) async {
      final c = await open(tester, first: (c) => c.read(fitnessProvider.notifier).startPlan('gym_full', from: sat));
      await tap(tester, 'Let us start');
      await tap(tester, 'Enough for now');
      expect(find.byType(SessionScreen), findsNothing);
      expect(c.read(fitnessProvider).sessions, isEmpty);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    });

    testWidgets('being ill makes it a rest, and nothing says why', (tester) async {
      final c = await open(tester, first: (c) => c.read(fitnessProvider.notifier).startPlan('gym_full', from: sat));
      await tap(tester, 'I am ill');
      expect(find.bySemanticsLabel('Today is for resting, and that is part of the plan.'), findsOneWidget);
      expect('${c.read(fitnessProvider.notifier).encode(c.read(fitnessProvider))}', isNot(contains('ill')));
      expect(c.read(floatingMoveProvider), isNull);
      await tap(tester, 'I feel better');
      expect(c.read(fitnessProvider).rests, isEmpty);
    });

    testWidgets('after a prayer: a small move, for whoever asked for it', (tester) async {
      // twenty minutes into asr where the phone is, whatever its clock's zone (13:00 was asr only on a UTC clock)
      final asr = PrayerSchedule.of(cityById(null), DateTime(2026, 12, 26)).asr.toLocal().add(const Duration(minutes: 20));
      final c = await open(tester, at: asr, first: (c) => c.read(fitnessProvider.notifier).setAfterPrayers(true));
      expect(c.read(afterPrayerMoveProvider), isNull, reason: 'the prayer comes first');
      final prayer = c.read(dailyEntryProvider.notifier);
      prayer.updatePrayer('asr', PrayerDetails(fard: true));
      await tester.pump();
      expect(c.read(afterPrayerMoveProvider)?.step.move, 'bridge');
      expect(c.read(floatingMoveProvider)?.minutes, 2);
      await tap(tester, 'Done');
      expect(c.read(afterPrayerMoveProvider), isNull);
      expect(c.read(fitnessProvider).minutesOn(dayKey(sat)), 2);
    });

    testWidgets('sore parts stay on the phone', (tester) async {
      final c = await open(tester, first: (c) => c.read(fitnessProvider.notifier).startPlan('gym_full', from: sat));
      await tap(tester, 'My back');
      expect(c.read(soreProvider), {Sore.back});
      expect(ids(c.read(sportTodayProvider).ready!), isNot(contains('rdl')));
      expect('${c.read(fitnessProvider.notifier).encode(c.read(fitnessProvider))}', isNot(contains('back')));
    });

    test('what is kept comes back the same', () {
      final n = FitnessNotifier()
        ..startPlan('gym_full', from: sat)
        ..finishWorkout(dayKey(sat), const DoneWorkout(0, 45, effort: 2), 'gym', total: 12)
        ..setRest(dayKey(sun), true)
        ..answerPassed(dayKey(mon), makeUp: true)
        ..ease(dayKey(tue), null)
        ..setAfterPrayers(true)
        ..addSport('Padel', '🎾', usual: 90, least: 20);
      final back = n.decode(n.encode(n.state));
      expect(n.encode(back).toString(), n.encode(n.state).toString());
      expect((back.sessions.values.single.effort, back.customSports.single.usual), (2, 90));
      expect(n.finishWorkout(dayKey(sat), const DoneWorkout(1, 45), 'gym', total: 12), isFalse);
      expect(n.state.minutesOn(dayKey(sat)), 45, reason: 'once a day');
    });

    for (final role in [UserRole.adultMale, UserRole.adultFemale]) {
      testWidgets('it fits a small phone with large letters, in Arabic, $role', (tester) async {
        for (final plan in [null, 'gym_full', 'mixed_week', 'swim_start', 'home_body']) {
          await open(tester, lang: 'ar', role: role, text: 1.6, width: 300, first: (c) {
            Hive.box('settings').put('locale', 'ar');
            if (plan != null) c.read(fitnessProvider.notifier).startPlan(plan, from: DateTime(2026, 12, 23));
          });
          expect(tester.takeException(), isNull, reason: '$plan');
          await tester.pumpWidget(const SizedBox());
        }
        await open(tester, child: const SportGlance(), lang: 'ar', role: role, text: 1.6, width: 300);
        expect(tester.takeException(), isNull);
      });
    }

    test('a woman is spoken to as one', () {
      for (final Say s in [for (final p in guidedPlans) p.note!, for (final m in sportMoves.values) ...[m.how, m.name]]) {
        final her = s.of('ar', her: true);
        for (final word in ['انت ', 'ابدأ ', 'سيب ', 'زوّد ']) {
          expect(her.contains(word), isFalse, reason: her);
        }
      }
    });
  });
}
