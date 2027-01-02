import '../data/docs/synced_doc.dart' show dayKey;
import '../data/encouragements.dart';
import '../models/daily_entry.dart';
import 'companion.dart' show TalkLevel;
import 'day_score.dart' show fardPrayers;
import 'prayer_schedule.dart';

/// Something the floating coach asks about until it's answered.
class FloatingAsk {
  final DateTime day; // the page of the journal it belongs to
  final String key; // a prayer, 'azkar_morning', 'azkar_evening' or 'quran'
  final List<DateTime> times; // when it asks, in order
  final DateTime until; // no more asking from here on
  final DateTime? from; // when a prayer's time begins: before the first question
  final String? after; // the question this one only follows when it had no answer
  const FloatingAsk({required this.day, required this.key, required this.times, required this.until, this.from, this.after});

  String get id => '${dayKey(day)} $key';

  /// What it's encouraged with.
  String get about => key.startsWith('late_') ? 'late' : key.startsWith('azkar_') ? 'azkar' : (key == 'quran' ? 'quran' : 'prayer');

  List<Encouragement> get encouragement =>
      [for (final e in encouragements) if (e.about == about && (e.only.isEmpty || e.only.contains(key))) e];

  /// Only for a prayer that has been put off again and again.
  List<Encouragement> get warnings =>
      about != 'prayer' ? const [] : [for (final e in encouragements) if (e.about == 'warning' && (e.only.isEmpty || e.only.contains(key))) e];
}

/// A prayer or the day's Quran whose time went by without a word: asked about once, later.
const lateKeys = ['late_fajr', 'late_dhuhr', 'late_asr', 'late_maghrib', 'late_quran'];

/// Everything the floating coach can ask about.
const askKeys = [...fardPrayers, 'azkar_morning', 'azkar_evening', 'quran'];

/// Whether [key] is already written in [d].
bool isAnswered(DailyEntry d, String key) => switch (key.replaceFirst('late_', '')) {
      'azkar_morning' => d.azkar['morning'] == true,
      'azkar_evening' => d.azkar['evening'] == true,
      'quran' => d.quranRead,
      final prayer => d.prayerStatus[prayer]?.fard == true,
    };

/// What to ask on the coming [days]. The phone keeps asking from this list
/// while the app is closed. [today] is today's page, when known; the user's
/// [level] sets how many times the coach comes back. With [late], a prayer whose
/// time went by is asked about once more: never for a woman, who may not be
/// praying these days and needn't say so.
List<FloatingAsk> planAsks({
  required PrayerSchedule Function(DateTime day) scheduleOf,
  required DateTime now,
  required TalkLevel level,
  DailyEntry? today,
  DailyEntry? yesterday,
  Set<String>? habits,
  int days = 7,
  bool late = false,
}) {
  bool on(String habit) => habits == null || habits.contains(habit);
  final out = <FloatingAsk>[];
  final first = DateTime(now.year, now.month, now.day);

  // From yesterday: after midnight, last night's Isha can still be open.
  for (var i = -1; i < days; i++) {
    final day = DateTime(first.year, first.month, first.day + i);
    final s = scheduleOf(day);
    final page = i == 0 ? today : (i == -1 ? yesterday : null);
    // Nothing went by on a day the notebook wasn't opened.
    final missed = i >= 0 || page != null;

    void add(String key, DateTime until, Iterable<DateTime> at, {DateTime? from, String? after}) {
      if (!until.isAfter(now) || (page != null && isAnswered(page, key))) return;
      final times = <DateTime>[];
      for (final t in at.toList()..sort()) {
        if (t.isBefore(until) && (times.isEmpty || t.difference(times.last) >= const Duration(minutes: 12))) times.add(t);
      }
      if (times.isNotEmpty) out.add(FloatingAsk(day: day, key: key, times: times, until: until, from: from, after: after == null ? null : '${dayKey(day)} $after'));
    }

    // Late at night the coach lets the user sleep.
    final nightEnd = [s.isha.add(const Duration(hours: 4)), s.nextFajr].reduce((a, b) => a.isBefore(b) ? a : b);
    if (on('prayer')) {
      final minutes = switch (level) {
        TalkLevel.little => const [15],
        TalkLevel.normal => const [15, 45, 90],
        TalkLevel.lots => const [15, 35, 60, 90, 120],
      };
      for (final k in fardPrayers) {
        final (from, end) = s.windowOf(k)!;
        final night = k == 'isha';
        add(k, night ? nightEnd : end, [
          for (final m in minutes) from.add(Duration(minutes: m)),
          // and once more while there's still time
          if (night) from.add(const Duration(minutes: 150)) else end.subtract(const Duration(minutes: 20)),
        ], from: from);
        if (late && missed && !night) add('late_$k', s.isha, [end.add(const Duration(minutes: 30))], after: k);
      }
    }
    if (on('quran')) {
      List<DateTime> some(List<DateTime> all) => all.take(level.index + 1).toList();
      add('azkar_morning', s.dhuhr.subtract(const Duration(minutes: 10)),
          some([s.fajr.add(const Duration(minutes: 40)), s.sunrise.add(const Duration(hours: 1)), s.sunrise.add(const Duration(hours: 3))]));
      add('azkar_evening', s.isha,
          some([s.asr.add(const Duration(minutes: 30)), s.maghrib.subtract(const Duration(minutes: 50)), s.maghrib.add(const Duration(minutes: 30))]));
      add('quran', nightEnd,
          some([s.maghrib.add(const Duration(minutes: 40)), s.isha.add(const Duration(minutes: 55)), s.isha.add(const Duration(minutes: 120))]));
      final next = scheduleOf(DateTime(day.year, day.month, day.day + 1));
      if (missed) add('late_quran', next.dhuhr.subtract(const Duration(minutes: 20)), [next.sunrise.add(const Duration(minutes: 90))], after: 'quran');
    }
  }
  return out;
}
