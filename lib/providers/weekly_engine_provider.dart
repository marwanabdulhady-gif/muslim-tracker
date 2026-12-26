import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/period_summary.dart';
import '../logic/weekly_engine.dart';
import 'app_providers.dart';

const _weekStartKey = 'weekStartDay';
const _weeklyPlanKey = 'weeklyPlan';

/// The user's chosen week boundary. It is a preference, not a religious rule;
/// Saturday remains the default for existing installs.
final weekStartDayProvider = StateNotifierProvider<WeekStartDayNotifier, WeekStartDay>((ref) {
  return WeekStartDayNotifier();
});

class WeekStartDayNotifier extends StateNotifier<WeekStartDay> {
  WeekStartDayNotifier() : super(_read());

  static WeekStartDay _read() {
    try {
      final saved = Hive.box('settings').get(_weekStartKey);
      if (saved is String) {
        for (final value in WeekStartDay.values) {
          if (value.name == saved) return value;
        }
      }
    } catch (_) {
      // A corrupt preference falls back to the established Saturday default.
    }
    return WeekStartDay.saturday;
  }

  void set(WeekStartDay value) {
    state = value;
    try {
      Hive.box('settings').put(_weekStartKey, value.name);
    } catch (_) {
      // Keep the in-memory preference if local storage is temporarily closed.
    }
  }
}

/// The plan is rebuilt when the open day or week-start preference changes. The
/// saved cycle and priorities survive; only the displayed week boundary moves.
final weeklyPlanProvider = StateNotifierProvider<WeeklyPlanNotifier, WeeklyPlan>((ref) {
  final start = ref.watch(weekStartDayProvider);
  final day = ref.watch(currentDateProvider);
  return WeeklyPlanNotifier(start, day);
});

class WeeklyPlanNotifier extends StateNotifier<WeeklyPlan> {
  final WeekStartDay _start;
  final DateTime _day;

  WeeklyPlanNotifier(this._start, this._day) : super(_read(_start, _day));

  static WeeklyPlan _read(WeekStartDay start, DateTime day) {
    final currentWeek = weekStart(day, start: start);
    try {
      final saved = WeeklyPlan.fromMap(Hive.box('settings').get(_weeklyPlanKey));
      if (saved != null) {
        return WeeklyPlan(
          weekStart: currentWeek,
          cycleStart: saved.cycleStart,
          corePriorities: saved.corePriorities,
        );
      }
    } catch (_) {
      // A missing/corrupt local plan is simply a fresh week.
    }
    return WeeklyPlan(weekStart: currentWeek);
  }

  void togglePriority(String id) {
    final next = state.togglePriority(id);
    if (identical(next, state)) return;
    state = next;
    _save();
  }

  void clearPriorities() {
    state = state.clearPriorities();
    _save();
  }

  void startNewCycle() {
    state = state.startNewCycle(weekStart(_day, start: _start));
    _save();
  }

  void _save() {
    try {
      Hive.box('settings').put(_weeklyPlanKey, state.toMap());
    } catch (_) {
      // Never fall back to a remote store for a local planning preference.
    }
  }
}
