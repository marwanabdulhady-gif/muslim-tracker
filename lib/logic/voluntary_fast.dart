import 'package:hijri/hijri_calendar.dart';

/// A day people like to fast: Monday, Thursday, or the 13th to 15th of a
/// Hijri month.
typedef VoluntaryFast = ({DateTime day, bool white});

/// [offsetDays] is the user's own correction for the moon sighting.
HijriCalendar _hijri(DateTime day, int offsetDays) =>
    HijriCalendar.fromDate(DateTime(day.year, day.month, day.day + offsetDays));

/// Days nobody should be invited to a voluntary fast on: the two Eids and the
/// three days after Eid al-Adha, when fasting is forbidden, and Ramadan, when
/// the fast isn't voluntary.
bool closedToVoluntaryFast(DateTime day, {int offsetDays = 0}) {
  final h = _hijri(day, offsetDays);
  return h.hMonth == 9 || (h.hMonth == 10 && h.hDay == 1) || (h.hMonth == 12 && h.hDay >= 10 && h.hDay <= 13);
}

VoluntaryFast? voluntaryFastOn(DateTime day, {int offsetDays = 0}) {
  if (closedToVoluntaryFast(day, offsetDays: offsetDays)) return null;
  final d = _hijri(day, offsetDays).hDay, white = d >= 13 && d <= 15;
  if (!white && day.weekday != DateTime.monday && day.weekday != DateTime.thursday) return null;
  return (day: DateTime(day.year, day.month, day.day), white: white);
}

/// The first one on or after [from].
VoluntaryFast nextVoluntaryFast(DateTime from, {int offsetDays = 0}) {
  for (var i = 0;; i++) {
    final fast = voluntaryFastOn(DateTime(from.year, from.month, from.day + i), offsetDays: offsetDays);
    if (fast != null) return fast;
  }
}
