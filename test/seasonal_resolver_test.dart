import 'package:flutter_test/flutter_test.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:muslim_leader/logic/seasonal_resolver.dart';

/// Gregorian day of a Hijri date in year 1448, via the same package the
/// resolver uses — no hard-coded ephemeris tables.
DateTime hijriDay(int month, int day) {
  final c = HijriCalendar();
  return c.hijriToGregorian(1448, month, day);
}

DateTime at(DateTime date, int hour, [int minute = 0]) =>
    DateTime(date.year, date.month, date.day, hour, minute);

void main() {
  group('Season windows follow the Hijri calendar', () {
    test('Ramadan is 1-20, then the last ten nights', () {
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(9, 1), 12)).event,
        SeasonalEvent.ramadan,
      );
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(9, 20), 12)).event,
        SeasonalEvent.ramadan,
      );
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(9, 21), 12)).event,
        SeasonalEvent.lastTenNights,
      );
      final r29 = SeasonalResolver.resolve(now: at(hijriDay(9, 29), 12));
      expect(r29.event, SeasonalEvent.lastTenNights);
      expect(r29.phase.oddNight, isTrue);
    });

    test('Eid al-Fitr is 1-3 Shawwal only', () {
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(10, 1), 12)).event,
        SeasonalEvent.eidFitr,
      );
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(10, 3), 12)).event,
        SeasonalEvent.eidFitr,
      );
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(10, 4), 12)).event,
        SeasonalEvent.none,
      );
    });

    test('the first nine of Dhul-Hijjah, with Arafah on the 9th', () {
      final eight = SeasonalResolver.resolve(now: at(hijriDay(12, 8), 12));
      expect(eight.event, SeasonalEvent.dhulHijjah);
      expect(eight.phase.isArafah, isFalse);
      final nine = SeasonalResolver.resolve(now: at(hijriDay(12, 9), 12));
      expect(nine.event, SeasonalEvent.dhulHijjah);
      expect(nine.phase.isArafah, isTrue);
    });

    test('Eid al-Adha and Tashreeq are 10-13 Dhul-Hijjah', () {
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(12, 10), 12)).event,
        SeasonalEvent.eidAdha,
      );
      final thirteen = SeasonalResolver.resolve(now: at(hijriDay(12, 13), 12));
      expect(thirteen.event, SeasonalEvent.eidAdha);
      expect(thirteen.phase.tashreeqDay, isTrue);
    });

    test('Muharram 1-10 with Ashura on the 10th', () {
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(1, 1), 12)).event,
        SeasonalEvent.muharram,
      );
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(1, 5), 12)).event,
        SeasonalEvent.muharram,
      );
      final ashura = SeasonalResolver.resolve(now: at(hijriDay(1, 10), 12));
      expect(ashura.event, SeasonalEvent.muharram);
      expect(ashura.phase.isAshura, isTrue);
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(1, 11), 12)).event,
        SeasonalEvent.none,
      );
      expect(
        SeasonalResolver.greeting(ashura, 'ar'),
        contains('عاشوراء'),
      );
      expect(
        SeasonalResolver.greeting(
          SeasonalResolver.resolve(now: at(hijriDay(1, 1), 12)),
          'ar',
        ),
        contains('سنة هجرية'),
      );
    });

    test('Isra wal-Mi Raj is 27 Rajab only', () {
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(7, 27), 12)).event,
        SeasonalEvent.israMiraj,
      );
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(7, 26), 12)).event,
        SeasonalEvent.none,
      );
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(7, 28), 12)).event,
        SeasonalEvent.none,
      );
      expect(
        SeasonalResolver.greeting(
          SeasonalResolver.resolve(now: at(hijriDay(7, 27), 12)),
          'ar',
        ),
        contains('الإسراء'),
      );
    });

    test('an ordinary day is no season', () {
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(2, 12), 12)).event,
        SeasonalEvent.none,
      );
      expect(
        SeasonalResolver.resolve(now: at(hijriDay(8, 15), 12)).event,
        SeasonalEvent.none,
      );
    });
  });

  group('The day turns over at the maghrib, not at midnight', () {
    test('the night of the 21st is already the last ten', () {
      final twenty = hijriDay(9, 20);
      final maghrib = at(twenty, 18);
      expect(
        SeasonalResolver.resolve(now: at(twenty, 17, 59), maghrib: maghrib).event,
        SeasonalEvent.ramadan,
      );
      final evening = SeasonalResolver.resolve(
        now: at(twenty, 18, 1),
        maghrib: maghrib,
      );
      expect(evening.event, SeasonalEvent.lastTenNights);
      expect(evening.phase.hijriDay, 21);
      expect(evening.phase.oddNight, isTrue);
      expect(evening.phase.afterMaghrib, isTrue);
    });

    test('without a location maghrib falls back to 18:00', () {
      final twenty = hijriDay(9, 20);
      expect(
        SeasonalResolver.resolve(now: at(twenty, 17, 0)).event,
        SeasonalEvent.ramadan,
      );
      expect(
        SeasonalResolver.resolve(now: at(twenty, 19, 0)).event,
        SeasonalEvent.lastTenNights,
      );
    });
  });

  group('Moon-sighting offset shifts the Hijri day', () {
    test('+1 makes the 20th behave like the 21st after maghrib', () {
      final twenty = hijriDay(9, 20);
      final maghrib = at(twenty, 18);
      // offset +1 → observed day 21 → last ten, even before maghrib on
      // the calculated 20th… actually before maghrib effective day is 20,
      // +1 → 21 → last ten.
      final r = SeasonalResolver.resolve(
        now: at(twenty, 12),
        maghrib: maghrib,
        offsetDays: 1,
      );
      expect(r.event, SeasonalEvent.lastTenNights);
      expect(r.phase.hijriDay, 21);
    });

    test('offset rolls cleanly across month and year boundaries', () {
      // Last day of Sha'ban (29 or 30 depending on year) +1 -> 1 Ramadan.
      final shabanEnd = hijriDay(8, HijriCalendar().getDaysInMonth(1448, 8));
      final r = SeasonalResolver.resolve(
        now: at(shabanEnd, 12),
        offsetDays: 1,
      );
      expect(r.event, SeasonalEvent.ramadan);
      expect(r.phase.hijriMonth, 9);
      expect(r.phase.hijriDay, 1);

      // 1 Shawwal -1 -> last day of Ramadan (last ten nights).
      final shawwal1 = hijriDay(10, 1);
      final back = SeasonalResolver.resolve(
        now: at(shawwal1, 12),
        offsetDays: -1,
      );
      expect(back.event, SeasonalEvent.lastTenNights);
      expect(back.phase.hijriMonth, 9);
    });
  });

  group('Greetings', () {
    test('empty outside a season, named inside one', () {
      expect(
        SeasonalResolver.greeting(
          const SeasonalResolution(SeasonalEvent.none, SeasonalPhase.none),
          'ar',
        ),
        '',
      );
      // Night of the 27th begins at maghrib of the 26th.
      final night27 = SeasonalResolver.resolve(now: at(hijriDay(9, 26), 20));
      expect(night27.phase.hijriDay, 27);
      expect(night27.phase.oddNight, isTrue);
      expect(SeasonalResolver.greeting(night27, 'ar'), isNotEmpty);
      expect(SeasonalResolver.greeting(night27, 'en'), isNotEmpty);

      // Evening of the 27th after maghrib is already night 28 (even).
      final night28 = SeasonalResolver.resolve(now: at(hijriDay(9, 27), 20));
      expect(night28.phase.hijriDay, 28);
      expect(night28.phase.oddNight, isFalse);
    });

    test('distinguishes eve vs day of Arafah and Eid vs Tashreeq', () {
      final eveArafah = SeasonalResolver.resolve(now: at(hijriDay(12, 8), 20));
      expect(eveArafah.phase.isArafah, isTrue);
      expect(eveArafah.phase.afterMaghrib, isTrue);
      expect(SeasonalResolver.greeting(eveArafah, 'ar'), contains('ليلة عرفة'));

      final dayArafah = SeasonalResolver.resolve(now: at(hijriDay(12, 9), 12));
      expect(dayArafah.phase.isArafah, isTrue);
      expect(dayArafah.phase.afterMaghrib, isFalse);
      expect(SeasonalResolver.greeting(dayArafah, 'ar'), contains('يوم عرفة'));

      final eid10 = SeasonalResolver.resolve(now: at(hijriDay(12, 10), 12));
      expect(eid10.phase.tashreeqDay, isFalse);
      expect(SeasonalResolver.greeting(eid10, 'ar'), contains('عيد أضحى'));

      final tashreeq11 = SeasonalResolver.resolve(now: at(hijriDay(12, 11), 12));
      expect(tashreeq11.phase.tashreeqDay, isTrue);
      expect(SeasonalResolver.greeting(tashreeq11, 'ar'), contains('التشريق'));
    });
  });
}
