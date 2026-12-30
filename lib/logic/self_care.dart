/// A woman's time for herself. Never scored, and nothing here can be missed.

/// Small daily things she can tick.
enum CareTick { morning, evening, treat, rest }

/// What comes round every week or few, by the day it was last done.
enum CareRound {
  hands(18),
  feet(32),
  hair(14),
  face(7);

  /// How many days usually pass before it's nice to do again.
  final int days;
  const CareRound(this.days);
}

/// Who had a little of her day.
enum CareFor { me, home, husband, kids, work }

/// Whole days from [last] to [now], or null if it was never done.
int? daysSince(DateTime? last, DateTime now) {
  if (last == null) return null;
  // UTC, so a clock change doesn't make a day 23 hours
  final n = DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(last.year, last.month, last.day)).inDays;
  return n < 0 ? 0 : n;
}

/// Its usual time has come round again. What was never done isn't due.
bool roundDue(CareRound r, DateTime? last, DateTime now) => (daysSince(last, now) ?? 0) >= r.days;

/// «من 3 أيام»: Arabic counts days in four ways.
String agoWords(int days, String lang) {
  if (lang != 'ar') return switch (days) { 0 => 'today', 1 => 'yesterday', _ => '$days days ago' };
  return switch (days) {
    0 => 'النهارده',
    1 => 'امبارح',
    2 => 'من يومين',
    _ => 'من $days ${days % 100 >= 3 && days % 100 <= 10 ? 'أيام' : 'يوم'}',
  };
}
