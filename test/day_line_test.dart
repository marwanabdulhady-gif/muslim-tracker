import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/moments.dart';
import 'package:muslim_leader/logic/day_line.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';

void main() {
  final day = DateTime(2026, 12, 21);
  final s = PrayerSchedule.of(cityById(null), day);
  const all = {'prayer', 'quran', 'tasks'};
  DailyEntry entry({List<String> prayed = const [], String task = '', bool done = false}) {
    final e = DailyEntry.createDefault('x');
    return e.copyWith(
      mainTask: task,
      mainTaskCompleted: done,
      azkar: {'morning': false, 'evening': false},
      prayerStatus: {...e.prayerStatus, for (final k in prayed) k: PrayerDetails(fard: true)},
    );
  }

  List<String> ids(List<DayStop> stops) => [for (final x in stops) x.id];

  test('at Asr the unprayed Asr is now, and the day is split around it', () {
    final line = layDay(entry: entry(prayed: ['fajr', 'dhuhr'], task: 'Slides'), schedule: s, now: s.asr.add(const Duration(minutes: 5)), habits: all);
    expect(line.prayer, 'asr');
    expect(ids(line.before), ['fajr', 'dhuhr']); // morning adhkar are over, and not held against them
    expect(ids(line.ahead), ['task', 'evening', 'maghrib', 'quran', 'isha', 'sleep']);
  });

  test('a prayer logged moves behind, and a missed one stays open', () {
    final line = layDay(entry: entry(prayed: ['asr']), schedule: s, now: s.asr.add(const Duration(minutes: 5)), habits: all);
    expect(line.prayer, isNull);
    expect([for (final x in line.before) (x.id, x.done)], [('fajr', false), ('dhuhr', false), ('asr', true)]);
  });

  test('something done early is already behind', () {
    final line = layDay(entry: entry(task: 'Slides', done: true).copyWith(quranRead: true), schedule: s, now: s.dhuhr, habits: all);
    expect(ids(line.before), containsAll(['quran', 'task']));
    expect(ids(line.ahead), ['asr', 'evening', 'maghrib', 'isha', 'sleep']);
  });

  test('a past day is all behind, a coming one all ahead', () {
    final past = layDay(entry: entry(task: 'Slides'), schedule: s, now: day.add(const Duration(days: 3)), habits: all);
    expect(past.ahead, isEmpty);
    expect(past.prayer, isNull);
    final coming = layDay(entry: entry(), schedule: s, now: day.subtract(const Duration(hours: 5)), habits: all);
    expect(coming.before, isEmpty);
  });

  test('moments take their place, and what is not tracked stays off', () {
    final at = s.dhuhr.add(const Duration(minutes: 30));
    final line = layDay(
        entry: entry(prayed: ['fajr', 'dhuhr'], task: 'Slides'), schedule: s, now: s.asr.subtract(const Duration(minutes: 5)), habits: const {'prayer'}, moments: [Moment(id: 'm', at: at, text: 'Lunch')]);
    expect(ids(line.before), ['fajr', 'dhuhr', 'm']);
    expect(ids(line.ahead), ['asr', 'maghrib', 'isha']);
  });
}
