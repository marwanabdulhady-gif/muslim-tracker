import '../data/docs/meetings.dart';
import '../data/docs/moments.dart';
import '../models/daily_entry.dart';
import 'day_score.dart' show fardPrayers;
import 'prayer_schedule.dart';

enum StopKind { prayer, azkar, quran, task, moment, meeting }

/// One thing on the day's line.
class DayStop {
  final StopKind kind;
  final String id; // the prayer's key, or the adhkar's time
  final DateTime? at; // null: some time today
  final bool done;
  final Moment? moment;
  final Meeting? meeting;
  const DayStop(this.kind, this.id, {this.at, this.done = false, this.moment, this.meeting});
}

/// The day split by [now]: what has been, and what is ahead.
class DayLine {
  final List<DayStop> before, ahead;

  /// The prayer whose time it is and that isn't logged yet. It's the one thing
  /// to do, so it's in neither list.
  final String? prayer;

  const DayLine(this.before, this.ahead, this.prayer);
}

/// Lays the day in [entry] on one line. Another day than [now]'s is all behind
/// or all ahead. Areas the user doesn't track ([habits]) stay off it, and so
/// do adhkar whose time has gone: the line never scolds.
DayLine layDay({
  required DailyEntry entry,
  required PrayerSchedule schedule,
  required DateTime now,
  required Set<String> habits,
  List<Moment> moments = const [],
  List<Meeting> meetings = const [],
  bool Function(DateTime t)? resting,
}) {
  final today = DateTime(now.year, now.month, now.day) == schedule.day;
  final gone = !today && schedule.day.isBefore(now);
  final current = today ? schedule.currentFard(now) : null;
  // Nothing is asked for, or shown as left, in days of rest from prayer.
  bool rests(DateTime t) => resting?.call(t) ?? false;
  bool excused(String k) => entry.prayerStatus[k]?.fard != true && rests(schedule.windowOf(k)!.$2.subtract(const Duration(minutes: 1)));
  final prayer = current != null && entry.prayerStatus[current]?.fard != true && !rests(now) ? current : null;

  final morning = entry.azkar['morning'] == true, evening = entry.azkar['evening'] == true;
  final sleep = entry.azkar['sleep'] == true;
  final task = entry.mainTask.trim().isNotEmpty && habits.contains('tasks');
  final stops = [
    for (final k in fardPrayers)
      if (k != prayer && !excused(k)) DayStop(StopKind.prayer, k, at: schedule.timeOf(k), done: entry.prayerStatus[k]?.fard == true),
    if (habits.contains('quran')) ...[
      if (morning || now.isBefore(schedule.dhuhr))
        DayStop(StopKind.azkar, 'morning', at: schedule.fajr.add(const Duration(minutes: 30)), done: morning),
      if (evening || now.isBefore(schedule.nextFajr))
        DayStop(StopKind.azkar, 'evening', at: schedule.asr.add(const Duration(minutes: 30)), done: evening),
      if (sleep || now.isBefore(schedule.nextFajr)) DayStop(StopKind.azkar, 'sleep', at: schedule.bedtime, done: sleep),
      if (entry.quranRead || !rests(schedule.maghrib.add(const Duration(minutes: 30))))
        DayStop(StopKind.quran, 'quran', at: schedule.maghrib.add(const Duration(minutes: 30)), done: entry.quranRead),
    ],
    for (final m in meetings)
      if (DateTime(m.at.year, m.at.month, m.at.day) == schedule.day) DayStop(StopKind.meeting, m.id, at: m.at, done: !m.at.isAfter(now), meeting: m),
    for (final m in moments) DayStop(StopKind.moment, m.id, at: m.at, done: true, moment: m),
  ]..sort((a, b) => a.at!.compareTo(b.at!));

  // Something done early belongs to what has been.
  bool past(DayStop s) => s.done || !s.at!.isAfter(now);
  return DayLine(
    [
      ...stops.where(past),
      if (task && (entry.mainTaskCompleted || gone)) DayStop(StopKind.task, 'task', done: entry.mainTaskCompleted),
    ],
    [
      if (task && !entry.mainTaskCompleted && !gone) const DayStop(StopKind.task, 'task'),
      ...stops.where((s) => !past(s)),
    ],
    prayer,
  );
}
