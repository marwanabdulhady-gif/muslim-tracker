import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/logic/day_light.dart';
import 'package:muslim_leader/logic/day_line.dart';
import 'package:muslim_leader/logic/feast.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/rest_days.dart';
import 'package:muslim_leader/logic/season_life.dart';
import 'package:muslim_leader/logic/seasonal_resolver.dart';
import 'package:muslim_leader/logic/together.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/widgets/illustrations/figures.dart' show CoachMood;

void main() {
  final day = DateTime(2026, 6, 10, 13);
  DateTime plus(int n, [int hour = 13]) => DateTime(day.year, day.month, day.day + n, hour);

  group('days of rest', () {
    test('run from the whole first day to the moment she is back', () {
      final open = const RestDays().begin(day);
      expect(open.at(DateTime(2026, 6, 10)), isTrue);
      expect(open.dayNumber(plus(4)), 5);
      final back = open.end(plus(6));
      expect(back.at(plus(6, 9)), isTrue);
      expect(back.at(plus(6, 14)), isFalse);
      expect(back.touches(plus(6)), isTrue);
      expect(back.touches(plus(7)), isFalse);
      expect(RestDays.decode(back.encode()).encode(), back.encode());
      expect(RestDays.decode('nonsense').spans, isEmpty);
    });

    test('turned off the same day, they never were', () {
      expect(const RestDays().begin(day).end(plus(0, 20)).spans, isEmpty);
    });

    test('she is asked whether she is back only after her usual length', () {
      final first = const RestDays().begin(day);
      expect(first.asksBack(plus(5)), isFalse);
      expect(first.asksBack(plus(6)), isTrue);
      final second = first.end(plus(4)).begin(plus(28));
      expect(second.usualLength, 4);
      expect(second.asksBack(plus(28 + 4)), isTrue);
      expect(restSteps(second, plus(28 + 4), evening: true).single.id, 'rest_back');
      expect(restSteps(second, plus(28 + 2), evening: true), isEmpty);
    });

    test('nothing is guessed unless she asks for it', () {
      final known = const RestDays().begin(day).end(plus(5)).begin(plus(30)).end(plus(35));
      expect(known.next(plus(40)), isNull);
      final on = known.foresee(true);
      expect(on.next(plus(40)), DateTime(2026, 6, 10 + 60));
      expect(on.daysToNext(plus(58)), 2);
      expect(restSteps(on, plus(50), evening: true), isEmpty);
      expect(restSteps(on, plus(58), evening: false).single.id, 'rest_soon');
      expect(on.next(plus(75)), isNull); // long past: it no longer knows
      expect(const RestDays().foresee(true).knowStart(day).next(plus(3)), DateTime(2026, 6, 10 + 28));
      expect(const RestDays().knowStart(day).touches(day), isFalse);
    });

    test('fasts of Ramadan are added up to be made up, and no other days', () {
      // the 10th of Ramadan
      var d = DateTime(2027, 2, 1, 13);
      while (HijriCalendar.fromDate(d).hMonth != 9 || HijriCalendar.fromDate(d).hDay != 10) {
        d = DateTime(d.year, d.month, d.day + 1, 13);
      }
      DateTime at(int n, [int h = 13]) => DateTime(d.year, d.month, d.day + n, h);
      final open = const RestDays().begin(d);
      expect(open.owed(at(2)), 3);
      expect(open.end(at(5), lastLost: true).owed(at(20)), 6);
      expect(open.end(at(5, 3)).owed(at(20)), 5); // back before Fajr
      expect(const RestDays().begin(at(0, 20), fastStood: true).end(at(5), lastLost: true).owed(at(20)), 5);
      final some = open.end(at(5), lastLost: true).makeUp(2);
      expect(some.owed(at(40)), 4);
      expect(some.makeUp(9).owed(at(40)), 0);
      expect(const RestDays().begin(at(40)).end(at(45)).owed(at(60)), 0);
    });

    test('never leave the phone', () => expect(CloudBackup.isBackedUp(RestDays.key), isFalse));

    test('the day shows no prayer as open or missed, but keeps what was prayed', () {
      final s = PrayerSchedule.of(cities.first, day);
      final e = DailyEntry.createDefault('x');
      final entry = e.copyWith(prayerStatus: {...e.prayerStatus, 'fajr': PrayerDetails(fard: true)});
      final rest = const RestDays().begin(day);
      final line = layDay(entry: entry, schedule: s, now: s.asr.add(const Duration(minutes: 5)), habits: {'quran'}, resting: rest.at);
      final all = [...line.before, ...line.ahead];
      expect(line.prayer, isNull);
      expect([for (final x in all) if (x.kind == StopKind.prayer) x.id], ['fajr']);
      expect(all.any((x) => x.kind == StopKind.quran), isFalse);
      expect(all.any((x) => x.kind == StopKind.azkar), isTrue);
    });
  });

  group('the coach lives the seasons', () {
    Ambience at(SeasonalEvent season, DateTime Function(PrayerSchedule s) when, {bool resting = false}) {
      final s = PrayerSchedule.of(cities.first, day);
      return Ambience(light: DayLight.at(s, when(s)), season: season, resting: resting);
    }

    test('in Ramadan it wakes people to eat and breaks the fast with them', () {
      expect(seasonMood(at(SeasonalEvent.ramadan, (s) => s.fajr.subtract(const Duration(minutes: 60)))), CoachMood.drum);
      final suhoor = at(SeasonalEvent.ramadan, (s) => s.fajr.subtract(const Duration(minutes: 60)));
      expect([seasonMoodOn('habits', suhoor), seasonMoodOn('quran', suhoor)], [CoachMood.drum, null]);
      final maghrib = at(SeasonalEvent.ramadan, (s) => s.maghrib.add(const Duration(minutes: 5)));
      expect(seasonMood(maghrib), CoachMood.iftar);
      expect(maghrib.breaking, isTrue);
      expect(seasonMood(at(SeasonalEvent.ramadan, (s) => s.dhuhr)), isNull);
      final e = DailyEntry.createDefault('x');
      expect(deedOn('water', e, breaking: true), Deed.iftar);
      expect(actFor(e, e.copyWith(waterIntake: 1), breaking: true)!.move, CoachMood.iftar);
      expect(deedOn('water', e, fasting: true), isNull);
    });

    test('food and drink stay away from the hours of fasting', () {
      for (final page in ['water', 'household', 'habits', 'us', 'mood']) {
        final s = PrayerSchedule.of(cities.first, day);
        final a = Ambience(light: DayLight.at(s, s.dhuhr), season: SeasonalEvent.ramadan, fasting: true);
        expect(seasonMoodOn(page, a), isNot(anyOf(CoachMood.iftar, CoachMood.kahk)), reason: page);
      }
    });

    test('the sheep is fed before its season has a name', () {
      final s = PrayerSchedule.of(cities.first, day);
      final a = Ambience(light: DayLight.at(s, s.dhuhr), feast: Feast.on(month: 11, day: 25));
      expect(seasonMoodOn('habits', a), CoachMood.clover);
      expect(seasonSays(a), isNotEmpty);
    });

    test('days of rest share the feast and nothing else', () {
      expect(seasonMood(at(SeasonalEvent.eidFitr, (s) => s.dhuhr, resting: true)), CoachMood.eidi);
      for (final when in [(PrayerSchedule s) => s.maghrib.add(const Duration(minutes: 5)), (PrayerSchedule s) => s.fajr.subtract(const Duration(minutes: 60))]) {
        final a = at(SeasonalEvent.lastTenNights, when, resting: true);
        expect(seasonMood(a), isNull);
        expect(seasonSays(a), isEmpty);
      }
    });
  });
}
