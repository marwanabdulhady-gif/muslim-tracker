import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:muslim_leader/logic/white_days.dart';

void main() {
  test('13-15 Hijri are white days, neighbours are not', () {
    // Build Gregorian dates from known Hijri dates via the same package
    // the app already trusts for its header.
    for (final day in [13, 14, 15]) {
      final g = HijriCalendar().hijriToGregorian(1447, 7, day);
      expect(WhiteDays.isWhiteDay(g), isTrue, reason: 'day $day');
    }
    for (final day in [12, 16]) {
      final g = HijriCalendar().hijriToGregorian(1447, 7, day);
      expect(WhiteDays.isWhiteDay(g), isFalse, reason: 'day $day');
    }
  });

  test('next white day is within a month and consistent', () {
    final from = DateTime(2026, 12, 25);
    final next = WhiteDays.nextWhiteDay(from);
    expect(WhiteDays.isWhiteDay(next), isTrue);
    expect(WhiteDays.daysUntil(from), next.difference(from).inDays);
    expect(WhiteDays.daysUntil(from), inInclusiveRange(0, 31));
    expect(WhiteDays.daysUntil(next), 0);
  });
}
