import '../data/season_lines.dart';
import '../widgets/illustrations/figures.dart' show CoachMood;
import 'ambience.dart';
import 'companion.dart' show Say;
import 'day_light.dart';
import 'seasonal_resolver.dart';

/// What the coach is busy with because of the season, at this hour; null when
/// it's an ordinary hour. On days of rest it only shares the feast.
CoachMood? seasonMood(Ambience a) {
  final light = a.light, day = light.sun, night = light.moon ?? 0;
  if (a.season == SeasonalEvent.eidFitr) {
    if (day != null) return day < 0.5 || a.resting ? CoachMood.eidi : CoachMood.balloons;
    return light.part == DayPart.fajr ? null : CoachMood.kahk;
  }
  if (a.season == SeasonalEvent.eidAdha && day != null) return day < 0.5 ? CoachMood.eidi : CoachMood.gift;
  if (a.resting) return null;
  return switch (a.season) {
    SeasonalEvent.ramadan || SeasonalEvent.lastTenNights => switch (light.part) {
        DayPart.night when night > 0.7 => CoachMood.drum, // wakes the street to eat before Fajr
        DayPart.maghrib => CoachMood.iftar,
        DayPart.isha when night < 0.4 => a.season == SeasonalEvent.lastTenNights ? CoachMood.dua : CoachMood.lantern,
        _ => null,
      },
    _ when a.sheep && (light.part == DayPart.duha || light.part == DayPart.asr) => CoachMood.clover,
    _ => null,
  };
}

/// The same on a section's page, where it fits what the page is about.
CoachMood? seasonMoodOn(String page, Ambience a) {
  final ramadan = a.ramadan, fitr = a.season == SeasonalEvent.eidFitr;
  // before Fajr its drum is heard on every page, but for worship
  if (!const ['prayer', 'quran', 'niyyah', 'water'].contains(page) && seasonMood(a) == CoachMood.drum) return CoachMood.drum;
  return switch (page) {
    'water' when a.breaking => CoachMood.iftar,
    'household' when fitr || (ramadan && !a.fasting) => CoachMood.kahk,
    'us' || 'bayti' || 'family' || 'parents' || 'treasure' || 'care' when a.eid => CoachMood.eidi,
    'habits' || 'learnPlay' || 'moments' when fitr => CoachMood.balloons,
    'habits' || 'selfCare' || 'moments' when a.sheep && !a.resting => CoachMood.clover,
    'mood' || 'voice' || 'moments' when ramadan && a.light.isNight && !a.resting => CoachMood.lantern,
    _ => null,
  };
}

/// Moves for any small success, in this season.
List<CoachMood> gladMoods(Ambience a) => [
      if (a.season == SeasonalEvent.eidFitr) ...[CoachMood.balloons, CoachMood.eidi],
      if (a.season == SeasonalEvent.eidAdha) CoachMood.eidi,
      if (a.sheep) CoachMood.clover,
      if (a.ramadan && a.light.isNight) CoachMood.lantern,
      CoachMood.clap, CoachMood.highFive, CoachMood.thumb, CoachMood.jump, CoachMood.proud, //
    ];

/// What the coach may say because of the season; empty on ordinary days.
List<Say> seasonSays(Ambience a) {
  if (a.season == SeasonalEvent.eidFitr) return eidFitrLines;
  if (a.season == SeasonalEvent.eidAdha) return eidAdhaLines;
  if (a.resting) return const [];
  if (a.ramadan) {
    if (a.light.part == DayPart.maghrib) return iftarLines;
    if (a.light.part == DayPart.night && (a.light.moon ?? 0) > 0.7) return suhoorLines;
    return a.season == SeasonalEvent.lastTenNights ? lastTenLines : (a.fasting ? fastingLines : ramadanNightLines);
  }
  return a.sheep ? sheepLines : const [];
}
