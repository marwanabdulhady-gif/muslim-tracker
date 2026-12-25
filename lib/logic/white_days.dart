import 'package:hijri/hijri_calendar.dart';

/// Ayyam al-beed: the 13th, 14th and 15th of each Hijri month.
///
/// Surveyed from open-source Islamic companion apps (Huda, Salatuk — MIT),
/// which surface the white days so a voluntary fast is never missed by
/// accident. Original code on the already-bundled `hijri` package; nothing
/// is stored and no reminder is scheduled — this only answers "when".
class WhiteDays {
  /// True when [date] is the 13th, 14th or 15th of its Hijri month.
  static bool isWhiteDay(DateTime date) {
    final h = HijriCalendar.fromDate(date);
    return h.hDay >= 13 && h.hDay <= 15;
  }

  /// The next white-day date on or after [from] (date only).
  static DateTime nextWhiteDay(DateTime from) {
    var d = DateTime(from.year, from.month, from.day);
    // A white day occurs at least every ~28 days; 40 is a safe bound.
    for (var i = 0; i < 40; i++) {
      if (isWhiteDay(d)) return d;
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  /// Days from [from] until the next white day (0 = today).
  static int daysUntil(DateTime from) {
    final today = DateTime(from.year, from.month, from.day);
    return nextWhiteDay(from).difference(today).inDays;
  }
}
