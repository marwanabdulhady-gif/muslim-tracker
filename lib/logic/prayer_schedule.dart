import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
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

  /// When the day is winding down: two hours after Isha, and not past eleven.
  DateTime get bedtime {
    final late = isha.add(const Duration(hours: 2)), eleven = DateTime(day.year, day.month, day.day, 23);
    return late.isBefore(eleven) ? late : (isha.isAfter(eleven) ? isha : eleven);
  }

  PrayerSchedule._(this.day, this.fajr, this.sunrise, this.dhuhr, this.asr, this.maghrib, this.isha, this.nextFajr);

  /// By the user's saved [rules], so every page, reminder and the widget agree.
  factory PrayerSchedule.of(City city, DateTime day, {PrayerRules? rules}) {
    final r = rules ?? PrayerRules.saved();
    final params = (r.method.method ?? city.method).getParameters()..madhab = r.school.madhab;
    final coords = Coordinates(city.lat, city.lng);
    final d = DateTime(day.year, day.month, day.day);
    final t = PrayerTimes(coords, DateComponents.from(d), params);
    final n = PrayerTimes(coords, DateComponents.from(d.add(const Duration(days: 1))), params);
    return PrayerSchedule._(d, t.fajr, t.sunrise, t.dhuhr, t.asr, t.maghrib, t.isha, n.fajr);
  }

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

/// The obligatory prayers of [s] still to come in after [now], without the ones
/// already in the journal ([logged]: travellers join two).
List<(String, DateTime)> prayersComingIn(PrayerSchedule s, DateTime now, Set<String> logged) => [
      for (final k in const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'])
        if (!logged.contains(k) && s.timeOf(k)!.isAfter(now)) (k, s.timeOf(k)!),
    ];

/// Ticks every 30 seconds so countdowns and "missed" states stay fresh. It
/// stops while the app isn't on the screen, where the floating coach would
/// otherwise keep it going all day, and has the time right on coming back.
final nowProvider = StreamProvider<DateTime>((ref) {
  final out = StreamController<DateTime>();
  Timer? tick;
  void go() {
    out.add(DateTime.now());
    tick ??= Timer.periodic(const Duration(seconds: 30), (_) => out.add(DateTime.now()));
  }

  void stop() {
    tick?.cancel();
    tick = null;
  }

  final life = AppLifecycleListener(onHide: stop, onShow: go);
  ref.onDispose(() {
    life.dispose();
    stop();
    out.close();
  });
  go();
  return out.stream;
});

/// The hour the app goes by, there from the first frame.
final timeProvider = Provider<DateTime>((ref) => ref.watch(nowProvider).value ?? DateTime.now());

DateTime currentTime(WidgetRef ref) => ref.watch(timeProvider);

/// Schedule for the day currently open in the journal.
final scheduleProvider = Provider<PrayerSchedule>((ref) {
  final city = ref.watch(cityProvider);
  final day = ref.watch(currentDateProvider);
  return PrayerSchedule.of(city, day, rules: ref.watch(prayerRulesProvider));
});

bool isSameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
