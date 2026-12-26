import '../data/docs/heart.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../models/daily_entry.dart';
import 'coach_tone.dart' show wroteOn;
import 'held_back.dart';

/// Reasons that say the day itself was heavy, not only one thing in it.
const _heavy = {HeldBack.tired, HeldBack.busy, HeldBack.worried, HeldBack.sad, HeldBack.alone};

/// Whether the last three days were all heavy, by what the user wrote: a low
/// mood, a reason of theirs, or less than half of what they usually do.
///
/// A day with nothing on it says nothing, so it breaks the run. It leads to an
/// offer of a light day and nothing else; the app never starts one itself.
bool heavyLately(DateTime now, {required DailyEntry? Function(DateTime day) pageOf, required int Function(DailyEntry page) percentOf, required HeartDoc heart, List<HeldEntry> held = const [], bool byScore = true}) {
  DateTime back(int days) => DateTime(now.year, now.month, now.day - days);
  int? percent(int days) {
    final page = pageOf(back(days));
    return page == null || !wroteOn(page) ? null : percentOf(page);
  }

  final before = [for (var i = 4; i <= 17; i++) percent(i)].nonNulls.toList();
  final usual = before.length < 5 ? 0.0 : before.reduce((a, b) => a + b) / before.length;

  bool heavy(int days) {
    final key = dayKey(back(days));
    if (heart.moodsOn(key).values.any((m) => moodScore(m) == 1)) return true;
    if (held.any((e) => dayKey(e.at) == key && _heavy.contains(e.why))) return true;
    final p = percent(days);
    return byScore && usual >= 30 && p != null && p <= usual / 2;
  }

  return [1, 2, 3].every(heavy);
}
