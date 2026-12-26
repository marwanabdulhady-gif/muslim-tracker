import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/heart.dart';
import '../data/docs/relatives.dart';
import '../logic/coach_tone.dart' show mayBeExcused;
import '../logic/day_score.dart';
import '../logic/insights.dart';
import '../logic/light_day.dart';
import '../logic/next_step.dart';
import '../logic/prayer_schedule.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'app_providers.dart';
import 'my_habits_provider.dart';
import 'seasonal_provider.dart';
import 'preferences_provider.dart';
import 'rukhsah_provider.dart';
import '../logic/prayer_settings.dart';

/// Steps the user put off, and until when. Kept on this phone only.
final stepSnoozeProvider = StateNotifierProvider<StepSnoozeNotifier, Map<String, DateTime>>((ref) => StepSnoozeNotifier());

class StepSnoozeNotifier extends StateNotifier<Map<String, DateTime>> {
  static const _key = 'stepSnooze';

  StepSnoozeNotifier() : super(_load());

  /// When the user last answered a suggestion. The coach doesn't pop up with
  /// another one right after.
  DateTime? lastAnswered;

  static Map<String, DateTime> _load() {
    final saved = Hive.box('settings').get(_key);
    if (saved is! Map) return const {};
    return {
      for (final e in saved.entries)
        if (DateTime.tryParse('${e.value}') case final until?) '${e.key}': until,
    };
  }

  /// "Not now": insights rest until tomorrow, the rest for two hours.
  void snooze(NextStep step, DateTime now) {
    lastAnswered = now;
    final until = step.isInsight ? DateUtils.dateOnly(now).add(const Duration(days: 1)) : now.add(const Duration(hours: 2));
    state = {
      for (final e in state.entries)
        if (e.value.isAfter(now)) e.key: e.value,
      step.id: until,
    };
    Hive.box('settings').put(_key, {for (final e in state.entries) e.key: e.value.toIso8601String()});
  }
}

/// The suggestion a tapped message was about: it goes first.
final pinnedStepProvider = StateProvider<String?>((ref) => null);

/// What to suggest now, most useful first. Always about today, whichever day
/// is open, and refreshed as the day goes on.
final nextStepsProvider = Provider<List<NextStep>>((ref) {
  final now = ref.watch(timeProvider);
  final role = ref.watch(userRoleProvider);
  final open = ref.watch(currentDateProvider);
  final page = ref.watch(dailyEntryProvider);
  final reminders = ref.watch(remindersProvider);
  final snoozed = ref.watch(stepSnoozeProvider);
  final history = HistoryRepo.forRole(role);
  final today = isSameDay(open, now) ? page : HistoryRepo.onDay(history, now) ?? DailyEntry.createDefault('');

  final steps = findNextSteps(
    today: today,
    role: role,
    schedule: PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider)),
    now: now,
    fasting: ref.watch(fastingProvider),
    habits: role == UserRole.child ? null : ref.watch(habitsProvider),
    mine: role == UserRole.child ? const [] : ref.watch(habitTimesProvider),
    insights: findInsights(
      history: history,
      now: now,
      heart: ref.watch(heartProvider),
      relatives: ref.watch(relativesProvider),
      waterRemindersOn: reminders.water,
      prayerRemindersOn: reminders.prayers,
    ),
  );
  final pinned = ref.watch(pinnedStepProvider);
  final resting = ref.watch(restingProvider);
  final light = ref.watch(lightLeftProvider) > 0;
  final waiting = [
    for (final s in steps)
      if (!(snoozed[s.id]?.isAfter(now) ?? false) && !(resting && mayBeExcused(s.id)) && (!light || LightDays.keeps(s.id))) s,
  ];
  return [...waiting.where((s) => s.id == pinned), ...waiting.where((s) => s.id != pinned)];
});
