import 'package:flutter/material.dart' show DateUtils;

import '../data/docs/heart.dart';
import '../data/docs/relatives.dart';
import '../data/docs/synced_doc.dart';
import '../l10n/app_localizations.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../services/ai_coach.dart';
import 'day_score.dart';
import 'dialect_profile.dart';
import 'insights.dart';
import 'period_summary.dart';
import 'screen_time.dart';

/// Verified texts the offline coach quotes (same list the AI coach may use).
const coachQuotes = [
  '«إنما الأعمال بالنيات، وإنما لكل امرئ ما نوى» (متفق عليه)',
  '«أحب الأعمال إلى الله أدومها وإن قل» (متفق عليه)',
  '«المؤمن القوي خير وأحب إلى الله من المؤمن الضعيف، وفي كلٍّ خير» (رواه مسلم)',
  '﴿فَاذْكُرُونِي أَذْكُرْكُمْ﴾ (البقرة: 152)',
  '﴿إِنَّ مَعَ الْعُسْرِ يُسْرًا﴾ (الشرح: 6)',
  '﴿لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا﴾ (البقرة: 286)',
];

/// The questions the coach answers without AI, from the user's own numbers.
const coachPresets = ['week', 'busy', 'fajr', 'today', 'quran', 'down', 'family', 'screen'];

/// Everything the offline coach looks at.
class CoachData {
  final List<DailyEntry> history;
  final UserRole role;
  final DateTime now;
  final Set<String>? habits;
  final HeartDoc heart;
  final RelativesDoc relatives;
  final AppLocalizations l10n;

  /// Today's on-device screen time, when Android has granted access.
  final ScreenTimeSnapshot? screenTime;
  final int screenTimeLimitMinutes;

  /// Spoken register from the user's city (خريطة/مدينة → لهجة المرشد).
  final DialectProfile? dialect;

  const CoachData({
    required this.history,
    required this.role,
    required this.now,
    required this.l10n,
    this.habits,
    this.heart = const HeartDoc(),
    this.relatives = const RelativesDoc(),
    this.screenTime,
    this.screenTimeLimitMinutes = 240,
    this.dialect,
  });

  String t(String k, [Map<String, Object> a = const {}]) => a.isEmpty ? l10n.get(k) : l10n.fmt(k, a);
  DateTime get today => DateUtils.dateOnly(now);
  DailyEntry? get todayEntry => HistoryRepo.onDay(history, today);
  PeriodSummary get last7 => PeriodSummary.of([for (var i = 7; i >= 1; i--) today.subtract(Duration(days: i))], history, role, habits: habits);
  String screenDuration(Duration d) =>
      formatScreenDuration(d, arabic: l10n.locale.languageCode == 'ar');
  List<Insight> get insights {
    final snap = screenTime;
    return findInsights(
      history: history,
      now: now,
      heart: heart,
      relatives: relatives,
      screenTime: snap,
      screenTimeLimitMinutes: screenTimeLimitMinutes,
      screenTimeText: snap == null ? null : screenDuration(snap.total),
      screenLimitText: screenDuration(Duration(minutes: screenTimeLimitMinutes)),
      screenTopText: snap?.topApp == null ? null : screenDuration(snap!.topApp!.foreground),
    );
  }
  int pick(int n) => n == 0 ? 0 : today.difference(DateTime(today.year)).inDays % n; // changes daily
}

/// Answers a preset question offline.
CoachReply answerPreset(String id, CoachData d) {
  switch (id) {
    case 'week':
      final s = d.last7;
      if (s.loggedDays < 2) return CoachReply(d.t('ocWeekEmpty'), const []);
      final rows = habitRows(d.role, habits: d.habits);
      final rated = [for (final r in rows) (r, s.rowRate(r))]..sort((a, b) => a.$2.compareTo(b.$2));
      final best = rated.last, weakest = rated.first;
      final lines = [
        d.t('ocWeekScore', {'p': s.avgPercent, 'f': s.fardDone, 'fp': s.fardPossible}),
        d.t('ocWeekBest', {'h': d.t(best.$1.key), 'p': (best.$2 * 100).round()}),
        if (weakest.$2 < 0.6) d.t('ocWeekWeak', {'h': d.t(weakest.$1.key), 'p': (weakest.$2 * 100).round()}),
        coachQuotes[1],
      ];
      return CoachReply(lines.join('\n'), [
        if (weakest.$2 < 0.6) _actionFor(weakest.$1.key, d),
      ].whereType<CoachAction>().toList());
    case 'busy':
      return CoachReply(d.t('ocBusy'), [
        CoachAction('add_todo', d.t('ocBusyTodo'), d.t('ocBusyTodo')),
        const CoachAction('enable_reminder', '', 'prayers').withLabel(d.t('insActRemindMe')),
      ]);
    case 'fajr':
      final s = d.last7;
      final fajr = s.entries.values.where((e) => e.prayerStatus['fajr']?.fard == true).length;
      return CoachReply('${d.t('ocFajrCount', {'n': fajr, 'm': s.loggedDays})}\n${d.t('ocFajrTips')}', [
        CoachAction('add_todo', d.t('ocFajrTodo'), d.t('ocFajrTodo')),
        const CoachAction('enable_reminder', '', 'prayers').withLabel(d.t('insActRemindMe')),
      ]);
    case 'today':
      final e = d.todayEntry;
      final missing = <String>[];
      final fard = e == null ? 0 : fardPrayers.where((k) => e.prayerStatus[k]?.fard == true).length;
      if (fard < 5) missing.add(d.t('ocTodayPrayers', {'n': 5 - fard}));
      if (e == null || !e.quranRead) missing.add(d.t('ocTodayQuran'));
      if (e == null || e.mainTask.trim().isEmpty) missing.add(d.t('ocTodayTask'));
      if ((e?.waterIntake ?? 0) < 8) missing.add(d.t('ocTodayWater', {'n': 8 - (e?.waterIntake ?? 0)}));
      if (missing.isEmpty) return CoachReply(d.t('ocTodayDone'), const []);
      return CoachReply('${d.t('ocTodayIntro')}\n• ${missing.take(3).join('\n• ')}', [
        if (e == null || e.mainTask.trim().isEmpty) const CoachAction('open_section', '', 'tasks').withLabel(d.t('ocSetTask')),
        if (e == null || !e.quranRead) const CoachAction('open_section', '', 'quran').withLabel(d.t('insActOpenQuran')),
      ]);
    case 'quran':
      final s = d.last7;
      final avg = s.loggedDays == 0 ? 0.0 : s.quranPages / s.loggedDays;
      final next = avg < 1 ? 1 : avg.round() + 1;
      return CoachReply(d.t('ocQuran', {'a': avg.toStringAsFixed(avg == avg.roundToDouble() ? 0 : 1), 'n': next}), [
        CoachAction('add_todo', d.t('ocQuranTodo', {'n': next}), d.t('ocQuranTodo', {'n': next})),
        const CoachAction('open_section', '', 'quran').withLabel(d.t('insActOpenQuran')),
      ]);
    case 'down':
      return CoachReply('${d.t('ocDown')}\n«اللهم إني أعوذ بك من الهم والحزن» (رواه البخاري)\n${coachQuotes[4]}', [
        const CoachAction('open_section', '', 'niyyah').withLabel(d.t('niyyahTitle')),
        const CoachAction('open_section', '', 'mood').withLabel(d.t('moodTracker')),
      ]);
    case 'family':
      final who = d.relatives.whoToNudge(dayKey(d.today));
      if (who == null) {
        return CoachReply(d.t('ocFamilyNone'), [const CoachAction('open_section', '', 'parents').withLabel(d.t('addRelative'))]);
      }
      return CoachReply(d.t('ocFamily', {'name': who.name}), [
        CoachAction('plan_relative', d.t('insActPlanToday'), who.id),
      ]);
    case 'screen':
      final snap = d.screenTime;
      if (snap == null || !snap.isReady) {
        return CoachReply(d.t('ocScreenNoAccess'), [
          CoachAction('open_usage_settings', d.t('screenTimeAllow'), ''),
        ]);
      }
      final t = d.screenDuration(snap.total);
      final limit = d.screenDuration(Duration(minutes: d.screenTimeLimitMinutes));
      if (!snap.isOverLimit(d.screenTimeLimitMinutes)) {
        return CoachReply(d.t('ocScreenOk', {'t': t, 'limit': limit}), const []);
      }
      final top = snap.topApp;
      return CoachReply(
        d.t('ocScreenMuch', {
          't': t,
          'limit': limit,
          'app': top?.displayName ?? '',
          'at': top == null ? '' : d.screenDuration(top.foreground),
        }),
        [CoachAction('open_section', d.t('ocScreenWalk'), 'fitness')],
      );
    default:
      return CoachReply(d.t('ocUnknown'), const []);
  }
}

CoachAction? _actionFor(String rowKey, CoachData d) => switch (rowKey) {
      'prayers' => const CoachAction('enable_reminder', '', 'prayers').withLabel(d.t('insActRemindMe')),
      'quran' => const CoachAction('open_section', '', 'quran').withLabel(d.t('insActOpenQuran')),
      'water' => const CoachAction('enable_reminder', '', 'water').withLabel(d.t('insActWaterNudges')),
      'fitness' => const CoachAction('enable_reminder', '', 'exercise').withLabel(d.t('ocMoveReminder')),
      'silatRahim' => const CoachAction('open_section', '', 'parents').withLabel(d.t('ocOpenFamily')),
      _ => null,
    };

/// Today's message, written on the phone: the most useful thing for this
/// time of day, from the insights and today's page.
DailyNudge offlineNudge(CoachData d, {bool useInsights = true}) {
  final h = d.now.hour;
  final e = d.todayEntry;
  final ins = useInsights ? d.insights : const <Insight>[];
  if (ins.isNotEmpty) {
    final i = ins.first;
    final args = {...i.args};
    if (args['p'] is String) args['p'] = d.t(args['p'] as String);
    return DailyNudge(
      title: d.t('ocNudgeNoticed'),
      body: d.l10n.fmt(i.key, args),
      notifyAt: h < 17 ? '17:30' : (h < 21 ? '21:00' : ''),
      action: i.action == null ? null : CoachAction(i.action!.type, d.t(i.action!.label), i.action!.value),
    );
  }
  if (h < 12) {
    return DailyNudge(
      title: d.t('ocNudgeMorningT'),
      body: d.t(['ocNudgeMorning1', 'ocNudgeMorning2', 'ocNudgeMorning3'][d.pick(3)]),
      notifyAt: '13:00',
      action: (e == null || e.mainTask.trim().isEmpty) ? CoachAction('open_section', d.t('ocSetTask'), 'tasks') : null,
    );
  }
  if (h < 18) {
    return DailyNudge(
      title: d.t('ocNudgeNoonT'),
      body: d.t(['ocNudgeNoon1', 'ocNudgeNoon2', 'ocNudgeNoon3'][d.pick(3)]),
      notifyAt: '18:30',
      action: CoachAction('open_section', d.t('insActOpenQuran'), 'quran'),
    );
  }
  return DailyNudge(
    title: d.t('ocNudgeNightT'),
    body: d.t(['ocNudgeNight1', 'ocNudgeNight2', 'ocNudgeNight3'][d.pick(3)]),
    notifyAt: h < 21 ? '21:30' : '',
    action: CoachAction('open_section', d.t('reflection'), 'reflection'),
  );
}

/// The week's review, written on the phone from the week's numbers.
WeeklyReview offlineReview(CoachData d, DateTime weekStartDay) {
  final days = daysOf(Period.week, weekStartDay);
  final s = PeriodSummary.of(days, d.history, d.role, habits: d.habits);
  final rows = habitRows(d.role, habits: d.habits);
  final rated = [for (final r in rows) (r, s.rowRate(r))]..sort((a, b) => b.$2.compareTo(a.$2));
  final wins = <String>[
    d.t('orFard', {'f': s.fardDone, 'fp': s.fardPossible}),
    if (rated.isNotEmpty && rated.first.$2 > 0) d.t('orBest', {'h': d.t(rated.first.$1.key), 'p': (rated.first.$2 * 100).round()}),
    if (s.quranPages > 0) d.t('orQuran', {'n': s.quranPages}),
    if (s.fullPrayerStreak >= 2) d.t('orStreak', {'n': s.fullPrayerStreak}),
  ].take(3).toList();
  final weak = rated.reversed.where((r) => r.$2 < 0.6).take(2).toList();
  final focus = [for (final w in weak) d.t('orFocus', {'h': d.t(w.$1.key), 'p': (w.$2 * 100).round()})];
  final goalFor = {
    'prayers': 'orGoalPrayers',
    'quran': 'orGoalQuran',
    'azkarShort': 'orGoalAzkar',
    'row_task': 'orGoalTask',
    'water': 'orGoalWater',
    'fitness': 'orGoalFitness',
    'silatRahim': 'orGoalFamily',
    'row_knowledge': 'orGoalKnowledge',
  };
  final goals = <({String text, String area})>[
    for (final w in rated.reversed)
      if (goalFor[w.$1.key] != null) (text: d.t(goalFor[w.$1.key]!), area: w.$1.key),
  ].take(3).toList();
  return WeeklyReview(
    title: d.t(s.avgPercent >= 70 ? 'orTitleGreat' : (s.avgPercent >= 40 ? 'orTitleGood' : 'orTitleStart')),
    wins: wins,
    focus: focus,
    goals: goals,
    closing: coachQuotes[d.pick(coachQuotes.length)],
  );
}
