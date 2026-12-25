/// Monday/Thursday voluntary fasting — when the next one falls.
///
/// Surveyed pattern from open-source Islamic companion apps (Huda,
/// github.com/abdulwahed-s/Huda, MIT — verified 2026-12-25; also Salatuk,
/// MIT, surveyed for white days), which surface voluntary fasts so they are
/// never missed by accident. Original code; nothing stored, no reminder
/// scheduled, no streak — this only answers "when", like [WhiteDays].
class SunnahFasting {
  /// True when [date] is a Monday or a Thursday.
  static bool isFastDay(DateTime date) =>
      date.weekday == DateTime.monday || date.weekday == DateTime.thursday;

  /// The next Monday/Thursday on or after [from] (date only).
  static DateTime nextFastDay(DateTime from) {
    var d = DateTime(from.year, from.month, from.day);
    // A Mon/Thu occurs at least every 4 days; 7 is a safe bound.
    for (var i = 0; i < 7; i++) {
      if (isFastDay(d)) return d;
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  /// Days from [from] until the next Mon/Thu (0 = today).
  static int daysUntil(DateTime from) {
    final today = DateTime(from.year, from.month, from.day);
    return nextFastDay(from).difference(today).inDays;
  }

  /// l10n key naming the next fast day ('monday'/'thursday' weekday names
  /// already exist as weekStartMonday etc.; these are standalone labels).
  static String nextDayNameKey(DateTime from) =>
      nextFastDay(from).weekday == DateTime.monday ? 'fastingMonday' : 'fastingThursday';
}
