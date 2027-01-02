import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/heritage_rooms.dart';
import '../providers/feast_provider.dart';
import '../providers/preferences_provider.dart' show heritageRoomProvider, roomLookProvider;
import '../providers/rukhsah_provider.dart';
import '../providers/seasonal_provider.dart';
import 'day_light.dart';
import 'feast.dart';
import 'prayer_schedule.dart';
import 'room_look.dart';
import 'seasonal_resolver.dart';

/// What floats across the pages.
enum Drift {
  /// Specks of dust in the window's light.
  motes,

  /// Fireflies, after dark.
  fireflies,

  /// Small gold stars, in Ramadan and on the nights of the Hijri year.
  stars,

  /// Leaves, on autumn days.
  leaves,

  /// Bits of coloured paper, on Eid al-Fitr.
  confetti,

  /// Slow petals, on days of rest.
  petals,
}

/// The time of year outside, by the month.
enum Weather {
  winter,
  spring,
  summer,
  autumn;

  static Weather of(int month) => switch (month) {
        12 || 1 || 2 => winter,
        <= 5 => spring,
        <= 9 => summer,
        _ => autumn,
      };
}

/// What the whole app goes by when it moves and changes: the hour, the season,
/// Friday, and days of rest. Every page asks here, so they all agree.
///
/// A day of rest comes first for how things move and what the coach does; the
/// season's decorations stay. Nothing on the screen ever says why it's calm.
class Ambience {
  final DayLight light;
  final SeasonalEvent season;
  final Weather weather;
  final bool friday, resting;

  /// The coach neither eats nor drinks.
  final bool fasting;

  /// How far along the season is: the sheep, Ramadan's lanterns, the moon.
  final Feast feast;

  /// Whose room it is.
  final RoomLook look;

  /// The room of a heritage atlas it lives in instead of the drawn one; null
  /// for the journal's own room.
  final HeritageRoom? picture;
  const Ambience({
    required this.light,
    this.season = SeasonalEvent.none,
    this.weather = Weather.spring,
    this.friday = false,
    this.resting = false,
    this.fasting = false,
    this.feast = const Feast(),
    this.look = RoomLook.korrasti,
    this.picture,
  });

  /// The same, in another look.
  Ambience of(RoomLook look) => Ambience(light: light, season: season, weather: weather, friday: friday, resting: resting, fasting: fasting, feast: feast, look: look);

  /// As it's printed, on a page that others may see: by day, and with nothing
  /// of the days of rest.
  Ambience onPaper(DayLight noon) => Ambience(light: noon, season: season, weather: weather, feast: feast, look: look, picture: picture);

  bool get eid => season == SeasonalEvent.eidFitr || season == SeasonalEvent.eidAdha;

  bool get ramadan => season == SeasonalEvent.ramadan || season == SeasonalEvent.lastTenNights;

  /// The time to break the fast, for whoever is fasting.
  bool get breaking => ramadan && !resting && light.part == DayPart.maghrib;

  /// The little sheep is about, growing until the feast.
  bool get sheep => feast.sheep != null;

  Drift get drift {
    if (resting) return Drift.petals;
    if (season == SeasonalEvent.eidFitr) return Drift.confetti;
    if (season != SeasonalEvent.none && (season != SeasonalEvent.dhulHijjah || light.isNight)) return Drift.stars;
    if (light.sun == null) return Drift.fireflies;
    return weather == Weather.autumn ? Drift.leaves : Drift.motes;
  }

  /// How many of them there are, of what a page can hold.
  double get plenty => resting ? 0.6 : (eid || friday || season == SeasonalEvent.lastTenNights ? 1 : 0.7);

  /// How fast things move: 1 on an ordinary day.
  double get pace {
    if (resting) return 0.6;
    if (eid) return 1.4;
    return light.isNight ? 0.6 : 1;
  }

  @override
  bool operator ==(Object other) =>
      other is Ambience && other.light == light && other.season == season && other.weather == weather && other.friday == friday && other.resting == resting &&
      other.fasting == fasting && other.feast == feast && other.look == look && other.picture == picture;

  @override
  int get hashCode => Object.hash(light, season, weather, friday, resting, fasting, feast, look, picture);
}

final ambienceProvider = Provider<Ambience>((ref) {
  final light = ref.watch(dayLightProvider), season = ref.watch(seasonalProvider).event, resting = ref.watch(restingProvider);
  final ramadan = season == SeasonalEvent.ramadan || season == SeasonalEvent.lastTenNights;
  return Ambience(
    light: light,
    season: season,
    weather: ref.watch(timeProvider.select((t) => Weather.of(t.month))),
    friday: ref.watch(timeProvider.select((t) => t.weekday == DateTime.friday)),
    resting: resting,
    feast: ref.watch(feastProvider),
    look: ref.watch(roomLookProvider),
    picture: ref.watch(heritageRoomProvider),
    // also when the look of Ramadan was picked by hand
    fasting: ref.watch(fastingProvider) || (ramadan && !resting && (light.part == DayPart.fajr || light.sun != null)),
  );
});
