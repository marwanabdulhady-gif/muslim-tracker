import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/heart.dart';
import '../data/docs/plans.dart';
import '../data/docs/relatives.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../logic/day_score.dart';
import '../logic/heavy_days.dart';
import '../logic/held_back.dart';
import '../logic/insights.dart';
import '../logic/coach_tone.dart';
import '../logic/light_day.dart';
import '../logic/next_step.dart';
import '../logic/hifz.dart' show hifzDueProvider;
import '../logic/night_catch_up.dart';
import '../logic/prayer_schedule.dart';
import '../logic/swap.dart';
import '../logic/ambience.dart';
import '../logic/rest_days.dart';
import '../logic/seasonal_resolver.dart';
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

  /// "Not now": most rest for two hours, some for a day or a week.
  void snooze(NextStep step, DateTime now) {
    lastAnswered = now;
    final until = step.daysOff > 0 ? DateTime(now.year, now.month, now.day + step.daysOff) : now.add(const Duration(hours: 2));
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

/// Whether the last days were heavy enough to offer a light one. Not in the
/// first days after one, and not at night, when the day is over.
final lightOfferProvider = Provider<bool>((ref) {
  final role = ref.watch(userRoleProvider), now = ref.watch(timeProvider);
  if (role == UserRole.child || ref.watch(lightLeftProvider) > 0) return false;
  final schedule = PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider));
  if (now.isBefore(schedule.fajr) || !now.isBefore(schedule.maghrib)) return false;
  final light = ref.watch(lightDaysProvider);
  if ([1, 2, 3].any((i) => light.contains(dayKey(DateTime(now.year, now.month, now.day - i))))) return false;
  ref.watch(dailyEntryProvider);
  final history = HistoryRepo.forRole(role), habits = ref.watch(habitsProvider);
  return heavyLately(
    now,
    pageOf: (d) => HistoryRepo.onDay(history, d),
    percentOf: (page) => DayScore.of(page, role, habits: habits).percent,
    heart: ref.watch(heartProvider),
    held: ref.watch(heldBackProvider),
  );
});
/// What her days of rest have to say, before anything else: is she back; it may
/// begin soon, if she asked to be told; a day to make up, the evening before
/// the days many fast. The words name nothing.
List<NextStep> restSteps(RestDays rest, DateTime now, {required bool evening, int offset = 0, bool feast = false, bool ramadan = false}) {
  if (rest.asksBack(now)) {
    return const [NextStep('rest_back', '🌸', 'restBackAsk', action: CoachAction(StepAction.restEnd, 'restBackYes', ''), weight: 95, isInsight: true)];
  }
  if (rest.open != null) return const [];
  final owed = rest.owed(now, offset: offset);
  return [
    if (rest.daysToNext(now) case final n? when n <= 2)
      const NextStep('rest_soon', '🌸', 'restSoon', action: CoachAction(StepAction.restStart, 'restStart', ''), weight: 79, isInsight: true),
    if (owed > 0 && evening && !feast && !ramadan && (now.weekday == DateTime.sunday || now.weekday == DateTime.wednesday))
      NextStep('rest_makeup', '🌙', 'restMakeUpAsk', args: {'n': owed}, weight: 77, isInsight: true),
  ];
}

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
    night: ref.watch(nightOfferProvider),
    hifz: ref.watch(hifzDueProvider),
    offerLight: ref.watch(lightOfferProvider),
    swap: ref.watch(swapDueProvider)?.to.label.of(ref.watch(localeProvider).languageCode),
    habits: role == UserRole.child ? null : ref.watch(habitsProvider),
    // what is in hand has its own line on the day's page
    plan: ref.watch(plansProvider).any((p) => p.inHand) ? null : activePlan(ref.watch(plansProvider)),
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
  final rest = role == UserRole.adultFemale ? ref.watch(restDaysProvider) : const RestDays();
  final offset = ref.watch(hijriOffsetProvider);
  steps.insertAll(0, restSteps(rest, now, evening: !now.isBefore(PrayerSchedule.of(ref.watch(cityProvider), now).asr), offset: offset, feast: ref.watch(ambienceProvider).eid, ramadan: SeasonalResolver.inRamadan(now, offset)));
  final waiting = [
    for (final s in steps)
      if (!(snoozed[s.id]?.isAfter(now) ?? false) && !(resting && mayBeExcused(s.id)) && (!light || LightDays.keeps(s.id))) s,
  ];
  return [...waiting.where((s) => s.id == pinned), ...waiting.where((s) => s.id != pinned)];
});
