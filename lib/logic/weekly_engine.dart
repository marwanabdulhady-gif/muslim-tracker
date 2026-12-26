library;

import 'period_summary.dart';

/// The weekly model is a container for reflection, not a project-management
/// system and not a claim about anyone's biology or neurotransmitters.
const int kHoursPerWeek = 168;
const int kCorePrioritiesPerDay = 3;
const int kCyclePlanningWeeks = 12;
const int kCycleLengthWeeks = 13; // twelve planning weeks + one recovery week
const int kWeeklyReflectionMinutes = 30;
const int kWeeklyReflectionSeconds = kWeeklyReflectionMinutes * 60;

DateTime _dateOnly(DateTime value) => DateTime(value.year, value.month, value.day);

/// Actual hours left until the next chosen week boundary, capped to the
/// 168-hour container. DST can make a civil week 167 or 169 hours; the cap keeps
/// the product metaphor honest without pretending the clock is perfect.
int hoursRemainingInWeek(DateTime now, {WeekStartDay start = WeekStartDay.saturday}) {
  final current = weekStart(now, start: start);
  final next = current.add(const Duration(days: 7));
  final left = next.difference(now).inHours;
  if (left <= 0) return 0;
  return left > kHoursPerWeek ? kHoursPerWeek : left;
}

/// 1–12 are planning weeks; 13 is recovery; the next cycle begins at 1 again.
int cycleWeekNumber(DateTime cycleStart, DateTime weekStartDay) {
  final start = _dateOnly(cycleStart);
  final week = _dateOnly(weekStartDay);
  final elapsedDays = week.difference(start).inDays;
  if (elapsedDays < 0) return 1;
  final elapsedWeeks = elapsedDays ~/ 7;
  return (elapsedWeeks % kCycleLengthWeeks) + 1;
}

bool isRecoveryWeek(DateTime cycleStart, DateTime weekStartDay) =>
    cycleWeekNumber(cycleStart, weekStartDay) == kCycleLengthWeeks;

/// A stable, localizable focus area. These are cues for attention, not new
/// religious obligations and not a score.
class WeeklyPriority {
  final String id;
  final String labelKey;

  const WeeklyPriority(this.id, this.labelKey);
}

const List<WeeklyPriority> weeklyPriorityOptions = <WeeklyPriority>[
  WeeklyPriority('prayer', 'weeklyPriorityPrayer'),
  WeeklyPriority('quran', 'weeklyPriorityQuran'),
  WeeklyPriority('family', 'weeklyPriorityFamily'),
  WeeklyPriority('knowledge', 'weeklyPriorityKnowledge'),
  WeeklyPriority('wellbeing', 'weeklyPriorityWellbeing'),
  WeeklyPriority('service', 'weeklyPriorityService'),
];

WeeklyPriority? weeklyPriorityById(String id) {
  for (final option in weeklyPriorityOptions) {
    if (option.id == id) return option;
  }
  return null;
}

/// The five questions of the one-page weekly review, in the brief's order.
const List<String> weeklyReflectionPromptKeys = <String>[
  'weeklyPromptHappened',
  'weeklyPromptWorked',
  'weeklyPromptObstructed',
  'weeklyPromptSimplify',
  'weeklyPromptNext',
];

/// A small weekly plan: at most three focus areas, plus the start of a
/// twelve-week cycle. There is no field for a score or a streak.
class WeeklyPlan {
  final DateTime weekStart;
  final DateTime cycleStart;
  final List<String> corePriorities;

  WeeklyPlan._(this.weekStart, this.cycleStart, this.corePriorities);

  factory WeeklyPlan({
    required DateTime weekStart,
    DateTime? cycleStart,
    List<String> corePriorities = const <String>[],
  }) {
    final clean = <String>[];
    for (final id in corePriorities) {
      if (weeklyPriorityById(id) == null || clean.contains(id)) continue;
      clean.add(id);
      if (clean.length == kCorePrioritiesPerDay) break;
    }
    return WeeklyPlan._(
      _dateOnly(weekStart),
      _dateOnly(cycleStart ?? weekStart),
      List<String>.unmodifiable(clean),
    );
  }

  int get reflectionMinutes => kWeeklyReflectionMinutes;

  /// Adding a fourth priority is a no-op. Removing or replacing one is always
  /// allowed, so the limit never traps somebody in a plan they did not want.
  WeeklyPlan togglePriority(String id) {
    if (weeklyPriorityById(id) == null) return this;
    final next = [...corePriorities];
    if (next.contains(id)) {
      next.remove(id);
    } else {
      if (next.length >= kCorePrioritiesPerDay) return this;
      next.add(id);
    }
    return WeeklyPlan(weekStart: weekStart, cycleStart: cycleStart, corePriorities: next);
  }

  WeeklyPlan clearPriorities() => WeeklyPlan(weekStart: weekStart, cycleStart: cycleStart);

  /// Starting a new cycle deliberately clears the old focus areas. It does not
  /// erase any journal history or turn a recovery week into a punishment.
  WeeklyPlan startNewCycle(DateTime newWeekStart) => WeeklyPlan(weekStart: newWeekStart, cycleStart: newWeekStart);

  Map<String, dynamic> toMap() => <String, dynamic>{
        'weekStart': weekStart.toIso8601String(),
        'cycleStart': cycleStart.toIso8601String(),
        'corePriorities': corePriorities,
        'reflectionMinutes': reflectionMinutes,
      };

  static WeeklyPlan? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final rawWeek = raw['weekStart'];
    final rawCycle = raw['cycleStart'];
    if (rawWeek is! String || rawCycle is! String) return null;
    final week = DateTime.tryParse(rawWeek);
    final cycle = DateTime.tryParse(rawCycle);
    if (week == null || cycle == null) return null;

    final priorities = <String>[];
    final rawPriorities = raw['corePriorities'];
    if (rawPriorities is List) {
      for (final id in rawPriorities) {
        if (id is! String || weeklyPriorityById(id) == null || priorities.contains(id)) continue;
        priorities.add(id);
        if (priorities.length == kCorePrioritiesPerDay) break;
      }
    }
    return WeeklyPlan(weekStart: week, cycleStart: cycle, corePriorities: priorities);
  }
}
