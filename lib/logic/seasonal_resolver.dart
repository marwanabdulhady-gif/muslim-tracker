import 'package:flutter/foundation.dart';
import 'package:hijri/hijri_calendar.dart';

/// Seasons the notebook dresses up for, keyed by the Hijri calendar.
///
/// Windows follow the way the Hijri day is read: a new day begins at
/// sunset, so the night of the 21st of Ramadan is already the last ten
/// nights, and the eve of Arafah is dressed on the 8th's evening.
enum SeasonalEvent {
  none,

  /// 1–20 Ramadan (from the maghrib of 29/30 Sha'ban until maghrib of the 20th).
  ramadan,

  /// The last ten nights — same month, dialled up. From the maghrib of the 20th.
  lastTenNights,

  /// Eid al-Fitr: the takbir night through 3 Shawwal.
  eidFitr,

  /// The first nine days of Dhul-Hijjah; [SeasonalPhase.isArafah] on the 9th.
  dhulHijjah,

  /// Eid al-Adha and Tashreeq, 10–13 Dhul-Hijjah.
  eidAdha,

  /// Muharram 1–10 — fresh Hijri year; [SeasonalPhase.isAshura] on the 10th.
  muharram,

  /// Isra' wal-Mi'raj — 27 Rajab (from its maghrib).
  israMiraj,
}

/// Where inside a season the clock is — the numbers banners and cards need,
/// resolved once so they never disagree.
@immutable
class SeasonalPhase {
  const SeasonalPhase({
    this.hijriYear = 0,
    this.hijriMonth = 0,
    this.hijriDay = 0,
    this.afterMaghrib = false,
    this.isArafah = false,
    this.oddNight = false,
    this.tashreeqDay = false,
    this.isAshura = false,
  });

  static const SeasonalPhase none = SeasonalPhase();

  final int hijriYear;
  final int hijriMonth;
  final int hijriDay;

  /// True from maghrib on: the new Hijri day has already begun.
  final bool afterMaghrib;

  /// 9 Dhul-Hijjah (from the maghrib of the 8th).
  final bool isArafah;

  /// An odd night of the last ten (21, 23, 25, 27, 29).
  final bool oddNight;

  /// 11–13 Dhul-Hijjah.
  final bool tashreeqDay;

  /// 10 Muharram (Ashura).
  final bool isAshura;

  bool get hasDate => hijriMonth != 0;

  /// Day number inside Ramadan 1–20, or 0 outside.
  int get ramadanDay => hijriMonth == 9 && hijriDay <= 20 ? hijriDay : 0;

  /// Night number of the last ten (21–30), 0 outside.
  int get lastTenNight =>
      hijriMonth == 9 && hijriDay >= 21 ? hijriDay : 0;

  @override
  bool operator ==(Object other) =>
      other is SeasonalPhase &&
      other.hijriYear == hijriYear &&
      other.hijriMonth == hijriMonth &&
      other.hijriDay == hijriDay &&
      other.afterMaghrib == afterMaghrib &&
      other.isArafah == isArafah &&
      other.oddNight == oddNight &&
      other.tashreeqDay == tashreeqDay &&
      other.isAshura == isAshura;

  @override
  int get hashCode => Object.hash(
        hijriYear,
        hijriMonth,
        hijriDay,
        afterMaghrib,
        isArafah,
        oddNight,
        tashreeqDay,
        isAshura,
      );
}

/// What the calendar says right now.
@immutable
class SeasonalResolution {
  const SeasonalResolution(this.event, this.phase);

  final SeasonalEvent event;
  final SeasonalPhase phase;

  bool get isNone => event == SeasonalEvent.none;

  @override
  bool operator ==(Object other) =>
      other is SeasonalResolution &&
      other.event == event &&
      other.phase == phase;

  @override
  int get hashCode => Object.hash(event, phase);
}

/// Reads the Hijri calendar the way it is read: a day begins at sunset.
///
/// The date seasons care about is the day *after* local maghrib — not
/// Gregorian midnight — so the night of the 21st, the takbir night of Eid
/// and the eve of Arafah are all dressed on the night they belong to.
/// Without a location the maghrib falls back to 18:00.
class SeasonalResolver {
  SeasonalResolver._();

  /// Used when no prayer times are known yet.
  static const int fallbackMaghribHour = 18;

  /// The Gregorian day whose Hijri date applies at [now].
  static DateTime effectiveDay(DateTime now, {DateTime? maghrib}) {
    final cut = maghrib ?? DateTime(now.year, now.month, now.day, fallbackMaghribHour);
    final after = !now.isBefore(cut);
    return DateTime(now.year, now.month, now.day + (after ? 1 : 0));
  }

  /// Whether [t] is between Fajr and Maghrib of a day in Ramadan.
  static bool isFastingTime(DateTime t, {required DateTime fajr, required DateTime maghrib, int offsetDays = 0}) {
    if (t.isBefore(fajr) || !t.isBefore(maghrib)) return false;
    final event = resolve(now: t, maghrib: maghrib, offsetDays: offsetDays).event;
    return event == SeasonalEvent.ramadan || event == SeasonalEvent.lastTenNights;
  }

  static bool inRamadan(DateTime day, [int offsetDays = 0]) => HijriCalendar.fromDate(DateTime(day.year, day.month, day.day + offsetDays, 12)).hMonth == 9;

  /// The Hijri date at [now], shifted by the moon-sighting offset, and how many
  /// days its month has.
  static ({int year, int month, int day, int monthDays}) hijri(DateTime now, {DateTime? maghrib, int offsetDays = 0}) {
    final h = HijriCalendar.fromDate(effectiveDay(now, maghrib: maghrib));
    // the hijri package can't add days, so roll the month and the year here
    var y = h.hYear;
    var m = h.hMonth;
    var d = h.hDay + offsetDays;
    while (d > h.getDaysInMonth(y, m)) {
      d -= h.getDaysInMonth(y, m);
      m++;
      if (m > 12) {
        m = 1;
        y++;
      }
    }
    while (d < 1) {
      m--;
      if (m < 1) {
        m = 12;
        y--;
      }
      d += h.getDaysInMonth(y, m);
    }
    return (year: y, month: m, day: d, monthDays: h.getDaysInMonth(y, m));
  }

  static SeasonalResolution resolve({
    required DateTime now,
    DateTime? maghrib,
    int offsetDays = 0,
  }) {
    final cut = maghrib ?? DateTime(now.year, now.month, now.day, fallbackMaghribHour);
    final after = !now.isBefore(cut);
    final (:year, :month, :day, monthDays: _) = hijri(now, maghrib: maghrib, offsetDays: offsetDays);

    SeasonalEvent event = SeasonalEvent.none;
    if (month == 9) {
      event = day >= 21 ? SeasonalEvent.lastTenNights : SeasonalEvent.ramadan;
    } else if (month == 10 && day <= 3) {
      event = SeasonalEvent.eidFitr;
    } else if (month == 12 && day <= 9) {
      event = SeasonalEvent.dhulHijjah;
    } else if (month == 12 && day <= 13) {
      event = SeasonalEvent.eidAdha;
    } else if (month == 1 && day <= 10) {
      event = SeasonalEvent.muharram;
    } else if (month == 7 && day == 27) {
      event = SeasonalEvent.israMiraj;
    }

    if (event == SeasonalEvent.none) {
      return const SeasonalResolution(SeasonalEvent.none, SeasonalPhase.none);
    }

    final phase = SeasonalPhase(
      hijriYear: year,
      hijriMonth: month,
      hijriDay: day,
      afterMaghrib: after,
      isArafah: month == 12 && day == 9,
      oddNight: month == 9 && day >= 21 && day.isOdd,
      tashreeqDay: month == 12 && day >= 11 && day <= 13,
      isAshura: month == 1 && day == 10,
    );
    return SeasonalResolution(event, phase);
  }

  /// A one-line greeting for banners, in the language of the UI.
  static String greeting(SeasonalResolution r, String lang) {
    final ar = lang == 'ar';
    switch (r.event) {
      case SeasonalEvent.none:
        return '';
      case SeasonalEvent.ramadan:
        final n = r.phase.ramadanDay;
        return ar ? 'رمضان $n — يوم من النور' : 'Ramadan $n — a day of light';
      case SeasonalEvent.lastTenNights:
        final n = r.phase.lastTenNight;
        if (r.phase.oddNight) {
          return ar ? 'ليلة $n — ليلة مباركة' : 'Night $n — a blessed night';
        }
        return ar ? 'العشر الأواخر — ليلة $n' : 'The last ten — night $n';
      case SeasonalEvent.eidFitr:
        return ar ? 'عيد فطر مبارك' : 'Eid Mubarak';
      case SeasonalEvent.dhulHijjah:
        if (r.phase.isArafah) {
          if (r.phase.afterMaghrib) {
            return ar ? 'ليلة عرفة — استعد للدعاء والصيام' : 'Eve of Arafah — prepare for dua';
          }
          return ar ? 'يوم عرفة — يوم الدعاء والصيام' : 'Day of Arafah — fasting & dua';
        }
        return ar
            ? 'العشر من ذي الحجة — يوم ${r.phase.hijriDay}'
            : 'First ten of Dhul-Hijjah — day ${r.phase.hijriDay}';
      case SeasonalEvent.eidAdha:
        if (r.phase.tashreeqDay) return ar ? 'أيام التشريق' : 'Days of Tashreeq';
        return ar ? 'عيد أضحى مبارك' : 'Eid al-Adha Mubarak';
      case SeasonalEvent.muharram:
        if (r.phase.isAshura) {
          return ar ? 'يوم عاشوراء — صيام وذكر' : 'Ashura — fasting & dhikr';
        }
        if (r.phase.hijriDay == 1) {
          return ar ? 'سنة هجرية جديدة — مبارك' : 'New Hijri year — Mubarak';
        }
        return ar
            ? 'محرم ${r.phase.hijriDay} — أيام النور'
            : 'Muharram ${r.phase.hijriDay} — days of light';
      case SeasonalEvent.israMiraj:
        return ar ? 'ليلة الإسراء والمعراج' : 'Isra’ wal-Mi‘raj night';
    }
  }
}
