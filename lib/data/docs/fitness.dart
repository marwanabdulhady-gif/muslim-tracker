import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// A sport the user can log minutes for.
class Sport {
  final String id;
  final String emoji;
  final String? nameKey; // built-in: l10n key
  final String? name; // custom: user's own name
  final int usual, least; // minutes on a good day, and on a tired one
  const Sport(this.id, this.emoji, {this.nameKey, this.name, this.usual = 30, this.least = 10});

  bool get custom => nameKey == null;

  Map<String, dynamic> toJson() => {'id': id, 'emoji': emoji, 'name': name, 'usual': usual, 'least': least};
  static Sport fromJson(Map<String, dynamic> j) => Sport(j['id'] as String, j['emoji'] as String? ?? '🏅',
      name: j['name'] as String? ?? '', usual: (j['usual'] as num?)?.toInt() ?? 30, least: (j['least'] as num?)?.toInt() ?? 10);
}

const builtInSports = [
  Sport('walking', '🚶', nameKey: 'walking'),
  Sport('running', '🏃', nameKey: 'running', usual: 25, least: 15),
  Sport('cycling', '🚴', nameKey: 'cycling'),
  Sport('gym', '🏋️', nameKey: 'gym', usual: 45, least: 25),
  Sport('swimming', '🏊', nameKey: 'swimming', usual: 35, least: 15),
  Sport('football', '⚽', nameKey: 'football', usual: 60, least: 20),
  Sport('stretching', '🧘', nameKey: 'stretching', usual: 15, least: 5),
  Sport('home', '🤸', nameKey: 'homeWorkout'),
];

/// Emoji the user can pick for a new sport.
const sportEmojis = ['🏊', '🏓', '🎾', '🏸', '🥊', '🧗', '⛹️', '🏐', '🤾', '🛹', '⛷️', '🏇', '🥋', '🚣', '🏌️', '🪂', '🤺', '🏒', '🧘', '🚵'];

/// Active training plan: which plan and which sessions are done.
class ActivePlan {
  final String planId;
  final DateTime start;
  final List<int> done; // indexes of completed sessions
  const ActivePlan({required this.planId, required this.start, this.done = const []});

  int get next => done.isEmpty ? 0 : (done.reduce((a, b) => a > b ? a : b) + 1);

  Map<String, dynamic> toJson() => {'planId': planId, 'start': start.toIso8601String(), 'done': done};
  static ActivePlan? fromJson(dynamic j) {
    if (j is! Map) return null;
    return ActivePlan(
      planId: j['planId'] as String,
      start: DateTime.tryParse(j['start'] as String? ?? '') ?? DateTime.now(),
      done: (j['done'] as List? ?? const []).map((e) => (e as num).toInt()).toList(),
    );
  }
}

/// A plan's session that was done on a day.
class DoneWorkout {
  final int index, minutes;
  final bool light;
  final int effort; // 1 easy, 2 working, 3 close to the limit; 0 when not said
  const DoneWorkout(this.index, this.minutes, {this.light = false, this.effort = 0});

  Map<String, dynamic> toJson() => {'i': index, 'min': minutes, if (light) 'light': true, if (effort > 0) 'effort': effort};
  static DoneWorkout fromJson(Map j) =>
      DoneWorkout((j['i'] as num?)?.toInt() ?? 0, (j['min'] as num?)?.toInt() ?? 0, light: j['light'] == true, effort: (j['effort'] as num?)?.toInt() ?? 0);
}

/// Everything fitness that isn't tied to a single day entry.
class FitnessDoc {
  final List<Sport> customSports;
  final Map<String, Map<String, int>> workouts; // dayKey → sportId → minutes
  final ActivePlan? plan;
  final List<String> finishedPlans;

  /// dayKey → the plan's session done that day.
  final Map<String, DoneWorkout> sessions;

  /// Days taken as rest. The reason isn't kept.
  final Set<String> rests;

  /// dayKey of a session that passed → whether it's being made up for.
  final Map<String, bool> passed;

  /// The last day of an easier week.
  final String? easyUntil;

  /// A move after each prayer, alongside any plan.
  final bool afterPrayers;
  const FitnessDoc({
    this.customSports = const [],
    this.workouts = const {},
    this.plan,
    this.finishedPlans = const [],
    this.sessions = const {},
    this.rests = const {},
    this.passed = const {},
    this.easyUntil,
    this.afterPrayers = false,
  });

  List<Sport> get sports => [...builtInSports, ...customSports];
  Sport sport(String id) => sports.firstWhere((s) => s.id == id, orElse: () => Sport(id, '🏅', name: id));
  Map<String, int> on(String day) => workouts[day] ?? const {};
  int minutesOn(String day) => on(day).values.fold(0, (a, b) => a + b);

  FitnessDoc copyWith({
    List<Sport>? customSports,
    Map<String, Map<String, int>>? workouts,
    ActivePlan? plan,
    bool clearPlan = false,
    List<String>? finishedPlans,
    Map<String, DoneWorkout>? sessions,
    Set<String>? rests,
    Map<String, bool>? passed,
    String? easyUntil,
    bool? afterPrayers,
  }) =>
      FitnessDoc(
        customSports: customSports ?? this.customSports,
        workouts: workouts ?? this.workouts,
        plan: clearPlan ? null : (plan ?? this.plan),
        finishedPlans: finishedPlans ?? this.finishedPlans,
        sessions: sessions ?? this.sessions,
        rests: rests ?? this.rests,
        passed: passed ?? this.passed,
        easyUntil: easyUntil ?? this.easyUntil,
        afterPrayers: afterPrayers ?? this.afterPrayers,
      );
}

class FitnessNotifier extends SyncedDocNotifier<FitnessDoc> {
  FitnessNotifier() : super('fitness', const FitnessDoc());

  @override
  FitnessDoc decode(Map<String, dynamic> j) => FitnessDoc(
        customSports: (j['customSports'] as List? ?? const [])
            .map((e) => Sport.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        workouts: (j['workouts'] as Map? ?? const {}).map(
          (day, m) => MapEntry(day as String, (m as Map).map((k, v) => MapEntry(k as String, (v as num).toInt()))),
        ),
        plan: ActivePlan.fromJson(j['plan']),
        finishedPlans: (j['finishedPlans'] as List? ?? const []).cast<String>(),
        sessions: {for (final e in (j['sessions'] as Map? ?? const {}).entries) if (e.value is Map) '${e.key}': DoneWorkout.fromJson(e.value as Map)},
        rests: {for (final d in j['rests'] as List? ?? const []) '$d'},
        passed: {for (final e in (j['passed'] as Map? ?? const {}).entries) '${e.key}': e.value == true},
        easyUntil: j['easyUntil'] as String?,
        afterPrayers: j['afterPrayers'] == true,
      );

  @override
  Map<String, dynamic> encode(FitnessDoc d) => {
        'customSports': d.customSports.map((e) => e.toJson()).toList(),
        'workouts': d.workouts,
        if (d.plan != null) 'plan': d.plan!.toJson(),
        'finishedPlans': d.finishedPlans,
        if (d.sessions.isNotEmpty) 'sessions': {for (final e in d.sessions.entries) e.key: e.value.toJson()},
        if (d.rests.isNotEmpty) 'rests': d.rests.toList(),
        if (d.passed.isNotEmpty) 'passed': d.passed,
        if (d.easyUntil != null) 'easyUntil': d.easyUntil,
        if (d.afterPrayers) 'afterPrayers': true,
      };

  Sport addSport(String name, String emoji, {int usual = 30, int least = 10}) {
    final s = Sport('c_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', emoji, name: name, usual: usual, least: least);
    save(state.copyWith(customSports: [...state.customSports, s]));
    return s;
  }

  void removeSport(String id) => save(state.copyWith(customSports: state.customSports.where((s) => s.id != id).toList()));

  void putSports(List<Sport> sports) => save(state.copyWith(customSports: sports));

  /// Sets minutes for a sport on a day; returns the day's new total.
  int setMinutes(String day, String sportId, int minutes) {
    final dayMap = {...state.on(day)};
    minutes <= 0 ? dayMap.remove(sportId) : dayMap[sportId] = minutes;
    final w = {...state.workouts};
    dayMap.isEmpty ? w.remove(day) : w[day] = dayMap;
    save(state.copyWith(workouts: w));
    return state.minutesOn(day);
  }

  void startPlan(String planId, {DateTime? from}) => save(state.copyWith(plan: ActivePlan(planId: planId, start: from ?? DateTime.now())));

  /// Back to a plan as it was.
  void putPlan(ActivePlan plan) => save(state.copyWith(plan: plan));

  void stopPlan() => save(state.copyWith(clearPlan: true));

  /// The plan's session of [day] is done, taking [minutes] of [sportId]. In an
  /// easier week the plan waits where it is. True when that was the last one.
  bool finishWorkout(String day, DoneWorkout w, String sportId, {required int total, bool waits = false, bool byDay = false}) {
    final p = state.plan;
    if (p == null || state.sessions.containsKey(day)) return false;
    final done = waits ? p.done : ({...p.done, w.index}.toList()..sort());
    final last = !waits && (byDay ? w.index == total - 1 : done.length >= total);
    final sports = {...state.on(day)};
    sports[sportId] = (sports[sportId] ?? 0) + w.minutes;
    save(state.copyWith(
      workouts: {...state.workouts, day: sports},
      sessions: {...state.sessions, day: w},
      rests: {...state.rests}..remove(day),
      plan: ActivePlan(planId: p.planId, start: p.start, done: done),
      finishedPlans: last && !state.finishedPlans.contains(p.planId) ? [...state.finishedPlans, p.planId] : null,
    ));
    return last;
  }

  /// Goes on from session [index], as if those before it were done.
  void goTo(int index) {
    final p = state.plan;
    if (p != null) save(state.copyWith(plan: ActivePlan(planId: p.planId, start: p.start, done: [for (var i = 0; i < index; i++) i])));
  }

  void setRest(String day, bool on) => save(state.copyWith(rests: on ? {...state.rests, day} : ({...state.rests}..remove(day))));

  /// What the user says about a session whose day passed.
  void answerPassed(String day, {required bool makeUp}) => save(state.copyWith(passed: {...state.passed, day: makeUp}));

  /// An easier week up to [until], and then again from [index].
  void ease(String until, int? index) {
    save(state.copyWith(easyUntil: until));
    if (index != null) goTo(index);
  }

  void setAfterPrayers(bool on) => save(state.copyWith(afterPrayers: on));

  /// Marks a session done and logs its minutes. Returns true if the plan is now complete.
  bool completeSession(int index, int totalSessions, String day, String sportId, int minutes) {
    final p = state.plan;
    if (p == null) return false;
    final done = {...p.done, index}.toList()..sort();
    final dayMap = {...state.on(day)};
    dayMap[sportId] = (dayMap[sportId] ?? 0) + minutes;
    final w = {...state.workouts, day: dayMap};
    final finished = done.length >= totalSessions;
    save(state.copyWith(
      workouts: w,
      plan: ActivePlan(planId: p.planId, start: p.start, done: done),
      finishedPlans: finished ? [...state.finishedPlans, p.planId] : null,
    ));
    return finished;
  }
}

final fitnessProvider = StateNotifierProvider<FitnessNotifier, FitnessDoc>((ref) {
  ref.watch(authUserIdProvider);
  return FitnessNotifier();
});
