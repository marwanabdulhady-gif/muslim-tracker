import 'package:flutter/material.dart' show DateUtils;

import '../data/docs/heart.dart';
import '../data/docs/relatives.dart';
import '../data/docs/synced_doc.dart';
import '../models/daily_entry.dart';
import 'day_score.dart';
import 'screen_time.dart';

/// Something the app (or the AI coach) can do for the user after a tap.
class CoachAction {
  /// set_main_task | add_todo | enable_reminder | start_plan | open_section | plan_relative | none
  final String type;
  final String label;
  final String value;
  const CoachAction(this.type, this.label, this.value);

  bool get isNone => type == 'none' || type.isEmpty;

  CoachAction withLabel(String l) => CoachAction(type, l, value);

  Map<String, dynamic> toJson() => {'type': type, 'label': label, 'value': value};
  factory CoachAction.fromJson(Map<String, dynamic> j) =>
      CoachAction(j['type'] as String? ?? 'none', j['label'] as String? ?? '', j['value'] as String? ?? '');
}

/// One observation from the user's own numbers, with an optional next step.
class Insight {
  final String id; // stable per day, used to dismiss
  final String emoji;
  final String key; // l10n key of the sentence
  final Map<String, Object> args;
  final CoachAction? action; // label is an l10n key
  final int priority; // higher first
  const Insight(this.id, this.emoji, this.key, this.args, {this.action, this.priority = 1});
}

/// Rules that run on the phone, offline and free. [now] is "today".
List<Insight> findInsights({
  required List<DailyEntry> history,
  required DateTime now,
  HeartDoc heart = const HeartDoc(),
  RelativesDoc relatives = const RelativesDoc(),
  bool waterRemindersOn = false,
  bool prayerRemindersOn = false,
  ScreenTimeSnapshot? screenTime,
  int screenTimeLimitMinutes = 240,
  String? screenTimeText,
  String? screenLimitText,
  String? screenTopText,
}) {
  final today = DateUtils.dateOnly(now);
  final last7 = [for (var i = 1; i <= 7; i++) today.subtract(Duration(days: i))]; // the 7 days before today
  final entries = {for (final d in last7) d: HistoryRepo.onDay(history, d)};
  final logged = entries.values.whereType<DailyEntry>().toList();
  final out = <Insight>[];

  // 0. too much phone today — independent of journal history, so he hears it
  //    even on a day he has not logged anything yet.
  if (screenTime != null && screenTime.isOverLimit(screenTimeLimitMinutes)) {
    final top = screenTime.topApp;
    out.add(Insight(
      'screen_time',
      '📱',
      'insScreenMuch',
      {
        't': screenTimeText ?? '${screenTime.totalMinutes} minutes',
        'limit': screenLimitText ?? '$screenTimeLimitMinutes minutes',
        'app': top?.displayName ?? '',
        'at': screenTopText ?? (top == null ? '' : formatScreenDuration(top.foreground, arabic: false)),
      },
      action: const CoachAction('open_section', 'ocScreenWalk', 'fitness'),
      priority: 6,
    ));
  }

  if (logged.length < 3) {
    out.sort((a, b) => b.priority.compareTo(a.priority));
    return out; // too little journal history to say anything fair
  }

  // 1. the prayer most often missed
  String? worst;
  var worstMissed = 0;
  for (final k in fardPrayers) {
    final missed = logged.where((e) => e.prayerStatus[k]?.fard != true).length;
    if (missed > worstMissed) {
      worstMissed = missed;
      worst = k;
    }
  }
  if (worst != null && worstMissed >= 3) {
    out.add(Insight('prayer_$worst', '🕌', 'insPrayerMissed', {'p': worst, 'n': worstMissed},
        action: prayerRemindersOn ? null : const CoachAction('enable_reminder', 'insActRemindMe', 'prayers'), priority: 5));
  }

  // 2. full prayer streak to celebrate
  var streak = 0;
  for (final d in last7) {
    final e = entries[d];
    if (e != null && fardPrayers.every((k) => e.prayerStatus[k]?.fard == true)) {
      streak++;
    } else {
      break;
    }
  }
  if (streak >= 3) out.add(Insight('streak', '🔥', 'insPrayerStreak', {'n': streak}, priority: 4));

  // 3. Quran left for a few days
  var noQuran = 0;
  for (final d in last7) {
    final e = entries[d];
    if (e != null && !e.quranRead) {
      noQuran++;
    } else {
      break;
    }
  }
  if (noQuran >= 3) {
    out.add(Insight('quran', '📖', 'insQuranGap', {'n': noQuran},
        action: const CoachAction('open_section', 'insActOpenQuran', 'quran'), priority: 4));
  }

  // 4. water running low
  final water = logged.map((e) => e.waterIntake).fold<int>(0, (a, b) => a + b) / logged.length;
  if (water < 5) {
    out.add(Insight('water', '💧', 'insWaterLow', {'n': water == water.roundToDouble() ? '${water.round()}' : water.toStringAsFixed(1)},
        action: waterRemindersOn ? null : const CoachAction('enable_reminder', 'insActWaterNudges', 'water'), priority: 2));
  }

  // 5. the same task carried over three days or more
  final yesterday = entries[last7.first];
  final task = yesterday?.mainTask.trim() ?? '';
  if (task.isNotEmpty && yesterday?.mainTaskCompleted == false) {
    var days = 0;
    for (final d in last7) {
      final e = entries[d];
      if (e != null && e.mainTask.trim() == task && !e.mainTaskCompleted) {
        days++;
      } else {
        break;
      }
    }
    if (days >= 3) {
      out.add(Insight('task_split', '🧩', 'insTaskStuck', {'t': task, 'n': days},
          action: CoachAction('add_todo', 'insActFirstStep', task), priority: 3));
    }
  }

  // 6. mood is better on days you exercise
  final withSport = <double>[], without = <double>[];
  for (final d in last7) {
    final e = entries[d];
    final m = heart.avgScore(dayKey(d));
    if (e == null || m == 0) continue;
    (e.fitnessDuration > 0 ? withSport : without).add(m);
  }
  if (withSport.length >= 2 && without.length >= 2) {
    double avg(List<double> l) => l.reduce((a, b) => a + b) / l.length;
    if (avg(withSport) - avg(without) >= 0.5) {
      out.add(const Insight('mood_sport', '😊', 'insMoodSport', {},
          action: CoachAction('open_section', 'insActMove', 'fitness'), priority: 3));
    }
  }

  // 7. a living relative you haven't reached for two weeks
  final todayKey = dayKey(today);
  final alive = relatives.living;
  if (alive.isNotEmpty && !relatives.planOn(todayKey).isNotEmpty) {
    final who = relatives.whoToNudge(todayKey);
    if (who != null) {
      final last = relatives.lastContact(who.id);
      final gap = last == null ? null : today.difference(DateTime.parse(last)).inDays;
      if (gap == null || gap >= 14) {
        out.add(Insight('relative_${who.id}', '📞', gap == null ? 'insRelativeNever' : 'insRelativeGap', {'name': who.name, 'n': gap ?? 0},
            action: CoachAction('plan_relative', 'insActPlanToday', who.id), priority: 3));
      }
    }
  }

  out.sort((a, b) => b.priority.compareTo(a.priority));
  return out;
}
