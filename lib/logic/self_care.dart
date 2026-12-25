import 'package:flutter/foundation.dart';

/// Self-care / pamper / balance for women — private, local, never a streak.
///
/// Grounded in:
///  - «وإن لجسدك عليك حقًا» (البخاري) — your body has a right over you.
///  - «ولهن مثل الذي عليهن بالمعروف» (البقرة ٢٢٨) — reciprocal rights in marriage.
///  - Tazayyun for the spouse is encouraged (mawaddah) in fiqh, not vanity.
///  - Working-mother research: second shift drains time/energy → guilt;
///    relief comes from tiny, guilt-free steps, not another scorecard.
///  - Beauty-app patterns: local/private, treatments have a *rhythm*
///    (manicure ~2–3 weeks, pedicure ~4–6 weeks), simple AM/PM ticks.
@immutable
class CareContext {
  const CareContext({
    this.married = false,
    this.engaged = false,
    this.hasKids = false,
    this.hasWork = false,
  });

  final bool married;

  /// مخطوبة — the cycle block speaks to her partner too, and she asked for
  /// engaged women to be included, not only married ones. Added as a plain
  /// defaulted field so an already-saved context keeps working unchanged.
  final bool engaged;
  final bool hasKids;
  final bool hasWork;

  bool get anyRole => married || engaged || hasKids || hasWork;

  /// Married or engaged — whoever there is a partner to talk about.
  bool get hasPartner => married || engaged;

  CareContext copyWith({bool? married, bool? engaged, bool? hasKids, bool? hasWork}) => CareContext(
        married: married ?? this.married,
        engaged: engaged ?? this.engaged,
        hasKids: hasKids ?? this.hasKids,
        hasWork: hasWork ?? this.hasWork,
      );

  Map<String, dynamic> toJson() => {
        'married': married,
        'engaged': engaged,
        'hasKids': hasKids,
        'hasWork': hasWork,
      };

  factory CareContext.fromJson(Map<String, dynamic> j) => CareContext(
        married: j['married'] == true,
        engaged: j['engaged'] == true,
        hasKids: j['hasKids'] == true,
        hasWork: j['hasWork'] == true,
      );
}

/// Daily gentle ticks — stored in [DailyEntry.roleSpecificTasks].
/// Never scored in DayScore: care is a right, not another exam.
class CareDaily {
  static const skinAm = 'care_skin_am';
  static const skinPm = 'care_skin_pm';
  static const pamper = 'care_pamper';
  static const rest = 'care_rest';

  static const all = [skinAm, skinPm, pamper, rest];

  static bool isCareKey(String key) => key.startsWith('care_');
}

/// Rhythm treatments — logged as “last done” dates, not daily boxes.
enum TreatmentKind {
  manicure, // أظافر اليد
  pedicure, // أظافر القدم
  hairMask, // حمام / ماسك شعر
  faceMask, // ماسك وش / دلع
}

extension TreatmentKindX on TreatmentKind {
  String get id => name; // manicure | pedicure | hairMask | faceMask

  /// Typical rhythm from salon/home-care guides (days). Gentle default only.
  int get intervalDays => switch (this) {
        TreatmentKind.manicure => 18, // 2–3 weeks
        TreatmentKind.pedicure => 32, // 4–6 weeks
        TreatmentKind.hairMask => 14,
        TreatmentKind.faceMask => 7,
      };

  String get l10nKey => switch (this) {
        TreatmentKind.manicure => 'careManicure',
        TreatmentKind.pedicure => 'carePedicure',
        TreatmentKind.hairMask => 'careHairMask',
        TreatmentKind.faceMask => 'careFaceMask',
      };
}

/// Balance areas — who got a little of your day.
enum BalanceArea {
  me, // نفسي — always available
  home, // بيتي
  husband, // جوزي
  kids, // ولادي
  work, // شغلي
}

extension BalanceAreaX on BalanceArea {
  String get id => 'bal_$name'; // bal_me …
  String get l10nKey => switch (this) {
        BalanceArea.me => 'balMe',
        BalanceArea.home => 'balHome',
        BalanceArea.husband => 'balHusband',
        BalanceArea.kids => 'balKids',
        BalanceArea.work => 'balWork',
      };

  bool visibleFor(CareContext c) => switch (this) {
        BalanceArea.me => true,
        BalanceArea.home => true,
        // «جوزي» is for a married woman; an engaged one gets the partner words
        // in the cycle block instead, so the balance tiles stay honest.
        BalanceArea.husband => c.married,
        BalanceArea.kids => c.hasKids,
        BalanceArea.work => c.hasWork,
      };
}

/// True for keys that must NOT leak into the user's to-do list or DayScore.
bool isSelfCareKey(String key) => CareDaily.isCareKey(key) || key.startsWith('bal_');

@immutable
class TreatmentRhythm {
  const TreatmentRhythm({this.lastDone = const {}});

  final Map<TreatmentKind, DateTime> lastDone;

  static const empty = TreatmentRhythm();

  DateTime? last(TreatmentKind k) => lastDone[k];

  /// Whole days since the last time, or null if never logged.
  int? daysSince(TreatmentKind k, DateTime now) {
    final d = lastDone[k];
    if (d == null) return null;
    return DateTime(now.year, now.month, now.day).difference(
          DateTime(d.year, d.month, d.day),
        ).inDays;
  }

  /// Days until the next gentle “maybe time?” (negative = past the usual rhythm).
  int? daysUntilDue(TreatmentKind k, DateTime now) {
    final since = daysSince(k, now);
    if (since == null) return null;
    return k.intervalDays - since;
  }

  /// True when it has never been logged, or the usual rhythm has passed.
  bool isDue(TreatmentKind k, DateTime now) {
    final until = daysUntilDue(k, now);
    if (until == null) return true; // never logged → invite once
    return until <= 0;
  }

  /// Due soon (within 3 days) but not yet past.
  bool isDueSoon(TreatmentKind k, DateTime now) {
    final until = daysUntilDue(k, now);
    return until != null && until > 0 && until <= 3;
  }

  TreatmentRhythm markDone(TreatmentKind k, DateTime day) {
    final next = Map<TreatmentKind, DateTime>.from(lastDone);
    next[k] = DateTime(day.year, day.month, day.day);
    return TreatmentRhythm(lastDone: next);
  }

  Map<String, dynamic> toJson() => {
        for (final e in lastDone.entries) e.key.id: e.value.toIso8601String(),
      };

  factory TreatmentRhythm.fromJson(Map<String, dynamic> j) {
    final out = <TreatmentKind, DateTime>{};
    for (final k in TreatmentKind.values) {
      final raw = j[k.id];
      if (raw is String) {
        final d = DateTime.tryParse(raw);
        if (d != null) out[k] = d;
      }
    }
    return TreatmentRhythm(lastDone: out);
  }
}

/// Gentle status line for one treatment (AR / EN). Never shames.
String treatmentStatusLine(TreatmentKind k, TreatmentRhythm r, DateTime now, String lang) {
  final ar = lang != 'en';
  final since = r.daysSince(k, now);
  if (since == null) {
    return ar ? 'لسه مسجّلتيش — اضغطي لما تعمليه' : 'Not logged yet — tap when you do it';
  }
  final until = r.daysUntilDue(k, now)!;
  if (until <= 0) {
    return ar ? 'ممكن دلع خفيف النهارده؟' : 'Maybe a little pamper today?';
  }
  if (until <= 3) {
    return ar ? 'قرب ميعاده — فاضل $until يوم' : 'Coming up in $until day${until == 1 ? '' : 's'}';
  }
  if (since == 0) return ar ? 'عملتيه النهارده — تمام 🤍' : 'Done today — all good 🤍';
  return ar ? 'آخر مرة من $since يوم — تمام' : 'Last time $since day${since == 1 ? '' : 's'} ago — all good';
}

/// Areas shown for this woman, me first always.
List<BalanceArea> balanceAreasFor(CareContext c) =>
    BalanceArea.values.where((a) => a.visibleFor(c)).toList();

/// How many of today's balance boxes are ticked — for a gentle one-liner only.
int balanceDone(Iterable<String> keysToday, CareContext c) {
  final visible = balanceAreasFor(c).map((a) => a.id).toSet();
  return keysToday.where(visible.contains).length;
}

/// Kind closing line — not a score, not a ranking between people.
String balanceSummary(int done, int total, String lang) {
  if (total == 0) return '';
  final ar = lang != 'en';
  if (done == 0) {
    return ar
        ? 'التوازن مش كمال. حتى دقايق لنفسك بتفرق.'
        : 'Balance is not perfection. Even minutes for yourself matter.';
  }
  if (done == 1) {
    return ar ? 'خطوة صغيرة — كفاية النهارده 🤍' : 'One small step — enough for today 🤍';
  }
  return ar ? 'يوم متوازن — عاش 🤍' : 'A balanced day — well done 🤍';
}
