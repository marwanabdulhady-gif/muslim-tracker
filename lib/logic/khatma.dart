import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/daily_entry.dart';
import 'day_score.dart';

const mushafPages = 604;

/// First page of each juz in the standard Madani mushaf.
const juzStartPage = [
  1, 22, 42, 62, 82, 102, 121, 142, 162, 182, 201, 222, 242, 262, 282, //
  302, 322, 342, 362, 382, 402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
];

int juzOfPage(int page) {
  var j = 1;
  for (var i = 0; i < juzStartPage.length; i++) {
    if (page >= juzStartPage[i]) j = i + 1;
  }
  return j;
}

/// A plan to finish the Quran: start date, number of days, start page.
class KhatmaPlan {
  final DateTime start;
  final int days;
  final int startPage;
  const KhatmaPlan({required this.start, required this.days, required this.startPage});

  Map<String, dynamic> toMap() => {'start': start.toIso8601String(), 'days': days, 'startPage': startPage};

  static KhatmaPlan? fromMap(dynamic m) {
    if (m is! Map) return null;
    try {
      return KhatmaPlan(
        start: DateTime.parse(m['start'] as String),
        days: m['days'] as int,
        startPage: m['startPage'] as int,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Where the reader is in the plan on a given day.
class KhatmaProgress {
  final int currentPage; // last page read (0 = not started)
  final int todayPages;
  final int todayGoal;
  final int daysLeft;
  final bool finished;
  const KhatmaProgress({
    required this.currentPage,
    required this.todayPages,
    required this.todayGoal,
    required this.daysLeft,
    required this.finished,
  });

  double get overall => (currentPage / mushafPages).clamp(0.0, 1.0);
  double get today => todayGoal == 0 ? 1 : (todayPages / todayGoal).clamp(0.0, 1.0);
  int get juz => juzOfPage(currentPage.clamp(1, mushafPages));
}

final khatmaPlanProvider = StateNotifierProvider<KhatmaPlanNotifier, KhatmaPlan?>((ref) => KhatmaPlanNotifier());

class KhatmaPlanNotifier extends StateNotifier<KhatmaPlan?> {
  KhatmaPlanNotifier() : super(KhatmaPlan.fromMap(Hive.box('settings').get('khatma')));

  void set(KhatmaPlan? plan) {
    state = plan;
    plan == null ? Hive.box('settings').delete('khatma') : Hive.box('settings').put('khatma', plan.toMap());
  }
}

/// Progress computed from the pages logged each day since the plan started.
/// Today's portion = remaining pages ÷ remaining days, recalculated daily so a
/// missed day is spread gently over the rest of the plan.
KhatmaProgress computeKhatma(KhatmaPlan plan, List<DailyEntry> history, DailyEntry live, DateTime day) {
  final start = DateTime(plan.start.year, plan.start.month, plan.start.day);
  final d = DateTime(day.year, day.month, day.day);
  var before = 0;
  final seen = <String>{};
  for (final e in history) {
    final date = HistoryRepo.dateOf(e);
    if (date == null) continue;
    final key = '${date.year}-${date.month}-${date.day}';
    if (!seen.add(key)) continue; // one entry per day
    if (!date.isBefore(start) && date.isBefore(d)) before += e.quranPages;
  }
  final todayPages = live.quranPages;
  final pageBeforeToday = (plan.startPage - 1 + before).clamp(0, mushafPages);
  final current = (pageBeforeToday + todayPages).clamp(0, mushafPages);
  final elapsed = d.difference(start).inDays;
  final daysLeft = (plan.days - elapsed).clamp(1, plan.days);
  final remainingAtStartOfDay = mushafPages - pageBeforeToday;
  final goal = remainingAtStartOfDay <= 0 ? 0 : (remainingAtStartOfDay / daysLeft).ceil();
  return KhatmaProgress(
    currentPage: current,
    todayPages: todayPages,
    todayGoal: goal,
    daysLeft: daysLeft,
    finished: current >= mushafPages,
  );
}
