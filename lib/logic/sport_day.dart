import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/fitness.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/sport_moves.dart';
import '../data/sport_plans.dart';
import '../data/training_plans.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart' show cityProvider;
import 'ambience.dart';
import 'companion.dart' show Say;
import 'floating_move.dart';
import 'period_summary.dart' show weekStart;
import 'prayer_schedule.dart';

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);
DateTime _after(DateTime day, int days) => DateTime(day.year, day.month, day.day + days);
int _between(DateTime a, DateTime b) => (DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inHours / 24).round();

// ------------------------------------------------------------ what was said

/// "How was your sleep?", before a session.
enum Slept { well, short, badly, ill }

/// What the user said about today, before moving. It stays on the phone.
class SportMood {
  final Slept? slept;
  final int? minutes; // how long they have
  final bool? light; // chosen by hand, over everything else
  const SportMood({this.slept, this.minutes, this.light});

  SportMood copyWith({Slept? slept, int? minutes, bool? light}) => SportMood(slept: slept ?? this.slept, minutes: minutes ?? this.minutes, light: light ?? this.light);
}

/// Today's answers, forgotten tomorrow.
final sportMoodProvider = StateNotifierProvider<SportMoodNotifier, SportMood>((ref) => SportMoodNotifier(dayKey(ref.watch(currentDateProvider))));

class SportMoodNotifier extends StateNotifier<SportMood> {
  static const key = 'sportToday';
  final String day;
  SportMoodNotifier(this.day) : super(_read(day));

  static SportMood _read(String day) {
    final j = Hive.box('settings').get(key);
    if (j is! Map || j['day'] != day) return const SportMood();
    return SportMood(slept: Slept.values.asNameMap()[j['slept']], minutes: j['minutes'] as int?, light: j['light'] as bool?);
  }

  void _set(SportMood m) {
    state = m;
    Hive.box('settings').put(key, {'day': day, 'slept': m.slept?.name, 'minutes': m.minutes, 'light': m.light});
  }

  void slept(Slept s) => _set(SportMood(slept: s, minutes: state.minutes));
  void has(int minutes) => _set(SportMood(slept: state.slept, minutes: state.minutes == minutes ? null : minutes));
  void light(bool on) => _set(state.copyWith(light: on));
}

/// The parts of the body to be kind to. On this phone only: neither backed up
/// nor shown to the AI.
final soreProvider = StateNotifierProvider<SoreNotifier, Set<Sore>>((ref) => SoreNotifier());

class SoreNotifier extends StateNotifier<Set<Sore>> {
  static const key = 'sportSore';
  SoreNotifier() : super({for (final s in Hive.box('settings').get(key, defaultValue: const []) as List) if (Sore.values.asNameMap()[s] case final sore?) sore});

  void toggle(Sore s) {
    state = state.contains(s) ? ({...state}..remove(s)) : {...state, s};
    Hive.box('settings').put(key, [for (final s in state) s.name]);
  }
}

// ---------------------------------------------------------- today's session

/// [step] for a body with [sore] parts; null when it's better left out.
SportStep? kindTo(SportStep step, Set<Sore> sore) {
  var move = step.move;
  for (var turns = 0; turns < 3; turns++) {
    final to = [for (final s in Sore.values) if (sore.contains(s)) sportMoves[move]!.instead[s]].nonNulls.firstOrNull;
    if (to == null) return move == step.move ? step : _as(step, move);
    if (to.isEmpty) return null;
    move = to;
  }
  return null;
}

/// The same amount of another move. "Incline 5%" means nothing on the flat.
SportStep _as(SportStep s, String move) => move == s.move
    ? s
    : SportStep(move, sets: s.sets, reps: s.reps, repsTo: s.repsTo, secs: s.secs, secsTo: s.secsTo, mins: s.mins, rest: s.rest, each: s.each && sportMoves[move]!.figure != MoveFigure.bridge, walk: s.walk);

/// The easier move in place of [step], when there is one.
SportStep? easier(SportStep step, Set<Sore> sore) {
  final to = step.what.lighter;
  return to == null ? null : kindTo(_as(step, to), sore);
}

/// A session as it will really be done.
class ReadyWorkout {
  final Say title;
  final List<SportStep> steps;
  final int minutes;
  final bool light;

  /// Three moves one after the other with little rest, for when time is short.
  final bool quick;
  const ReadyWorkout(this.title, this.steps, this.minutes, {this.light = false, this.quick = false});
}

List<SportStep> _for(List<SportStep> steps, Set<Sore> sore) {
  final had = <String>{};
  return [for (final s in steps) if (kindTo(s, sore) case final k? when had.add(k.move) || k.mins > 0 || k.what.figure == MoveFigure.swim) k];
}

/// [w] for how today is: the light version after a bad night, on an easier
/// week or in ten minutes; fewer sets after a short night or while fasting;
/// no walk at the end when there are forty minutes; three moves in twenty.
ReadyWorkout readyFor(Workout w, SportMood mood, {Set<Sore> sore = const {}, bool easyWeek = false, bool fasting = false}) {
  final time = mood.minutes ?? w.minutes;
  if (mood.light ?? (easyWeek || mood.slept == Slept.badly || mood.slept == Slept.ill || time < 20)) {
    return ReadyWorkout(w.title, _for(w.light, sore), w.lightMinutes, light: true);
  }
  final tight = mood.light == null && time < w.minutes; // less time than it takes
  if (w.going) {
    // a walk or a swim isn't cut in pieces: there is time for it, or the light one
    if (tight) {
      final calm = w.light.length == 1 && w.light.first.move == 'walk';
      return ReadyWorkout(w.title, _for([calm ? SportStep('walk', mins: time) : w.light.first], sore), calm ? time : w.lightMinutes, light: true);
    }
    return ReadyWorkout(w.title, _for(w.steps, sore), w.minutes);
  }
  var steps = w.steps;
  var minutes = w.minutes, quick = false;
  if (tight && time <= 25) {
    steps = [for (final s in steps.where((s) => !s.walk).take(3)) s.copyWith(sets: 3, rest: 30)];
    minutes = time;
    quick = true;
  } else if (tight) {
    steps = [for (final s in steps) if (!s.walk) s.copyWith(rest: s.rest > 60 ? 60 : s.rest)];
    minutes = time;
  }
  if (!quick && ((mood.slept == Slept.short && mood.light == null) || fasting)) {
    steps = [for (final s in steps) s.sets > 2 ? s.copyWith(sets: 2) : s];
    minutes = (minutes * 0.7 / 5).round() * 5;
  }
  return ReadyWorkout(w.title, _for(steps, sore), minutes, quick: quick);
}

/// What a plan has for a day.
class PlanDay {
  final TrainingPlan plan;
  final int index; // the session it is, or the next one on a day of rest
  final bool planned; // the plan falls on this day
  final DoneWorkout? done;
  final bool over; // the whole plan
  const PlanDay(this.plan, this.index, {required this.planned, this.done, this.over = false});

  Workout get workout => plan.workouts[index];
  int get week => index ~/ plan.days.length + 1;
}

PlanDay? planDayOf(FitnessDoc doc, DateTime day) {
  final active = doc.plan, plan = planById(active?.planId);
  if (active == null || plan == null || !plan.guided) return null;
  final done = doc.sessions[dayKey(day)], last = plan.workouts.length - 1, planned = plan.days.contains(day.weekday) && _between(active.start, day) >= 0;
  if (plan.byDay) {
    final i = _between(weekStart(active.start), weekStart(day)) ~/ 7 * plan.days.length + plan.days.indexOf(day.weekday);
    return PlanDay(plan, i.clamp(0, last), planned: planned, done: done, over: i > last || active.done.contains(last));
  }
  return PlanDay(plan, (done?.index ?? active.next).clamp(0, last), planned: planned, done: done, over: active.next > last);
}

/// The next day the plan falls on, after [day].
DateTime nextPlanned(TrainingPlan plan, DateTime day) => [for (var i = 1; i <= 7; i++) _after(day, i)].firstWhere((d) => plan.days.contains(d.weekday));

// ----------------------------------------------------------------- the week

/// How a day of the week is drawn: in the colour of its sport, half of it for
/// a light day, a small wave for a rest that was meant.
class WeekSquare {
  final DateTime day;
  final String? sport;
  final bool light, rest;
  const WeekSquare(this.day, {this.sport, this.light = false, this.rest = false});
}

List<WeekSquare> weekOf(FitnessDoc doc, DateTime today, {bool Function(DateTime)? resting}) => [
      for (var i = 0; i < 7; i++) _square(doc, _after(weekStart(today), i), today, resting),
    ];

WeekSquare _square(FitnessDoc doc, DateTime day, DateTime today, bool Function(DateTime)? resting) {
  final key = dayKey(day), did = doc.on(key), session = doc.sessions[key];
  if (did.isNotEmpty) {
    final top = did.entries.reduce((a, b) => a.value >= b.value ? a : b), sport = doc.sport(top.key);
    return WeekSquare(day, sport: top.key, light: session?.light ?? doc.minutesOn(key) < sport.usual);
  }
  final plan = planDayOf(doc, day);
  final off = plan != null && !plan.over && !plan.planned && !day.isBefore(_day(doc.plan!.start));
  return WeekSquare(day, rest: doc.rests.contains(key) || (resting?.call(day) ?? false) || off);
}

int minutesInWeek(FitnessDoc doc, DateTime today) => [for (var i = 0; i < 7; i++) doc.minutesOn(dayKey(_after(weekStart(today), i)))].reduce((a, b) => a + b);

/// A session whose day went by, written in the margin; never called lost.
class PassedSession {
  final DateTime day, makeUpOn;
  final Say title;
  final bool? makingUp; // null until answered
  const PassedSession(this.day, this.title, this.makeUpOn, this.makingUp);
}

/// The last one to go by in the three days before [today], with a day to walk
/// instead. Nothing when something else was done since, or she was resting.
PassedSession? passedSession(FitnessDoc doc, DateTime today, {bool Function(DateTime)? resting}) {
  final active = doc.plan, plan = planById(active?.planId);
  if (active == null || plan == null || !plan.guided) return null;
  for (var i = 1; i <= 3; i++) {
    final day = _after(today, -i), key = dayKey(day);
    if (day.isBefore(_day(active.start))) return null;
    if (doc.on(key).isNotEmpty || (resting?.call(day) ?? false)) return null;
    final was = planDayOf(doc, day)!;
    if (!was.planned || doc.rests.contains(key)) continue;
    final answer = doc.passed[key];
    if (answer == false || was.over) return null;
    if (answer == true && doc.minutesOn(dayKey(today)) > 0) return null;
    final free = !plan.days.contains(today.weekday) || doc.sessions.containsKey(dayKey(today));
    final on = free ? _day(today) : [for (var n = 1; n < 7; n++) _after(today, n)].where((d) => !plan.days.contains(d.weekday)).firstOrNull ?? _day(today);
    return PassedSession(day, was.workout.title, on, answer);
  }
  return null;
}

/// Three light sessions running, within a week: time to offer an easier one.
bool needsEasierWeek(FitnessDoc doc, DateTime today) {
  if (doc.easyUntil != null && _between(DateTime.parse(doc.easyUntil!), today) < 7) return false;
  final last = [for (var i = 0; i < 7; i++) doc.sessions[dayKey(_after(today, -i))]].nonNulls.take(3);
  return last.length == 3 && last.every((s) => s.light);
}

bool inEasyWeek(FitnessDoc doc, DateTime day) => doc.easyUntil != null && dayKey(day).compareTo(doc.easyUntil!) <= 0;

// ---------------------------------------------------------------- the screen

/// Everything the sport page says about the open day.
class SportToday {
  final PlanDay? plan;
  final ReadyWorkout? ready;
  final bool easyWeek;

  /// A day of rest: she's resting, or they said they're ill.
  final bool resting;
  const SportToday({this.plan, this.ready, this.easyWeek = false, this.resting = false});

  /// There's a session to do on this day, and it isn't done.
  bool get due => ready != null && plan!.planned && plan!.done == null && !plan!.over && !resting;
}

final sportTodayProvider = Provider<SportToday>((ref) {
  final doc = ref.watch(fitnessProvider), day = ref.watch(currentDateProvider), around = ref.watch(ambienceProvider), mood = ref.watch(sportMoodProvider);
  final plan = planDayOf(doc, day), easy = inEasyWeek(doc, day);
  final resting = around.resting || doc.rests.contains(dayKey(day));
  if (plan == null) return SportToday(resting: resting);
  return SportToday(plan: plan, easyWeek: easy, resting: resting, ready: readyFor(plan.workout, mood, sore: ref.watch(soreProvider), easyWeek: easy, fasting: around.fasting));
});

/// The move after the prayer whose time it is, once it has been prayed; for
/// whoever asked for them.
final afterPrayerMoveProvider = Provider<({String prayer, SportStep step})?>((ref) {
  if (!ref.watch(fitnessProvider.select((d) => d.afterPrayers)) || ref.watch(ambienceProvider).resting) return null;
  final now = ref.watch(timeProvider);
  if (_day(ref.watch(currentDateProvider)) != _day(now)) return null;
  final prayer = PrayerSchedule.of(ref.watch(cityProvider), now).currentFard(now);
  if (prayer == null || ref.watch(dailyEntryProvider).prayerStatus[prayer]?.fard != true || ref.watch(afterPrayerDoneProvider).contains('${dayKey(now)} $prayer')) return null;
  final step = kindTo(salahMoves[prayer]!, ref.watch(soreProvider));
  return step == null ? null : (prayer: prayer, step: step);
});

/// Those done, or put off, today: "2026-12-27 asr". On this phone only.
final afterPrayerDoneProvider = StateNotifierProvider<AfterPrayerDone, Set<String>>((ref) => AfterPrayerDone());

class AfterPrayerDone extends StateNotifier<Set<String>> {
  static const key = 'sportAfterPrayers';
  AfterPrayerDone() : super({...(Hive.box('settings').get(key, defaultValue: const []) as List).cast<String>()});

  void add(DateTime now, String prayer) {
    final today = dayKey(now);
    state = {...state.where((s) => s.startsWith(today)), '$today $prayer'};
    Hive.box('settings').put(key, state.toList());
  }
}

/// What the coach over other apps may offer.
final floatingMoveProvider = Provider<FloatingMove?>((ref) {
  final now = ref.watch(timeProvider);
  if (_day(ref.watch(currentDateProvider)) != _day(now)) return null;
  final s = PrayerSchedule.of(ref.watch(cityProvider), now), after = ref.watch(afterPrayerMoveProvider);
  if (after != null) {
    final name = after.step.what.name, dose = after.step.dose('ar');
    // The half hour we are in and the next, so it stays the same offer from one minute to the other.
    final from = DateTime(now.year, now.month, now.day, now.hour, now.minute < 30 ? 0 : 30);
    return FloatingMove(from: from, until: from.add(const Duration(hours: 1)), minutes: 2, line: Say('حركة خفيفة بعد الصلاة: ${name.ar}، $dose.', 'A small move after the prayer: ${name.en}, ${after.step.dose('en')}.', 'حركة خفيفة بعد الصلاة: ${name.arHer ?? name.ar}، $dose.'));
  }
  final t = ref.watch(sportTodayProvider);
  if (!t.due) return null;
  // while fasting, not before an hour after breaking it
  final from = ref.watch(ambienceProvider).fasting ? s.maghrib.add(const Duration(hours: 1)) : s.fajr.add(const Duration(minutes: 40));
  final until = DateTime(now.year, now.month, now.day, 22, 30), r = t.ready!, title = r.title;
  if (now.isAfter(until)) return null;
  return FloatingMove(from: from, until: until, minutes: r.minutes, line: Say('النهارده ${title.ar}، ${arMinutes(r.minutes)}. نبدأ؟', 'Today: ${title.en}, ${r.minutes} minutes. Shall we?'));
});
