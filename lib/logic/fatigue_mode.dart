/// «اليوم صعب» — the excuse / minimum mode, and the three effort tiers.
///
/// Two requirements from the brief land in the same place, so they share a file.
///
/// **Fatigue Mode (§4).** The brief is unusually specific: it "must be accessible
/// from the home screen. Do not hide it inside settings." The research reference
/// names the exact failure it is reacting to — Habitica hides the switch that
/// stops damage inside settings, and punishes a whole team when one person is
/// ill. And the reference states the intended behaviour directly:
///
/// > وضع «الفتور الصحي» (الحد الأدنى): عند تفعيله يتحول التطبيق تلقائياً إلى وضع
/// > الثوابت (الصلوات على وقتها، ذكرين خفيفين، ركعة وتر) حتى لا يعود الرصيد إلى الصفر.
///
/// **The three tiers (§4).** Every suitable habit supports an anchor minimum, a
/// steady standard and an optional growth level — and the brief attaches a
/// prohibition to them which is the more important half:
///
/// > Do not automatically escalate habits because the user completed several
/// > tasks in a short period. Avoid seasonal overcommitment. Do not suggest
/// > increasing religious obligations based on an arbitrary algorithm.
///
/// So escalation is **never applied by the app**. It is not a threshold, it is
/// not a suggestion, and no function in this library can return "raise her
/// tier". The strongest thing available is an *offer* after months of steadiness,
/// and the caller has to show it as a question she can refuse. That is a
/// deliberate dead end in the API: the safest way to guarantee a rule is never
/// broken is to give the code no way to break it.
///
/// **What this is not.** Rukhsah (lib/providers/rukhsah_provider.dart) is a
/// legal excuse in which prayer itself is lifted. Fatigue mode is the opposite
/// case: she is tired, and prayer is exactly what stays. The two must never be
/// merged, and a test asserts they stay distinct.
library;

/// The three levels anything can be done at.
///
/// `minimum` exists so that a hard day still has a version of the thing that
/// counts. The reference's phrase is «حتى لا يعود الرصيد إلى الصفر» — so that the
/// balance never falls back to zero.
enum EffortTier {
  /// أصغر نسخة تُحسب — a hard day, illness, pressure, or coming back after a break.
  minimum,

  /// المعتاد — the ordinary sustainable routine.
  standard,

  /// زيادة اختيارية — only ever chosen by her, never applied to her.
  growth,
}

/// The longest an excuse may run without her touching it again.
///
/// Three days by default, fourteen at the absolute most. A mode you have to
/// remember to switch off is a mode that quietly becomes the new normal, and
/// then the app is running a reduced routine for somebody who forgot she asked
/// for one. So it expires by itself.
const int kFatigueDefaultDays = 3;
const int kFatigueMaxDays = 14;

/// Zones that stay on screen during an excuse — the «ثوابت».
///
/// Deliberately two, and deliberately these two. The reference names them: the
/// prayers on time, and light remembrance. Everything else in this app is real
/// and good and optional, and on a hard day optional things in the way are the
/// reason people close an app and do not come back.
const Set<String> kEssentialZones = {'prayer', 'quran'};

/// Zones that step back. They are hidden, never deleted and never emptied.
///
/// Listed explicitly rather than "everything except the essentials", because a
/// new section added next year should have to be *considered* here rather than
/// silently appearing during somebody's worst week.
const Set<String> kOptionalZones = {
  'tasks',
  'household',
  'care',
  'cycle',
  'parents',
  'knowledge',
  'fitness',
  'selfCare',
  'water',
  'money',
  'mood',
  'niyyah',
  'family',
  'reflection',
};

/// Her answer to «اليوم صعب؟».
class FatigueMode {
  /// Whether she asked for it. Off by default, and off for everybody who never
  /// presses the button.
  final bool active;

  /// The day it started, if it did.
  final DateTime? from;

  /// The day it lets go by itself.
  final DateTime? until;

  /// Why, in her own choice of word — optional, and never required.
  ///
  /// Stored so the app can speak to the actual reason rather than in general.
  /// It is not a diagnosis and it is never sent anywhere.
  final FatigueReason reason;

  const FatigueMode({
    this.active = false,
    this.from,
    this.until,
    this.reason = FatigueReason.unsaid,
  });

  /// Not active. A fresh install, and everybody who never asks.
  static const off = FatigueMode();

  FatigueMode start(DateTime now, {int days = kFatigueDefaultDays, FatigueReason reason = FatigueReason.unsaid}) {
    // Written out rather than `days.clamp(...)`: `clamp` returns `num`, not
    // `int`, so passing it to `Duration(days:)` does not compile.
    final span = days < 1 ? 1 : (days > kFatigueMaxDays ? kFatigueMaxDays : days);
    final day = DateTime(now.year, now.month, now.day);
    return FatigueMode(
      active: true,
      from: day,
      until: day.add(Duration(days: span)),
      reason: reason,
    );
  }

  FatigueMode stop() => off;

  FatigueMode copyWith({bool? active, DateTime? from, DateTime? until, FatigueReason? reason}) => FatigueMode(
        active: active ?? this.active,
        from: from ?? this.from,
        until: until ?? this.until,
        reason: reason ?? this.reason,
      );

  /// Is it in force at this moment?
  ///
  /// An expired excuse is not active, **without anybody having to turn it off**.
  /// That is the whole reason [until] exists.
  bool isActiveOn(DateTime now) {
    if (!active) return false;
    final u = until;
    if (u == null) return true;
    final day = DateTime(now.year, now.month, now.day);
    return day.isBefore(DateTime(u.year, u.month, u.day));
  }

  /// Days left, or 0. Shown to her so the ending is never a surprise.
  int daysLeft(DateTime now) {
    if (!isActiveOn(now)) return 0;
    final u = until;
    if (u == null) return 0;
    final day = DateTime(now.year, now.month, now.day);
    final end = DateTime(u.year, u.month, u.day);
    final left = end.difference(day).inDays;
    if (left <= 0) return 0;
    return left > kFatigueMaxDays ? kFatigueMaxDays : left;
  }

  Map<String, Object?> toMap() => {
        'active': active,
        'from': from?.toIso8601String(),
        'until': until?.toIso8601String(),
        'reason': reason.name,
      };

  /// Reads defensively. Anything unreadable means off, because a corrupt value
  /// must never be able to switch a mode on that nobody asked for.
  static FatigueMode fromMap(Object? raw) {
    if (raw is! Map) return off;
    final m = raw;
    bool b(Object? v) => v is bool ? v : false;
    DateTime? d(Object? v) {
      if (v is! String) return null;
      return DateTime.tryParse(v);
    }

    FatigueReason r = FatigueReason.unsaid;
    final rn = m['reason'];
    if (rn is String) {
      for (final v in FatigueReason.values) {
        if (v.name == rn) r = v;
      }
    }

    return FatigueMode(
      active: b(m['active']),
      from: d(m['from']),
      until: d(m['until']),
      reason: r,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FatigueMode &&
      other.active == active &&
      other.from == from &&
      other.until == until &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(active, from, until, reason);
}

/// Why today is hard, in her words. Never required, never judged.
///
/// These are the ordinary reasons a person has a hard day. They are not a
/// clinical taxonomy and the app never treats them as one — the brief forbids
/// diagnosing a user from application behaviour.
enum FatigueReason {
  /// She did not say, which is a complete answer.
  unsaid,

  /// تعب
  tired,

  /// مرض
  unwell,

  /// ضغط أو شغل كتير
  pressure,

  /// زعل أو همّ
  low,

  /// سفر
  travelling,
}

/// What the app shows while an excuse is in force.
class FatiguePlan {
  /// Is it on.
  final bool active;

  /// The zones that stay. Always [kEssentialZones] when active, otherwise empty
  /// because nothing is being held back.
  final Set<String> keptZones;

  /// The zones that step back.
  final Set<String> heldBackZones;

  /// Whether non-essential notifications are silenced.
  ///
  /// **Prayer reminders are not included in this and never will be.** A tired
  /// person still wants to know it is time to pray; that is the reminder this
  /// whole application exists for.
  final bool silenceOptionalNudges;

  /// Whether the overview collapses to the essentials.
  final bool simplifyInterface;

  /// **Always true, in every branch, without exception.**
  ///
  /// The brief: "Preserve the user's progress." The reference: «حتى لا يعود
  /// الرصيد إلى الصفر». There is no code path in this library that can produce
  /// `false`, and a test proves it.
  final bool preserveProgress;

  const FatiguePlan({
    required this.active,
    required this.keptZones,
    required this.heldBackZones,
    required this.silenceOptionalNudges,
    required this.simplifyInterface,
    required this.preserveProgress,
  });

  static const inactive = FatiguePlan(
    active: false,
    keptZones: {},
    heldBackZones: {},
    silenceOptionalNudges: false,
    simplifyInterface: false,
    preserveProgress: true,
  );
}

/// Decides what the app should show.
///
/// Pure, and takes `now` so it can be tested at any hour of any day.
FatiguePlan planFatigue(FatigueMode mode, DateTime now) {
  if (!mode.isActiveOn(now)) return FatiguePlan.inactive;
  return const FatiguePlan(
    active: true,
    keptZones: kEssentialZones,
    heldBackZones: kOptionalZones,
    silenceOptionalNudges: true,
    simplifyInterface: true,
    preserveProgress: true,
  );
}

/// Should this zone be on screen right now?
///
/// When nothing is being held back, the answer is yes for everything — so a
/// person who never presses the button sees exactly the app she saw before.
bool zoneVisible(String zoneId, FatiguePlan plan) {
  if (!plan.active) return true;
  if (kEssentialZones.contains(zoneId)) return true;
  if (plan.heldBackZones.contains(zoneId)) return false;
  // Unknown zone: show it. A new section failing to appear for somebody who is
  // having a hard week would be a bug she could not report.
  return true;
}

/// May this notification be delivered during an excuse?
///
/// Prayer notifications always may. Everything else waits — and, exactly as in
/// the nudge governor, it waits by being **dropped, not queued**, because a pile
/// of held-back reminders arriving when the excuse ends is a punishment for
/// having needed one.
bool deliverDuringFatigue({required bool isPrayerReminder, required FatiguePlan plan}) {
  if (!plan.active) return true;
  if (isPrayerReminder) return true;
  return !plan.silenceOptionalNudges;
}

// ─────────────────────────── the three tiers ───────────────────────────

/// One habit, with the three levels the brief requires.
class TieredHabit {
  final String id;
  final String titleAr;
  final String titleEn;

  /// The smallest version that still counts — «الحد الأدنى».
  final String minimumAr;
  final String minimumEn;

  /// The ordinary version.
  final String standardAr;
  final String standardEn;

  /// The optional extra, if this habit has one. Null when it does not, which is
  /// most of them.
  final String? growthAr;
  final String? growthEn;

  const TieredHabit({
    required this.id,
    required this.titleAr,
    required this.titleEn,
    required this.minimumAr,
    required this.minimumEn,
    required this.standardAr,
    required this.standardEn,
    this.growthAr,
    this.growthEn,
  });

  bool get hasGrowth => growthAr != null && growthEn != null;

  /// The words for one tier. Falls back to the standard level when a habit has
  /// no growth version, so the caller never has to handle a missing string.
  String labelFor(EffortTier t, {required bool ar}) {
    switch (t) {
      case EffortTier.minimum:
        return ar ? minimumAr : minimumEn;
      case EffortTier.standard:
        return ar ? standardAr : standardEn;
      case EffortTier.growth:
        if (!hasGrowth) return ar ? standardAr : standardEn;
        return ar ? growthAr! : growthEn!;
    }
  }
}

/// The tier she is on, given what she chose and whether today is hard.
///
/// **A hard day drops everything to the minimum and nothing else happens.**
/// This is the one automatic move the app is allowed to make, because it only
/// ever makes the day *easier*. The reverse does not exist.
EffortTier effectiveTier(EffortTier chosen, {required FatiguePlan plan}) {
  if (plan.active) return EffortTier.minimum;
  return chosen;
}

/// What the app may say about changing her tier.
enum TierAdvice {
  /// Say nothing. This is the answer in almost every situation.
  none,

  /// Offer the smaller version, because the last days were heavy.
  ///
  /// An offer, never an application — the caller shows it as something she can
  /// ignore.
  offerMinimum,

  /// She has been steady for months and this habit has an optional extra.
  ///
  /// Still only an offer, still refusable, and gated on **months, not days** —
  /// the reference's rule is «لا يقترح التطبيق زيادة الورد إلا بعد 3–4 أشهر من
  /// الثبات المستمر». There is deliberately no shorter gate available.
  offerGrowth,
}

/// Days of steadiness before an optional extra may even be *mentioned*.
///
/// The brief forbids suggesting more worship from an arbitrary algorithm, and
/// the research reference gives the only number it considers honest: three to
/// four months. So the floor is 90 days and it is a constant, not a parameter —
/// a caller cannot lower it.
const int kGrowthOfferFloorDays = 90;

/// What, if anything, to say about her tier.
///
/// Note what this function cannot return: it cannot return "raise the tier", and
/// nothing here changes what she is doing. It answers a question; a person
/// decides.
TierAdvice adviseTier({
  required EffortTier current,
  required int steadyDays,
  required int heavyDaysLately,
  required bool habitHasGrowth,
  required FatiguePlan plan,
}) {
  // Never during an excuse. She already said today is hard; the app answering
  // with a suggestion would be the opposite of listening.
  if (plan.active) return TierAdvice.none;

  // A run of heavy days is the only thing that produces advice at all on the
  // easy side, and it points downwards.
  if (heavyDaysLately >= 3 && current != EffortTier.minimum) return TierAdvice.offerMinimum;

  // Upwards: only after long steadiness, only if a bigger version exists, and
  // only if she is not already there. Never computed from a burst of activity.
  if (habitHasGrowth && current == EffortTier.standard && steadyDays >= kGrowthOfferFloorDays) {
    return TierAdvice.offerGrowth;
  }

  return TierAdvice.none;
}

/// The copy for a fatigue day, written once, in both languages.
///
/// The wording carries the whole product decision, so it is here and asserted
/// in tests rather than left to a widget:
///
/// - It never says «إجازة» from worship. It says the minimum is what counts today.
/// - It never says «رجوعك» when the mode ends — there is no guilt in either
///   direction.
/// - The Arabic addresses a woman in the feminine, as the rest of this app does.
class FatigueCopy {
  static String headline(FatigueReason r, {required bool ar}) {
    switch (r) {
      case FatigueReason.tired:
        return ar ? 'خدي راحتك النهارده' : 'Take it easy today';
      case FatigueReason.unwell:
        return ar ? 'سلامتك أهم حاجة' : 'Your health comes first';
      case FatigueReason.pressure:
        return ar ? 'الزحمة مش دايمة' : 'This pressure will pass';
      case FatigueReason.low:
        return ar ? 'أنا معاكي' : 'I am here with you';
      case FatigueReason.travelling:
        return ar ? 'ربنا بييسّر على المسافر' : 'It is eased for the traveller';
      case FatigueReason.unsaid:
        return ar ? 'يوم خفيف النهارده' : 'A lighter day today';
    }
  }

  static String body({required bool ar}) => ar
      ? 'الثوابت بس هتفضل قدامك: الصلاة في وقتها، وذكر خفيف، والوتر. '
          'الباقي مستنيكي زي ما هو — ولا حاجة اتمسحت، ولا عداد رجع للصفر.'
      : 'Only the essentials stay in front of you: the prayer on time, a little remembrance, and witr. '
          'Everything else waits exactly where it is — nothing was deleted, and no counter went back to zero.';

  static String ended({required bool ar}) =>
      ar ? 'خلصت الأيام الخفيفة. كمّلي براحتك — مفيش حاجة فاتتك.' : 'The lighter days are over. Ease back in — you missed nothing.';
}
