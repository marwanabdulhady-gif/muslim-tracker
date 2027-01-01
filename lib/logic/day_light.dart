import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/preferences_provider.dart';
import 'prayer_schedule.dart';
import 'prayer_settings.dart';

/// The parts of the day, as the prayers divide it.
enum DayPart { night, fajr, duha, dhuhr, asr, maghrib, isha }

/// What the light is like at one moment: the sky, where the sun or moon
/// stands, and how the light colours the paper. Everything moves gradually
/// from one prayer to the next.
class DayLight {
  final DayPart part;
  final Color skyTop, skyLow; // overhead and at the horizon
  final Color land;

  /// The light on the paper: its colour, and how strongly it shows.
  final Color tint;
  final double tintAmount;

  final double stars; // 0 by day, 1 at night

  /// How far the sun is on its way from sunrise (0) to Maghrib (1); null when
  /// it's down.
  final double? sun;

  /// The same for the moon, from Maghrib to sunrise.
  final double? moon;

  /// In the ten minutes after a prayer comes in.
  final bool adhan;

  const DayLight._(this.part, this.skyTop, this.skyLow, this.land, this.tint, this.tintAmount, this.stars, this.sun, this.moon, this.adhan);

  /// Isha to Fajr, when the notebook is on its night paper.
  bool get isNight => part == DayPart.night || part == DayPart.isha;

  factory DayLight.at(PrayerSchedule s, DateTime now) {
    Duration min(int m) => Duration(minutes: m);
    // Dawn and dusk take up to 40 minutes on the sun's side of the horizon.
    final keys = <(DateTime, _Key)>[
      (s.fajr, _night),
      (s.fajr.add((s.sunrise.difference(s.fajr)) * 0.45), _dawn),
      (s.sunrise, _sunrise),
      (s.sunrise.add(min(75)), _duha),
      (s.dhuhr, _noon),
      (s.asr, _asr),
      (s.maghrib.subtract(min(40)), _golden),
      (s.maghrib, _sunset),
      (s.maghrib.add((s.isha.difference(s.maghrib)) * 0.5), _dusk),
      (s.isha, _night),
    ];
    var key = _night;
    if (now.isAfter(keys.first.$1) && now.isBefore(keys.last.$1)) {
      for (var i = 0; i + 1 < keys.length; i++) {
        final (from, a) = keys[i];
        final (to, b) = keys[i + 1];
        if (now.isBefore(from) || !now.isBefore(to)) continue;
        key = a.lerp(b, now.difference(from).inSeconds / math.max(1, to.difference(from).inSeconds));
        break;
      }
    }

    final part = now.isBefore(s.fajr)
        ? DayPart.night
        : now.isBefore(s.sunrise)
            ? DayPart.fajr
            : now.isBefore(s.dhuhr)
                ? DayPart.duha
                : now.isBefore(s.asr)
                    ? DayPart.dhuhr
                    : now.isBefore(s.maghrib)
                        ? DayPart.asr
                        : now.isBefore(s.isha)
                            ? DayPart.maghrib
                            : DayPart.isha;

    final up = !now.isBefore(s.sunrise) && now.isBefore(s.maghrib);
    final dayLength = s.maghrib.difference(s.sunrise).inSeconds;
    final nightLength = 24 * 3600 - dayLength;
    final sinceMaghrib = now.difference(s.maghrib).inSeconds;
    final adhan = [s.fajr, s.dhuhr, s.asr, s.maghrib, s.isha].any((t) => !now.isBefore(t) && now.isBefore(t.add(min(10))));
    return DayLight._(
      part,
      key.top,
      key.low,
      key.land,
      key.tint,
      key.amount,
      key.stars,
      up ? now.difference(s.sunrise).inSeconds / dayLength : null,
      up ? null : ((sinceMaghrib < 0 ? sinceMaghrib + 24 * 3600 : sinceMaghrib) / nightLength).clamp(0.0, 1.0),
      adhan,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DayLight &&
      other.part == part &&
      other.skyTop == skyTop &&
      other.skyLow == skyLow &&
      other.tint == tint &&
      other.tintAmount == tintAmount &&
      other.sun == sun &&
      other.moon == moon &&
      other.adhan == adhan;

  @override
  int get hashCode => Object.hash(part, skyTop, skyLow, tint, tintAmount, sun, moon, adhan);
}

class _Key {
  final Color top, low, land, tint;
  final double amount, stars;
  const _Key(this.top, this.low, this.land, this.tint, this.amount, this.stars);

  _Key lerp(_Key o, double t) {
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    double d(double a, double b) => a + (b - a) * t;
    return _Key(l(top, o.top), l(low, o.low), l(land, o.land), l(tint, o.tint), d(amount, o.amount), d(stars, o.stars));
  }
}

const _night = _Key(Color(0xFF25325A), Color(0xFF4A5C8C), Color(0xFF3D5560), Color(0xFFE3DCD6), 0.55, 1);
const _dawn = _Key(Color(0xFF6A7DB2), Color(0xFFF0B9A6), Color(0xFF6F8A84), Color(0xFFDCE6F4), 0.75, 0.35);
const _sunrise = _Key(Color(0xFFA5C9E4), Color(0xFFFBD3A2), Color(0xFF93AE84), Color(0xFFFFE8D2), 0.75, 0);
const _duha = _Key(Color(0xFF8FC8EC), Color(0xFFDFF1F7), Color(0xFF9CBF86), Color(0xFFFFFBEE), 0.6, 0);
const _noon = _Key(Color(0xFF74B8E8), Color(0xFFCFE9F6), Color(0xFF97BD7E), Color(0xFFFFFDF6), 0.8, 0);
const _asr = _Key(Color(0xFF8FC1E0), Color(0xFFF7E6B9), Color(0xFFA9B977), Color(0xFFFFEFC6), 0.7, 0);
const _golden = _Key(Color(0xFF9FB7D4), Color(0xFFF8C486), Color(0xFFA8A66C), Color(0xFFFFE3B4), 0.85, 0);
const _sunset = _Key(Color(0xFF7D6FA3), Color(0xFFF29A68), Color(0xFF7F7A63), Color(0xFFFBD3B4), 0.85, 0.1);
const _dusk = _Key(Color(0xFF3F4678), Color(0xFFB07A96), Color(0xFF55616A), Color(0xFFEAD6DC), 0.8, 0.6);

/// The light now, in steps of five minutes so the pages aren't rebuilt for a
/// change nobody can see.
final dayLightProvider = Provider<DayLight>((ref) {
  final now = ref.watch(timeProvider);
  final step = DateTime(now.year, now.month, now.day, now.hour, now.minute - now.minute % 5);
  final schedule = PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider));
  // A prayer can come in between two steps; the page shouldn't lag behind it.
  final passed = [schedule.fajr, schedule.isha].where((t) => t.isAfter(step) && !t.isAfter(now));
  return DayLight.at(schedule, passed.isEmpty ? step : passed.last);
});
