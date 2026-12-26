/// Time spent in Korrasti, measured honestly and spoken about gently.
///
/// The brief for this work asks for "a privacy-first digital-wellbeing design
/// that never promises data the OS does not expose". That clause is the whole
/// design, so it is worth being blunt about what an ordinary Flutter app can
/// and cannot see:
///
/// | | |
/// |---|---|
/// | Minutes spent **in this app** | yes — we are the app |
/// | How many times **this app** was opened | yes |
/// | Longest session, usual hour | yes |
/// | Time spent in **other apps** | **no** — needs `PACKAGE_USAGE_STATS`, a special Android permission, and iOS refuses it outright |
/// | How often the phone was unlocked | **no** |
/// | Notifications from other apps | **no** |
///
/// So there is no function here that returns "your screen time", because there
/// is no honest way for this app to know it. Anything claiming otherwise would
/// be a lie told to somebody who trusted us with her worship.
///
/// ## And the tone matters more than the numbers
///
/// A worship app that tells you that you were on your phone too long is
/// contradicting itself. So nothing here scolds, nothing is red, nothing sets
/// a target to use the app less, and nothing is scored. The output is a
/// sentence, not a chart, and the sentence is on her side.
///
/// ## And it is private, and off
///
/// Off until she turns it on. Stored on the phone. Never sent anywhere. Kept
/// out of the cloud backup. Clearable in one tap. Never read by the coach,
/// never fed into the score, never used to decide what to suggest.
library;

/// One stretch of time the app was open.
class UsageSpan {
  final DateTime from;
  final DateTime to;

  const UsageSpan({required this.from, required this.to});

  Duration get length {
    final d = to.difference(from);
    // A clock that went backwards — a timezone change, a manual correction —
    // must never produce a negative or absurd session.
    if (d.isNegative) return Duration.zero;
    // And a session longer than four hours means the phone was put down with
    // the app open, not that she sat reading it all afternoon. Counting it
    // would make the whole feature dishonest in the other direction.
    if (d > const Duration(hours: 4)) return const Duration(hours: 4);
    return d;
  }

  String get dayKey => usageDayKey(from);
}

/// Local day key, same shape as everywhere else in the app ("2026-12-25").
String usageDayKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// One day of being in the app.
class DayUsage {
  final String day;
  final int minutes;
  final int opens;
  final int longestMinutes;

  const DayUsage({required this.day, required this.minutes, required this.opens, required this.longestMinutes});

  Map<String, Object> toMap() => {'d': day, 'm': minutes, 'o': opens, 'l': longestMinutes};

  static DayUsage? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final d = raw['d'], m = raw['m'], o = raw['o'], l = raw['l'];
    if (d is! String || m is! int || o is! int || l is! int) return null;
    if (m < 0 || o < 0 || l < 0) return null;
    return DayUsage(day: d, minutes: m, opens: o, longestMinutes: l);
  }
}

/// Everything measured, capped so it can never grow without limit.
class UsageLog {
  /// Enough for a season of looking back, and a hard stop on storage growth.
  static const keepDays = 60;

  final Map<String, DayUsage> _days;

  UsageLog([Map<String, DayUsage>? days]) : _days = {...?days};

  Map<String, DayUsage> get days => Map.unmodifiable(_days);

  bool get isEmpty => _days.isEmpty;

  /// Fold one finished session into the log.
  ///
  /// A session shorter than five seconds is not a visit, it is a mis-tap, and
  /// counting it would inflate the number and make the app look needier than
  /// she is.
  UsageLog add(UsageSpan span) {
    final length = span.length;
    if (length < const Duration(seconds: 5)) return this;
    final key = span.dayKey;
    final mins = length.inMinutes;
    final existing = _days[key];
    final next = DayUsage(
      day: key,
      minutes: (existing?.minutes ?? 0) + (mins == 0 ? 1 : mins),
      opens: (existing?.opens ?? 0) + 1,
      longestMinutes: mins > (existing?.longestMinutes ?? 0) ? mins : (existing?.longestMinutes ?? 0),
    );
    final copy = {..._days}..[key] = next;
    return UsageLog(_trim(copy));
  }

  static Map<String, DayUsage> _trim(Map<String, DayUsage> days) {
    if (days.length <= keepDays) return days;
    final keys = days.keys.toList()..sort();
    final drop = keys.take(keys.length - keepDays);
    final out = {...days};
    for (final k in drop) {
      out.remove(k);
    }
    return out;
  }

  List<Map<String, Object>> toList() {
    final keys = _days.keys.toList()..sort();
    return [for (final k in keys) _days[k]!.toMap()];
  }

  static UsageLog fromList(Object? raw) {
    if (raw is! List) return UsageLog();
    final out = <String, DayUsage>{};
    for (final item in raw) {
      final d = DayUsage.fromMap(item);
      if (d != null) out[d.day] = d;
    }
    return UsageLog(_trim(out));
  }
}

/// A gentle read of the last week. Deliberately has no "good" or "bad" in it.
class WellbeingSummary {
  final int daysUsed;
  final int totalMinutes;
  final int totalOpens;
  final int longestMinutes;
  final int usualHour;

  const WellbeingSummary({
    required this.daysUsed,
    required this.totalMinutes,
    required this.totalOpens,
    required this.longestMinutes,
    required this.usualHour,
  });

  static const empty = WellbeingSummary(daysUsed: 0, totalMinutes: 0, totalOpens: 0, longestMinutes: 0, usualHour: -1);
}

/// Summarise the last [window] days ending at [today], inclusive.
///
/// [hoursSeen] is the hour of day (0–23) each session started at, if the caller
/// kept it; pass nothing and `usualHour` comes back −1 rather than a guess.
WellbeingSummary summariseUsage(UsageLog log, DateTime today, {int window = 7, List<int> hoursSeen = const []}) {
  if (log.isEmpty) return WellbeingSummary.empty;
  final keys = <String>[];
  for (var i = 0; i < window; i++) {
    final d = today.subtract(Duration(days: i));
    keys.add(usageDayKey(d));
  }
  var days = 0, minutes = 0, opens = 0, longest = 0;
  for (final k in keys) {
    final d = log.days[k];
    if (d == null) continue;
    days++;
    minutes += d.minutes;
    opens += d.opens;
    if (d.longestMinutes > longest) longest = d.longestMinutes;
  }
  if (days == 0) return WellbeingSummary.empty;

  var usual = -1;
  if (hoursSeen.isNotEmpty) {
    final counts = <int, int>{};
    for (final h in hoursSeen) {
      if (h < 0 || h > 23) continue;
      counts[h] = (counts[h] ?? 0) + 1;
    }
    var best = 0;
    counts.forEach((h, c) {
      if (c > best) {
        best = c;
        usual = h;
      }
    });
  }

  return WellbeingSummary(
    daysUsed: days,
    totalMinutes: minutes,
    totalOpens: opens,
    longestMinutes: longest,
    usualHour: usual,
  );
}

/// What to actually say to her.
///
/// Words, not a chart. And every one of them is on her side — the brief asks
/// for wellbeing "without shame", and an app that made her feel watched while
/// she was praying would have failed at the only thing it is for.
///
/// Note there is no branch here for "you used it too much". There cannot be:
/// this function is not given anything about other apps, so it could not know,
/// and it would not say it if it did.
String wellbeingLine(WellbeingSummary s, {required bool ar}) {
  if (s.daysUsed == 0) {
    return ar ? 'الصفحة مستنياكي، تاخدي راحتك براحتك.' : 'Your page is here whenever you feel like it.';
  }
  if (s.daysUsed == 1) {
    return ar ? 'عدّيتي علينا مرة الأسبوع ده. كل خطوة بتفرق.' : 'You dropped in once this week. Every step counts.';
  }
  if (s.totalMinutes < 10) {
    return ar ? 'بتعدّي بسرعة وبتكمّلي يومك — وده كفاية.' : 'You pop in and get on with your day — and that is enough.';
  }
  if (s.totalMinutes < 45) {
    return ar ? 'قعدتي في كرّاستي شوية الأسبوع ده.' : 'You spent a little while in your notebook this week.';
  }
  // Even the longest case is stated plainly, with no verdict attached. She is
  // an adult; the number is hers, and it is not this app's place to grade it.
  return ar ? 'كرّاستي كانت معاك جزء من الأسبوع ده.' : 'Your notebook was with you through part of this week.';
}

/// The one thing this feature says about taking a break, and it offers rather
/// than instructs.
String wellbeingBreakOffer({required bool ar}) =>
    ar ? 'لو حابة تاخدي راحة، الصفحة هتفضل مكانها.' : 'If you would like a rest, your page will keep.';
