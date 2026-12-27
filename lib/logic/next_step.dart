import '../data/docs/plans.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'insights.dart';
import 'prayer_schedule.dart';

/// Steps the app can carry out itself with one tap, on top of what
/// `applyCoachAction` already does.
class StepAction {
  static const addWater = 'add_water';
  static const morningAzkar = 'morning_azkar';
  static const eveningAzkar = 'evening_azkar';
  static const sleepAzkar = 'sleep_azkar';
  static const doHabit = 'do_habit'; // value: the habit's id
  static const finishTask = 'finish_task';
  static const together = 'together'; // value: the name of a Deed
  static const night = 'night'; // last night's, made up in the morning
  static const lightDay = 'light_day'; // asks for how long
  static const swapDone = 'swap_done';
  static const restStart = 'rest_start';
  static const restEnd = 'rest_end';
  static const readAzkar = 'read_azkar'; // value: morning, evening or sleep
}

/// The most useful thing to do now, offered before the user asks.
class NextStep {
  final String id; // stable, so "not now" can hide it for a while
  final String emoji;
  final String key; // l10n key of the sentence
  final Map<String, Object> args;
  final CoachAction? action; // label is an l10n key
  final CoachAction? lead; // a fuller way to do it, offered first
  final int weight;

  /// An observation about the past week rather than something due now: once
  /// answered, it stays away for the rest of the day.
  final bool isInsight;

  /// Days it stays away once put off; 0 is two hours.
  final int daysOff;

  const NextStep(this.id, this.emoji, this.key, {this.args = const {}, this.action, this.lead, this.weight = 0, this.isInsight = false, int? daysOff})
      : daysOff = daysOff ?? (isInsight ? 1 : 0);
}

/// One of the user's small habits: what the coach says about it, and the
/// minute of the day from which it does.
typedef HabitTime = ({String id, String emoji, String call, int from});

/// Glasses that would be on pace for eight by 10 pm, starting at 9 am.
int waterPace(DateTime now) {
  final minutes = now.hour * 60 + now.minute - 9 * 60;
  return (8 * minutes / (13 * 60)).floor().clamp(0, 8);
}

/// What to suggest at [now], most useful first. Runs on the phone.
///
/// [today] is today's page. Areas the user doesn't track ([habits]) are never
/// suggested. For adults, prayers are left to the prayer note above.
List<NextStep> findNextSteps({
  required DailyEntry today,
  required UserRole role,
  required PrayerSchedule schedule,
  required DateTime now,
  Set<String>? habits,
  List<Insight> insights = const [],
  Plan? plan,
  List<HabitTime> mine = const [],
  bool fasting = false,
  bool night = false,
  bool hifz = false,
  bool offerLight = false,
  String? swap,
}) {
  final kid = role == UserRole.child;
  bool on(String habit) => kid || habits == null || habits.contains(habit);
  final out = <NextStep>[];

  if (kid) {
    final current = schedule.currentFard(now);
    if (current != null && today.prayerStatus[current]?.fard != true) {
      out.add(NextStep('prayer_$current', '🕌', 'nsKidPrayer',
          args: {'p': current}, lead: const CoachAction(StepAction.together, 'tgPrayer', 'prayer'), action: const CoachAction('open_section', 'nsOpen', 'prayer'), weight: 100));
    }
  }

  if (on('quran')) {
    final morning = !now.isBefore(schedule.fajr) && now.isBefore(schedule.dhuhr);
    final evening = !now.isBefore(schedule.asr);
    if (morning && today.azkar['morning'] != true) {
      out.add(const NextStep('azkar_am', '🌅', 'nsMorningAzkar',
          lead: CoachAction(StepAction.readAzkar, 'nsReadAzkar', 'morning'),
          action: CoachAction(StepAction.morningAzkar, 'nsDidIt', ''), weight: 90));
    }
    if (evening && today.azkar['evening'] != true) {
      out.add(const NextStep('azkar_pm', '🌇', 'nsEveningAzkar',
          lead: CoachAction(StepAction.readAzkar, 'nsReadAzkar', 'evening'),
          action: CoachAction(StepAction.eveningAzkar, 'nsDidIt', ''), weight: 85));
    }
    if (!now.isBefore(schedule.bedtime) && today.azkar['sleep'] != true) {
      out.add(const NextStep('azkar_sleep', '🌙', 'nsSleepAzkar',
          lead: CoachAction(StepAction.readAzkar, 'nsReadAzkar', 'sleep'),
          action: CoachAction(StepAction.sleepAzkar, 'nsDidIt', ''), weight: 81));
    }
    if (!today.quranRead && !now.isBefore(schedule.dhuhr) && !insights.any((i) => i.id == 'quran')) {
      out.add(NextStep('quran', '📖', 'nsQuran',
          lead: const CoachAction(StepAction.together, 'tgQuran', 'quran'),
          action: const CoachAction('open_section', 'insActOpenQuran', 'quran'),
          weight: now.isBefore(schedule.maghrib) ? 65 : 75));
    }
  }

  if (!kid && on('tasks')) {
    final task = today.mainTask.trim();
    if (task.isEmpty && !now.isBefore(schedule.fajr) && now.isBefore(schedule.asr)) {
      out.add(const NextStep('task_set', '🎯', 'nsSetTask', action: CoachAction('open_section', 'ocSetTask', 'tasks'), weight: 80));
    } else if (task.isNotEmpty && !today.mainTaskCompleted && !now.isBefore(schedule.asr)) {
      out.add(NextStep('task_done', '🎯', 'nsTaskDone',
          args: {'t': task}, action: const CoachAction(StepAction.finishTask, 'nsFinished', ''), weight: 78));
    }
  }

  // One step of the plan the user is on, unless it is on today's list already.
  final step = plan?.next;
  if (!kid && step != null && !today.roleSpecificTasks.containsKey(step.text) && !now.isBefore(schedule.fajr) && now.isBefore(schedule.maghrib)) {
    out.add(NextStep('plan_${step.id}', '🗺️', 'nsPlan',
        args: {'p': plan!.title, 't': step.text}, action: CoachAction('plan_today', 'plToday', '${plan.id}/${step.id}'), weight: 70));
  }

  if (on('water') && !fasting && waterPace(now) - today.waterIntake >= 2) {
    out.add(NextStep('water', '💧', 'nsWater',
        args: {'n': today.waterIntake}, action: const CoachAction(StepAction.addWater, 'nsAddCup', ''), weight: 60));
  }

  if (!kid && !now.isBefore(schedule.isha) && today.reflection.trim().isEmpty) {
    out.add(const NextStep('reflection', '✍️', 'nsReflection',
        action: CoachAction('open_section', 'nsWriteLine', 'reflection'), weight: 82));
  }

  if (offerLight) {
    out.add(const NextStep('light_offer', '🛋️', 'nsLightOffer', action: CoachAction(StepAction.lightDay, 'nsLightYes', ''), weight: 92, daysOff: 7));
  }
  if (night) {
    out.add(const NextStep('night', '🌙', 'nsNight', action: CoachAction(StepAction.night, 'nsNightYes', ''), weight: 88, daysOff: 1));
  }
  if (hifz) {
    out.add(const NextStep('hifz', '📖', 'nsHifz', action: CoachAction('open_section', 'nsHifzYes', 'hifz'), weight: 78, daysOff: 1));
  }
  if (swap != null) {
    // says only the good half: the note can be read over a shoulder
    out.add(NextStep('swap', '🤝', 'nsSwap', args: {'d': swap}, action: const CoachAction(StepAction.swapDone, 'nsHabitDone', ''), weight: 79, daysOff: 1));
  }

  final minute = now.hour * 60 + now.minute;
  for (final (i, h) in mine.indexed) {
    if (minute < h.from || today.roleSpecificTasks[h.id] == true) continue;
    out.add(NextStep(h.id, h.emoji, 'nsHabit', args: {'h': h.call}, action: CoachAction(StepAction.doHabit, 'nsHabitDone', h.id), weight: 64 - i.clamp(0, 12)));
  }

  for (final i in insights) {
    if (i.id == 'quran' && today.quranRead) continue;
    out.add(NextStep('ins_${i.id}', i.emoji, i.key, args: i.args, action: i.action, weight: 50 + i.priority * 4, isInsight: true));
  }

  out.sort((a, b) => b.weight.compareTo(a.weight));
  return out;
}
