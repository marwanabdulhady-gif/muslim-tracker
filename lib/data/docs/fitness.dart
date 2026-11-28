import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// A sport the user can log minutes for.
class Sport {
  final String id;
  final String emoji;
  final String? nameKey; // built-in: l10n key
  final String? name; // custom: user's own name
  const Sport(this.id, this.emoji, {this.nameKey, this.name});

  bool get custom => nameKey == null;

  Map<String, dynamic> toJson() => {'id': id, 'emoji': emoji, 'name': name};
  static Sport fromJson(Map<String, dynamic> j) => Sport(j['id'] as String, j['emoji'] as String? ?? '🏅', name: j['name'] as String? ?? '');
}

const builtInSports = [
  Sport('walking', '🚶', nameKey: 'walking'),
  Sport('running', '🏃', nameKey: 'running'),
  Sport('cycling', '🚴', nameKey: 'cycling'),
  Sport('gym', '🏋️', nameKey: 'gym'),
  Sport('swimming', '🏊', nameKey: 'swimming'),
  Sport('football', '⚽', nameKey: 'football'),
  Sport('stretching', '🧘', nameKey: 'stretching'),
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

/// Everything fitness that isn't tied to a single day entry.
class FitnessDoc {
  final List<Sport> customSports;
  final Map<String, Map<String, int>> workouts; // dayKey → sportId → minutes
  final ActivePlan? plan;
  final List<String> finishedPlans;
  const FitnessDoc({this.customSports = const [], this.workouts = const {}, this.plan, this.finishedPlans = const []});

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
  }) =>
      FitnessDoc(
        customSports: customSports ?? this.customSports,
        workouts: workouts ?? this.workouts,
        plan: clearPlan ? null : (plan ?? this.plan),
        finishedPlans: finishedPlans ?? this.finishedPlans,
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
      );

  @override
  Map<String, dynamic> encode(FitnessDoc d) => {
        'customSports': d.customSports.map((e) => e.toJson()).toList(),
        'workouts': d.workouts,
        if (d.plan != null) 'plan': d.plan!.toJson(),
        'finishedPlans': d.finishedPlans,
      };

  Sport addSport(String name, String emoji) {
    final s = Sport('c_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}', emoji, name: name);
    save(state.copyWith(customSports: [...state.customSports, s]));
    return s;
  }

  void removeSport(String id) => save(state.copyWith(customSports: state.customSports.where((s) => s.id != id).toList()));

  /// Sets minutes for a sport on a day; returns the day's new total.
  int setMinutes(String day, String sportId, int minutes) {
    final dayMap = {...state.on(day)};
    minutes <= 0 ? dayMap.remove(sportId) : dayMap[sportId] = minutes;
    final w = {...state.workouts};
    dayMap.isEmpty ? w.remove(day) : w[day] = dayMap;
    save(state.copyWith(workouts: w));
    return state.minutesOn(day);
  }

  void startPlan(String planId) => save(state.copyWith(plan: ActivePlan(planId: planId, start: DateTime.now())));

  void stopPlan() => save(state.copyWith(clearPlan: true));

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
