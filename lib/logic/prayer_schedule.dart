import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/cities.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart';
import 'prayer_settings.dart';

enum PrayerState { upcoming, current, passed }

/// Prayer times for one calendar day in one city, plus each prayer's window.
class PrayerSchedule {
  final DateTime day;
  final DateTime fajr, sunrise, dhuhr, asr, maghrib, isha, nextFajr;

  PrayerSchedule._(this.day, this.fajr, this.sunrise, this.dhuhr, this.asr, this.maghrib, this.isha, this.nextFajr);

  /// Times for [day] in [city].
  ///
  /// The school and the high-latitude rule are **read from settings by
  /// default**, so every caller — the countdown on the Today page, the adhan
  /// notification, the home-screen widget, the Maghrib that decides whether the
  /// Hijri day has turned over — all follow the same choice without any of them
  /// having to remember to pass it.
  ///
  /// They used to be `..madhab = Madhab.shafi`, hard-coded. Asr is the one
  /// prayer the four Sunni schools genuinely disagree on, and the Hanafi time
  /// is **later** — by roughly 25 to 40 minutes on a summer afternoon. Every
  /// Hanafi user was being told Asr had begun when by their own school it had
  /// not. The default is still `shafi`, so nobody's times move unless they ask.
  factory PrayerSchedule.of(City city, DateTime day,
      {AsrMadhab? madhab, HighLatitudeChoice? highLatitude, CalculationMethodChoice? method}) {
    final m = madhab ?? readMadhab();
    final h = highLatitude ?? readHighLatitude();
    final methodChoice = method ?? readCalculationMethod();
    final d = DateTime(day.year, day.month, day.day);
    // Roadmap 17: memoise. The same day/city/settings are recomputed by the
    // countdown, notifications, widget sync and seasonal resolver; the
    // astronomy does not change between those calls. The key carries every
    // input that can move a time, so changing madhab/method/high-latitude
    // or city simply misses the cache — no explicit invalidation to forget.
    final key = '${city.id}|${city.lat}|${city.lng}|${city.method.name}|'
        '${d.year}-${d.month}-${d.day}|${m.name}|${h.name}|${methodChoice.name}';
    final hit = _cache.remove(key);
    if (hit != null) {
      _cache[key] = hit; // refresh LRU position
      return hit;
    }
    final coords = Coordinates(city.lat, city.lng);
    final params = (methodChoice.adhanValue ?? city.method).getParameters()
      ..madhab = m.adhanValue
      // Was left at the library default. It still is for anyone who has not
      // chosen — `automatic` reproduces the old behaviour everywhere below 48°
      // and applies the library authors' own recommendation above it.
      ..highLatitudeRule = highLatitudeRuleFor(h, city.lat);
    final t = PrayerTimes(coords, DateComponents.from(d), params);
    final n = PrayerTimes(coords, DateComponents.from(d.add(const Duration(days: 1))), params);
    final schedule = PrayerSchedule._(d, t.fajr, t.sunrise, t.dhuhr, t.asr, t.maghrib, t.isha, n.fajr);
    _cache[key] = schedule;
    while (_cache.length > _maxCachedSchedules) {
      _cache.remove(_cache.keys.first);
    }
    return schedule;
  }

  /// Bounded LRU of computed schedules (roadmap 17). 32 entries covers a
  /// month of one city or a few days across settings changes; each entry is
  /// seven DateTimes, so the ceiling is trivially small.
  static const _maxCachedSchedules = 32;
  // Default map literal is insertion-ordered (LinkedHashMap), which is the LRU order.
  static final _cache = <String, PrayerSchedule>{};

  @visibleForTesting
  static int get debugCacheSize => _cache.length;

  @visibleForTesting
  static void debugClearCache() => _cache.clear();

  /// Start time shown next to a prayer.
  DateTime? timeOf(String key) => switch (key) {
        'fajr' => fajr,
        'duha' => sunrise.add(const Duration(minutes: 15)),
        'dhuhr' => dhuhr,
        'asr' => asr,
        'maghrib' => maghrib,
        'isha' => isha,
        'witr' => isha,
        _ => null,
      };

  /// [start, end) window in which the prayer counts as "on time".
  (DateTime, DateTime)? windowOf(String key) => switch (key) {
        'fajr' => (fajr, sunrise),
        'duha' => (sunrise.add(const Duration(minutes: 15)), dhuhr.subtract(const Duration(minutes: 10))),
        'dhuhr' => (dhuhr, asr),
        'asr' => (asr, maghrib),
        'maghrib' => (maghrib, isha),
        'isha' => (isha, nextFajr),
        'witr' => (isha, nextFajr),
        _ => null,
      };

  PrayerState stateOf(String key, DateTime now) {
    final w = windowOf(key);
    if (w == null) return PrayerState.upcoming;
    if (now.isBefore(w.$1)) return PrayerState.upcoming;
    if (now.isBefore(w.$2)) return PrayerState.current;
    return PrayerState.passed;
  }

  bool isOnTime(String key, DateTime when) => stateOf(key, when) == PrayerState.current;

  /// The obligatory prayer whose time we're in right now (or null before Fajr).
  String? currentFard(DateTime now) {
    for (final k in const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      if (stateOf(k, now) == PrayerState.current) return k;
    }
    return null;
  }

  /// Next obligatory prayer to start after [now] (today), or null if none left.
  String? nextFard(DateTime now) {
    for (final k in const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      if (now.isBefore(timeOf(k)!)) return k;
    }
    return null;
  }
}

/// Ticks every 30 seconds so countdowns and "missed" states stay fresh.
final nowProvider = StreamProvider<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 30), (_) => DateTime.now());
});

DateTime currentTime(WidgetRef ref) => ref.watch(nowProvider).value ?? DateTime.now();

/// Schedule for the day currently open in the journal.
final scheduleProvider = Provider<PrayerSchedule>((ref) {
  final city = ref.watch(cityProvider);
  final day = ref.watch(currentDateProvider);
  // Watch the prayer settings so changing madhab / method / high-latitude
  // in Settings re-reads the times immediately instead of on next launch.
  final madhab = ref.watch(madhabProvider);
  final highLatitude = ref.watch(highLatitudeProvider);
  final method = ref.watch(calculationMethodProvider);
  return PrayerSchedule.of(city, day, madhab: madhab, highLatitude: highLatitude, method: method);
});

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
