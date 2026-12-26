/// Cycle care — a gentle layer under the woman's month. Pure logic, no
/// Flutter, no Hive, no clock: every function takes the day it should judge.
///
/// ## Why it is built this way (research, not taste)
///
/// **1. No "normal cycle", no "late", no red.** Menstrual apps assume a
/// textbook 28–35 day cycle and call anything else *late* or *abnormal*.
/// For the many women whose cycle is simply irregular (PCOS is common) that
/// is the moment the app stops being helpful and starts being a verdict. The
/// design research recommendation was explicit: show **the date she last
/// logged** rather than "period in 9 days", and let her draw her own
/// conclusion. So there is no `isLate`, no `isAbnormal`, no red state in
/// this file — a test enforces it.
///
/// **2. The message *is* the intervention.** A 2026 study of 261 women found
/// self-compassion mediates the link between negative menstrual attitudes
/// and PMS severity: harsher self-attitude → worse symptoms, and
/// self-compassion approaches measurably reduce the distress. So the daily
/// line here is not decoration — it is the feature.
///
/// **3. The partner matters, and we can help without preaching.** In the
/// PMS-and-relationships literature, women with an accepting, supportive
/// partner moved toward awareness and self-care, while women with an
/// unsupportive partner moved toward self-blame and self-pathologising. Couples
/// work raised self-care from 9% to 58% and partner awareness from 19% to
/// 84%. So, for a married or engaged woman, this file hands her one kind
/// sentence she can say and one small concrete thing he can do — never a
/// lecture at him, never a blame at her.
///
/// **4. Never pathologising.** Words like "hormones", "irritable", "crazy",
/// "out of control" are exactly the language women reported being hurt by.
/// The forbidden list at the bottom of this file is asserted in the tests.
///
/// **5. Grounded, gently.** In fiqh the menstruating woman is *not* najis —
/// her body, sweat and clothes are pure; the impurity is the blood alone.
/// Prayer is lifted in these days and **there is no making it up**, dhikr and
/// dua stay open by agreement, and she is rewarded for complying. That is the
/// opposite of guilt, so it is said plainly. No medical claims anywhere: this
/// is a reminder, not advice.
library;

import 'package:flutter/foundation.dart';

/// Local day key, identical in shape to [dayKey] used across the app
/// ("2026-12-25") so the two can never disagree about what a day is.
String cycleDayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime cycleDateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Parse a "yyyy-MM-dd" key back to a date; null when it is not one.
DateTime? parseCycleDay(String key) {
  final p = key.split('-');
  if (p.length != 3) return null;
  final y = int.tryParse(p[0]), m = int.tryParse(p[1]), d = int.tryParse(p[2]);
  if (y == null || m == null || d == null) return null;
  if (m < 1 || m > 12 || d < 1 || d > 31) return null;
  return DateTime(y, m, d);
}

/// Where she is today — derived only from what **she** logged.
enum CyclePhase {
  /// Nothing logged yet. Not an error, not a nudge — just empty.
  untracked,

  /// A day she marked as part of her period.
  period,

  /// The first days after it ends, when the body is recovering.
  after,

  /// An ordinary day.
  usual,
}

extension CyclePhaseX on CyclePhase {
  String get id => name;
}

/// What she has told the app. Local, private, never synced, never scored.
@immutable
class CycleLog {
  const CycleLog({this.days = const <String>{}, this.gentleHeadsUp = true});

  /// Day keys she marked as period days.
  final Set<String> days;

  /// Opt-in soft heads-up near the usual time. Off is a valid choice.
  final bool gentleHeadsUp;

  static const empty = CycleLog();

  bool get isEmpty => days.isEmpty;

  bool isPeriodDay(DateTime day) => days.contains(cycleDayKey(day));

  /// Logged days, sorted oldest first.
  List<DateTime> sortedDays() {
    final out = <DateTime>[];
    for (final k in days) {
      final d = parseCycleDay(k);
      if (d != null) out.add(d);
    }
    out.sort();
    return out;
  }

  /// The days a period *started*: a logged day whose previous day is not
  /// logged. Gaps of a single day inside one period are treated as the same
  /// period only if they touch, so we do not invent anything.
  List<DateTime> periodStarts() {
    final ds = sortedDays();
    final out = <DateTime>[];
    for (var i = 0; i < ds.length; i++) {
      final prev = i == 0 ? null : ds[i - 1];
      if (prev == null || ds[i].difference(prev).inDays > 1) out.add(ds[i]);
    }
    return out;
  }

  CycleLog toggle(DateTime day) {
    final next = Set<String>.from(days);
    final k = cycleDayKey(day);
    next.contains(k) ? next.remove(k) : next.add(k);
    return CycleLog(days: next, gentleHeadsUp: gentleHeadsUp);
  }

  CycleLog setDay(DateTime day, bool on) {
    final next = Set<String>.from(days);
    final k = cycleDayKey(day);
    if (on) {
      next.add(k);
    } else {
      next.remove(k);
    }
    return CycleLog(days: next, gentleHeadsUp: gentleHeadsUp);
  }

  CycleLog copyWith({Set<String>? days, bool? gentleHeadsUp}) => CycleLog(
        days: days ?? this.days,
        gentleHeadsUp: gentleHeadsUp ?? this.gentleHeadsUp,
      );

  Map<String, dynamic> toJson() => {
        'days': (days.toList()..sort()),
        'gentleHeadsUp': gentleHeadsUp,
      };

  factory CycleLog.fromJson(Map<String, dynamic> j) {
    final raw = j['days'];
    final out = <String>{};
    if (raw is List) {
      for (final e in raw) {
        if (e is String && parseCycleDay(e) != null) out.add(e);
      }
    }
    return CycleLog(days: out, gentleHeadsUp: j['gentleHeadsUp'] != false);
  }
}

/// How long the gentle "just after" window lasts. A convention for the copy,
/// not a medical statement.
const cycleAfterDays = 7;

/// The last logged period day on or before [day], or null if there is none.
DateTime? lastPeriodDayOnOrBefore(CycleLog log, DateTime day) {
  final d = cycleDateOnly(day);
  DateTime? best;
  for (final x in log.sortedDays()) {
    if (!x.isAfter(d)) best = x;
  }
  return best;
}

/// Whole days since the last logged period day. Null when nothing is logged —
/// and that null is shown as "not logged yet", never as a problem.
int? daysSinceLastPeriod(CycleLog log, DateTime day) {
  final last = lastPeriodDayOnOrBefore(log, day);
  if (last == null) return null;
  return cycleDateOnly(day).difference(last).inDays;
}

/// Which day of the current period [day] is (1-based), or null when [day] is
/// not a logged period day.
int? dayOfPeriod(CycleLog log, DateTime day) {
  final d = cycleDateOnly(day);
  if (!log.isPeriodDay(d)) return null;
  var n = 1;
  var cursor = d;
  while (true) {
    final prev = cursor.subtract(const Duration(days: 1));
    if (!log.isPeriodDay(prev)) break;
    n++;
    cursor = prev;
    if (n > 30) break; // safety: never loop forever on bad data
  }
  return n;
}

/// Where she is today, from her own log only.
CyclePhase cyclePhaseOn(CycleLog log, DateTime day) {
  if (log.isEmpty) return CyclePhase.untracked;
  final d = cycleDateOnly(day);
  if (log.isPeriodDay(d)) return CyclePhase.period;
  final since = daysSinceLastPeriod(log, d);
  if (since == null) {
    // She has logged days, but all of them are in the future (a mis-tap, or a
    // cycle that began later). Treat it as an ordinary day, not an error.
    return CyclePhase.usual;
  }
  if (since >= 1 && since <= cycleAfterDays) return CyclePhase.after;
  return CyclePhase.usual;
}

/// The usual gap between her periods, but **only** if she has logged at least
/// two starts and the gaps are plausible (15–90 days). Otherwise null — and
/// null simply means we stay quiet. We never call a cycle irregular.
int? usualGapDays(CycleLog log) {
  final starts = log.periodStarts();
  if (starts.length < 2) return null;
  final gaps = <int>[];
  for (var i = 1; i < starts.length; i++) {
    final g = starts[i].difference(starts[i - 1]).inDays;
    if (g >= 15 && g <= 90) gaps.add(g);
  }
  if (gaps.isEmpty) return null;
  var sum = 0;
  for (final g in gaps) {
    sum += g;
  }
  return (sum / gaps.length).round();
}

/// The next time it *might* start — deliberately nullable and deliberately
/// hedged in the UI. Never used to say she is late.
DateTime? maybeNextStart(CycleLog log) {
  final gap = usualGapDays(log);
  final starts = log.periodStarts();
  if (gap == null || starts.isEmpty) return null;
  return starts.last.add(Duration(days: gap));
}

/// True when it *might* be close — only if she asked for the heads-up.
/// The UI wording is «ممكن يكون قريب — مش أكيد» and nothing more.
bool maybeNearStart(CycleLog log, DateTime day, {int withinDays = 3}) {
  if (!log.gentleHeadsUp) return false;
  if (log.isEmpty) return false;
  final next = maybeNextStart(log);
  if (next == null) return false;
  final d = cycleDateOnly(day);
  if (log.isPeriodDay(d)) return false; // already on — no heads-up needed
  final diff = next.difference(d).inDays;
  // Only *before* the expected day. After it, we say nothing at all — that is
  // exactly where other apps start saying "late".
  return diff >= 0 && diff <= withinDays;
}

/// A stable index for [key] in [0, length) — the same all day, different
/// tomorrow. No randomness, so the copy does not flicker on rebuild.
int stableIndex(String key, int length) {
  if (length <= 0) return 0;
  var h = 0;
  for (final c in key.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return h % length;
}

// ---------------------------------------------------------------- the words

/// Kind lines for each phase, as l10n keys. Rotated by the date so they are
/// stable within a day and fresh the next.
const cyclePeriodLines = <String>[
  'cycleP1',
  'cycleP2',
  'cycleP3',
  'cycleP4',
  'cycleP5',
];

const cycleAfterLines = <String>[
  'cycleA1',
  'cycleA2',
  'cycleA3',
  'cycleA4',
];

const cycleUsualLines = <String>[
  'cycleU1',
  'cycleU2',
  'cycleU3',
  'cycleU4',
];

const cycleUntrackedLines = <String>[
  'cycleN1',
  'cycleN2',
  'cycleN3',
];

/// The one kind line for today. Deterministic, never random, never a scold.
String cycleLineKeyFor(CyclePhase phase, DateTime day) {
  final k = cycleDayKey(day);
  switch (phase) {
    case CyclePhase.period:
      return cyclePeriodLines[stableIndex(k, cyclePeriodLines.length)];
    case CyclePhase.after:
      return cycleAfterLines[stableIndex(k, cycleAfterLines.length)];
    case CyclePhase.usual:
      return cycleUsualLines[stableIndex(k, cycleUsualLines.length)];
    case CyclePhase.untracked:
      return cycleUntrackedLines[stableIndex(k, cycleUntrackedLines.length)];
  }
}

/// The small, optional body-care steps for these days. No medical claims —
/// «دي تذكيرات بسيطة مش نصيحة طبية» is printed with them.
const cycleCareSteps = <({String id, String emoji, String key})>[
  (id: 'water', emoji: '💧', key: 'cycleStepWater'),
  (id: 'warmth', emoji: '🔥', key: 'cycleStepWarmth'),
  (id: 'rest', emoji: '😴', key: 'cycleStepRest'),
  (id: 'gentle', emoji: '🚶', key: 'cycleStepGentle'),
  (id: 'food', emoji: '🍲', key: 'cycleStepFood'),
  (id: 'quiet', emoji: '🤍', key: 'cycleStepQuiet'),
];

/// What stays open in worship during these days — by agreement of the
/// scholars, and said without hedging: dhikr, dua, istighfar, sadaqa,
/// listening to the Qur'an. And prayer is lifted with no making-up.
const cycleWorshipTiles = <({String id, String emoji, String key})>[
  (id: 'dhikr', emoji: '📿', key: 'cycleDhikr'),
  (id: 'dua', emoji: '🤲', key: 'cycleDua'),
  (id: 'istighfar', emoji: '🌿', key: 'cycleIstighfar'),
  (id: 'sadaqa', emoji: '🎁', key: 'cycleSadaqa'),
  (id: 'listen', emoji: '🎧', key: 'cycleListen'),
];

/// Ready sentences she can say to him — because in the research the couples
/// that did better were the ones who could *name* the moment out loud without
/// anyone being blamed. She never has to use them.
const cycleSayLines = <String>['cycleSay1', 'cycleSay2', 'cycleSay3'];

/// Small, concrete things he can do. Research: partners said they wanted to
/// help and did not know how; "do something small" beat "be more supportive".
const cycleHeLines = <String>['cycleHe1', 'cycleHe2', 'cycleHe3'];

/// Whether to show the partner block at all. Married **or engaged** — she
/// asked for both — and never shown to a child or a man's profile.
bool showPartnerBlock({required bool married, required bool engaged}) => married || engaged;

/// The kind closing line under the load of the day (home, kids, work).
/// «النهارده مش لازم كل حاجة» — said once, plainly.
String cycleLoadKeyFor({required bool hasKids, required bool hasWork}) {
  if (hasKids && hasWork) return 'cycleLoadBoth';
  if (hasKids) return 'cycleLoadKids';
  if (hasWork) return 'cycleLoadWork';
  return 'cycleLoadPlain';
}

/// Words that must never reach her screen. The tests read this list and scan
/// the Arabic copy, so a future "helpful" edit cannot slip one in.
const cycleForbiddenWords = <String>[
  'هرمونات',
  'هرمون',
  'متعصبة',
  'عصبية',
  'مزاجك وحش',
  'مجنونة',
  'غريبة',
  'متأخرة',
  'تأخرت',
];

/// Words that must never appear **at all** — not even denied, not even to
/// comfort her.
///
/// «نجسة» is a slur in Arabic custom. Telling a woman «إنتِ مش نجسة» still puts
/// the word in front of her eyes and in her mouth, and the word itself is the
/// insult — the denial does not take it back. So this list is checked with no
/// negation exemption whatsoever, and the copy says the affirmative instead:
/// «بدنك طاهر». Same for the English words below.
const cycleAlwaysForbidden = <String>[
  'نجسة',
  'نجس',
  'نجاسة',
  'قذرة',
  'قذر',
  'وسخة',
  'وسخ',
  'رجسة',
];

/// Words that must never reach her screen in English either.
const cycleForbiddenWordsEn = <String>[
  'hormonal',
  'hormones',
  'irritable',
  'crazy',
  'abnormal',
  'late',
];

/// Same rule in English: these never appear, not even inside a denial.
const cycleAlwaysForbiddenEn = <String>[
  'impure',
  'unclean',
  'dirty',
  'filthy',
];

/// Negations that turn one of those words from an insult into a comfort.
///
/// The app *does* say «إنتِ مش متأخرة» — deliberately, because women arrive
/// carrying exactly that fear and the denial is the comfort. So for *these* words the rule is not "never use the word"; it is
/// "never use the word **without denying it**".
///
/// That exemption does **not** extend to [cycleAlwaysForbidden]. Some words are
/// themselves the insult, and repeating them in order to deny them still says
/// them to her. The user of this app said so plainly, and she is right.
const cycleNegations = <String>['مش ', 'لستِ ', 'لست ', 'مش ب', 'مش بـ'];

/// The same in English ("you are not late").
const cycleNegationsEn = <String>['not ', 'not a ', 'never ', 'no '];

/// True when [text] uses a forbidden word **un-denied** — i.e. when it would
/// actually read as a judgement. Used by the tests to scan the real copy, so
/// a future well-meaning edit cannot slip a diagnosis onto her screen.
bool usesForbiddenWord(String text, {bool arabic = true}) {
  final always = arabic ? cycleAlwaysForbidden : cycleAlwaysForbiddenEn;
  final hay = arabic ? text : text.toLowerCase();

  // First, the words that are never allowed in any form. No negation saves
  // them — «مش نجسة» still says «نجسة» to her.
  for (final w in always) {
    if (hay.contains(w)) return true;
  }

  final words = arabic ? cycleForbiddenWords : cycleForbiddenWordsEn;
  final negations = arabic ? cycleNegations : cycleNegationsEn;
  for (final w in words) {
    var from = 0;
    while (true) {
      final i = hay.indexOf(w, from);
      if (i < 0) break;
      final before = hay.substring(0, i);
      final denied = negations.any((n) => before.endsWith(n));
      if (!denied) return true;
      from = i + w.length;
    }
  }
  return false;
}
