import 'package:flutter/material.dart' show DateUtils;

import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'day_score.dart';

/// Arabic-Indic digits → 0-9, so dates match the numbers used everywhere else.
String westernDigits(String s) {
  const ar = '٠١٢٣٤٥٦٧٨٩';
  final b = StringBuffer();
  for (final r in s.runes) {
    final i = ar.indexOf(String.fromCharCode(r));
    b.write(i >= 0 ? '$i' : String.fromCharCode(r));
  }
  return b.toString();
}

/// One-letter weekday for tight grids (Arabic full names don't fit).
String shortWeekday(DateTime d, String lang, String Function(DateTime) fallback) {
  if (lang == 'ar') return const ['ن', 'ث', 'ر', 'خ', 'ج', 'س', 'ح'][d.weekday - 1];
  return fallback(d);
}

/// Which slice of time the journal is showing.
enum Period { day, week, month }

/// The week-start choices offered by the weekly engine. Saturday remains the
/// default so existing journals and printed pages keep their current shape.
enum WeekStartDay { saturday, sunday, monday }

/// First day of the week holding [d], in the chosen [start] convention.
DateTime weekStart(DateTime d, {WeekStartDay start = WeekStartDay.saturday}) {
  final day = DateUtils.dateOnly(d);
  final target = switch (start) {
    WeekStartDay.saturday => DateTime.saturday,
    WeekStartDay.sunday => DateTime.sunday,
    WeekStartDay.monday => DateTime.monday,
  };
  final back = (day.weekday - target) % 7;
  return day.subtract(Duration(days: back));
}

DateTime monthStart(DateTime d) => DateTime(d.year, d.month);

/// The calendar days of the [period] that holds [anchor].
List<DateTime> daysOf(Period period, DateTime anchor, {WeekStartDay start = WeekStartDay.saturday}) {
  switch (period) {
    case Period.day:
      return [DateUtils.dateOnly(anchor)];
    case Period.week:
      final s = weekStart(anchor, start: start);
      return List.generate(7, (i) => DateTime(s.year, s.month, s.day + i));
    case Period.month:
      final n = DateUtils.getDaysInMonth(anchor.year, anchor.month);
      return List.generate(n, (i) => DateTime(anchor.year, anchor.month, i + 1));
  }
}

/// Moves [anchor] one period back (-1) or forward (+1).
DateTime shiftPeriod(Period period, DateTime anchor, int by) {
  switch (period) {
    case Period.day:
      return DateTime(anchor.year, anchor.month, anchor.day + by);
    case Period.week:
      return DateTime(anchor.year, anchor.month, anchor.day + 7 * by);
    case Period.month:
      final m = DateTime(anchor.year, anchor.month + by);
      final last = DateUtils.getDaysInMonth(m.year, m.month);
      return DateTime(m.year, m.month, anchor.day.clamp(1, last));
  }
}

/// One line of the habit grid: how much of [key] was done on a day (0…1).
class HabitRow {
  final String key; // l10n key of the label
  final String emoji;
  final double Function(DailyEntry e) value;
  const HabitRow(this.key, this.emoji, this.value);
}

double _b(bool v) => v ? 1 : 0;

/// The habit grid rows for a role (adults: only the areas they track).
List<HabitRow> habitRows(UserRole role, {Set<String>? habits}) {
  double prayers(DailyEntry e) => fardPrayers.where((k) => e.prayerStatus[k]?.fard == true).length / 5;
  double azkar(DailyEntry e) => (_b(e.azkar['morning'] == true) + _b(e.azkar['evening'] == true)) / 2;
  double water(DailyEntry e) => (e.waterIntake / 8).clamp(0.0, 1.0);

  if (role == UserRole.child) {
    return [
      HabitRow('prayers', '🕌', prayers),
      HabitRow('quran', '📖', (e) => _b(e.quranRead)),
      HabitRow('azkarShort', '🌅', azkar),
      HabitRow('row_activities', '⭐', (e) {
        final n = kidActivityKeys.where((k) => e.roleSpecificTasks[k] == true).length;
        return n / kidActivityKeys.length;
      }),
      HabitRow('water', '💧', water),
    ];
  }

  bool on(String h) => habits == null || habits.contains(h);
  return [
    HabitRow('prayers', '🕌', prayers),
    if (on('quran')) HabitRow('quran', '📖', (e) => _b(e.quranRead)),
    if (on('quran')) HabitRow('azkarShort', '🌅', azkar),
    if (on('tasks')) HabitRow('row_task', '🎯', (e) => _b(e.mainTaskCompleted)),
    if (on('household') && role == UserRole.adultFemale)
      HabitRow('household', '🏡', (e) {
        final n = householdKeys.where((k) => e.roleSpecificTasks[k] == true).length;
        return (n / 3).clamp(0.0, 1.0);
      }),
    if (on('parents')) HabitRow('silatRahim', '🤝', (e) => _b(e.silatRahim)),
    if (on('knowledge')) HabitRow('row_knowledge', '📚', (e) => _b(e.knowledgeCompleted)),
    if (on('fitness')) HabitRow('fitness', '🏃', (e) => (e.fitnessDuration / 30).clamp(0.0, 1.0)),
    if (on('water')) HabitRow('water', '💧', water),
  ];
}

/// Totals for a run of days (a week or a month).
class PeriodSummary {
  final List<DateTime> days;
  final Map<DateTime, DailyEntry> entries; // only days that have a page
  final Map<DateTime, DayScore> scores;

  PeriodSummary._(this.days, this.entries, this.scores);

  factory PeriodSummary.of(List<DateTime> days, List<DailyEntry> history, UserRole role, {Set<String>? habits}) {
    final entries = <DateTime, DailyEntry>{};
    final scores = <DateTime, DayScore>{};
    for (final d in days) {
      final e = HistoryRepo.onDay(history, d);
      if (e == null) continue;
      entries[d] = e;
      scores[d] = DayScore.of(e, role, habits: habits);
    }
    return PeriodSummary._(days, entries, scores);
  }

  /// Days up to and including today (future days don't count against you).
  int get elapsedDays {
    final today = DateUtils.dateOnly(DateTime.now());
    return days.where((d) => !d.isAfter(today)).length;
  }

  int get loggedDays => entries.length;

  /// Average of the days so far (an empty day counts as 0%).
  int get avgPercent {
    final n = elapsedDays;
    if (n == 0) return 0;
    return (scores.values.fold<int>(0, (a, s) => a + s.percent) / n).round();
  }

  int get fardDone => scores.values.fold(0, (a, s) => a + s.fardDone);
  int get fardPossible => elapsedDays * 5;
  int get hasanat => scores.values.fold(0, (a, s) => a + s.hasanat);
  int get quranPages => entries.values.fold(0, (a, e) => a + e.quranPages);
  int get quranDays => entries.values.where((e) => e.quranRead).length;
  int get azkarDone => entries.values.fold(0, (a, e) => a + (e.azkar['morning'] == true ? 1 : 0) + (e.azkar['evening'] == true ? 1 : 0));
  int get fitnessMinutes => entries.values.fold(0, (a, e) => a + e.fitnessDuration);
  int get waterCups => entries.values.fold(0, (a, e) => a + e.waterIntake);
  int get salawat => entries.values.fold(0, (a, e) => a + e.salawatCount);
  int get stars => scores.values.fold(0, (a, s) => a + s.stars);
  int get tasksDone => entries.values.where((e) => e.mainTask.trim().isNotEmpty && e.mainTaskCompleted).length;
  int get tasksSet => entries.values.where((e) => e.mainTask.trim().isNotEmpty).length;

  /// Days with at least half of the day done.
  int get goodDays => scores.values.where((s) => s.progress >= 0.5).length;

  /// The fullest day (null when nothing logged).
  DateTime? get bestDay {
    DateTime? best;
    var top = -1;
    scores.forEach((d, s) {
      if (s.percent > top) {
        top = s.percent;
        best = d;
      }
    });
    return top <= 0 ? null : best;
  }

  /// Longest run of consecutive days with every fard prayer logged.
  int get fullPrayerStreak {
    var run = 0, best = 0;
    for (final d in days) {
      if ((scores[d]?.fardDone ?? 0) == 5) {
        run++;
        if (run > best) best = run;
      } else {
        run = 0;
      }
    }
    return best;
  }

  double progressOn(DateTime d) => scores[d]?.progress ?? 0;

  /// Share of logged days a habit row was done (0…1, over elapsed days).
  double rowRate(HabitRow row) {
    final n = elapsedDays;
    if (n == 0) return 0;
    return entries.values.fold<double>(0, (a, e) => a + row.value(e)) / n;
  }

  /// Reflections written in the period, newest first.
  List<MapEntry<DateTime, String>> get reflections => [
        for (final d in days.reversed)
          if ((entries[d]?.reflection ?? '').trim().isNotEmpty) MapEntry(d, entries[d]!.reflection.trim()),
      ];
}
