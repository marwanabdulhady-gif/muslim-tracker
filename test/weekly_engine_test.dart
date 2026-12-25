import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/period_summary.dart';
import 'package:muslim_leader/logic/weekly_engine.dart';

void main() {
  final saturday = DateTime(2026, 12, 26);

  group('the week boundary is a choice, not a hidden assumption', () {
    test('Saturday remains the backward-compatible default', () {
      expect(weekStart(DateTime(2026, 12, 30)), saturday);
      expect(daysOf(Period.week, DateTime(2026, 12, 30)).first, saturday);
      expect(daysOf(Period.week, DateTime(2026, 12, 30)), hasLength(7));
    });

    test('Sunday and Monday produce their own seven-day pages', () {
      final sunday = weekStart(DateTime(2026, 12, 30), start: WeekStartDay.sunday);
      final monday = weekStart(DateTime(2026, 12, 30), start: WeekStartDay.monday);
      expect(sunday, DateTime(2026, 12, 27));
      expect(monday, DateTime(2026, 12, 28));
      expect(daysOf(Period.week, DateTime(2026, 12, 30), start: WeekStartDay.sunday).first, sunday);
      expect(daysOf(Period.week, DateTime(2026, 12, 30), start: WeekStartDay.monday).last, DateTime(2027, 1, 3));
    });
  });

  group('168 hours is a container, not a verdict on a day', () {
    test('the whole week starts with 168 hours', () {
      expect(hoursRemainingInWeek(saturday), kHoursPerWeek);
      expect(kHoursPerWeek, 168);
    });

    test('remaining time is measured to the next chosen boundary', () {
      // Monday 28 December at noon → Saturday 2 January at midnight: 108 h.
      expect(hoursRemainingInWeek(DateTime(2026, 12, 28, 12)), 108);
      expect(hoursRemainingInWeek(DateTime(2026, 12, 28, 12), start: WeekStartDay.sunday), 132);
    });
  });

  group('twelve planning weeks are followed by recovery', () {
    test('week 13 is recovery, then a new cycle starts at one', () {
      expect(cycleWeekNumber(saturday, saturday), 1);
      expect(cycleWeekNumber(saturday, saturday.add(const Duration(days: 11 * 7))), 12);
      final recovery = saturday.add(const Duration(days: 12 * 7));
      expect(cycleWeekNumber(saturday, recovery), 13);
      expect(isRecoveryWeek(saturday, recovery), isTrue);
      expect(cycleWeekNumber(saturday, recovery.add(const Duration(days: 7))), 1);
      expect(isRecoveryWeek(saturday, recovery.add(const Duration(days: 7))), isFalse);
    });

    test('a date before the cycle cannot create a negative week', () {
      expect(cycleWeekNumber(saturday, saturday.subtract(const Duration(days: 7))), 1);
    });
  });

  group('three core priorities are a hard ceiling', () {
    test('a fourth priority is ignored instead of overcommitting her', () {
      var plan = WeeklyPlan(weekStart: saturday);
      for (final option in weeklyPriorityOptions.take(4)) {
        plan = plan.togglePriority(option.id);
      }
      expect(plan.corePriorities, hasLength(kCorePrioritiesPerDay));
      expect(plan.corePriorities, isNot(contains(weeklyPriorityOptions[3].id)));
    });

    test('duplicates and unknown ids never become priorities', () {
      var plan = WeeklyPlan(
        weekStart: saturday,
        corePriorities: ['prayer', 'prayer', 'invented'],
      );
      expect(plan.corePriorities, <String>['prayer']);
      plan = plan.togglePriority('invented');
      expect(plan.corePriorities, <String>['prayer']);
    });

    test('a priority can be removed and a new cycle starts clean', () {
      var plan = WeeklyPlan(weekStart: saturday, corePriorities: ['prayer', 'quran']);
      plan = plan.togglePriority('prayer');
      expect(plan.corePriorities, <String>['quran']);
      plan = plan.startNewCycle(saturday.add(const Duration(days: 7)));
      expect(plan.corePriorities, isEmpty);
      expect(plan.cycleStart, saturday.add(const Duration(days: 7)));
    });

    test('a corrupt or oversized saved plan is defended at the boundary', () {
      expect(WeeklyPlan.fromMap('bad'), isNull);
      final plan = WeeklyPlan.fromMap({
        'weekStart': saturday.toIso8601String(),
        'cycleStart': saturday.toIso8601String(),
        'corePriorities': ['prayer', 'quran', 'family', 'knowledge', 'unknown'],
      });
      expect(plan, isNotNull);
      expect(plan!.corePriorities, hasLength(3));
      expect(plan.reflectionMinutes, 30);
    });
  });

  test('the weekly review has five prompts and a real thirty-minute container', () {
    expect(weeklyReflectionPromptKeys, hasLength(5));
    expect(kWeeklyReflectionMinutes, 30);
    expect(kWeeklyReflectionSeconds, 1800);
    expect(weeklyReflectionPromptKeys.toSet(), hasLength(5));
  });
}
