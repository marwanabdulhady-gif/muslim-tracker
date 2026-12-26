import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:adhan/adhan.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// How Asr is calculated, and what to do about Fajr and Isha far from the equator.
///
/// **The app had this hard-coded.** `prayer_schedule.dart` said
/// `..madhab = Madhab.shafi` and that was that.
///
/// Asr is the only prayer whose time the four Sunni schools genuinely disagree
/// about. The majority (Shafi'i, Maliki, Hanbali) take Asr when an object's
/// shadow equals its own length; the Hanafi school takes it at twice that, which
/// is **later** — on a summer afternoon in Cairo, roughly 25 to 40 minutes later.
///
/// So every Hanafi user of this app was being told that Asr had begun while, by
/// their own school, it had not. In Cairo, Istanbul, Karachi, Delhi, Dhaka,
/// Kabul, Tashkent — that is a very large number of people being handed a wrong
/// prayer time, in an app whose entire purpose is prayer.
///
/// ## What this file deliberately does not do
///
/// It does **not** guess your school from your city. The brief for this work says
/// plainly that a person's location must never be taken to determine their
/// identity, and it is right: there are Hanafis in Casablanca and Shafi'is in
/// Karachi. A guess would be wrong for somebody and quietly wrong, in the one
/// place this app cannot afford it.
///
/// So the default stays exactly what it was — `shafi`, unchanged, nobody's times
/// move — and the choice is offered in plain words, once, in Settings, next to
/// what it actually changes. A person who never opens Settings keeps the times
/// they already had.
const _kMadhab = 'asrMadhab';
const _kHighLat = 'highLatitudeRule';
const _kCalcMethod = 'calculationMethod';

/// Which school's rule to use for Asr.
enum AsrMadhab {
  /// Shadow equals the object's own length — Shafi'i, Maliki and Hanbali.
  /// This is what the app has always used, so it stays the default.
  shafi,

  /// Shadow equals twice the object's length — Hanafi. Asr begins later.
  hanafi;

  Madhab get adhanValue => this == AsrMadhab.hanafi ? Madhab.hanafi : Madhab.shafi;

  String get l10nKey => this == AsrMadhab.hanafi ? 'madhabHanafi' : 'madhabShafi';
}

/// What to do about Fajr and Isha where the twilight never properly arrives.
///
/// Worth being accurate about: **a rule was already active.** The `adhan`
/// package defaults to `middle_of_the_night` and applies it as a clamp on every
/// calculation, so nobody was getting absurd times. What was missing was the
/// choice — and the package's own authors recommend `seventh_of_the_night`
/// above 48° latitude, which the app never selected and never mentioned.
enum HighLatitudeChoice {
  /// Pick by latitude, the way the library's authors recommend: seventh of the
  /// night above 48°, middle of the night otherwise. **The default**, because
  /// it is the only option that is right everywhere without being asked.
  automatic,

  /// Fajr no earlier than the middle of the night, Isha no later than it.
  middleOfTheNight,

  /// Fajr no earlier than the last seventh of the night, Isha no later than the
  /// first seventh. Recommended above 48°.
  seventhOfTheNight,

  /// A fraction of the night derived from the Fajr and Isha angles.
  twilightAngle;

  String get l10nKey => switch (this) {
        HighLatitudeChoice.automatic => 'highLatAuto',
        HighLatitudeChoice.middleOfTheNight => 'highLatMiddle',
        HighLatitudeChoice.seventhOfTheNight => 'highLatSeventh',
        HighLatitudeChoice.twilightAngle => 'highLatTwilight',
      };
}


/// Which authority's angles to use for Fajr and Isha (roadmap 14).
///
/// Until now the method came only from the chosen city (or, for GPS, from a
/// rough regional box). That is right for most people and stays the default:
/// [automatic] means "the city's method", so nobody's times move. But a person
/// whose mosque follows a different authority — Umm al-Qura in Cairo, MWL in
/// Riyadh, ISNA in North America — had no way to say so. The choice is theirs
/// to make explicitly; like the madhab, it is never inferred for them.
enum CalculationMethodChoice {
  /// The city's own method — exactly the behaviour before this setting.
  automatic,
  ummAlQura,
  muslimWorldLeague,
  egyptian,
  karachi,
  northAmerica,
  dubai,
  kuwait,
  qatar,
  turkey;

  /// The adhan method, or null for [automatic] (use the city's).
  CalculationMethod? get adhanValue => switch (this) {
        CalculationMethodChoice.automatic => null,
        CalculationMethodChoice.ummAlQura => CalculationMethod.umm_al_qura,
        CalculationMethodChoice.muslimWorldLeague => CalculationMethod.muslim_world_league,
        CalculationMethodChoice.egyptian => CalculationMethod.egyptian,
        CalculationMethodChoice.karachi => CalculationMethod.karachi,
        CalculationMethodChoice.northAmerica => CalculationMethod.north_america,
        CalculationMethodChoice.dubai => CalculationMethod.dubai,
        CalculationMethodChoice.kuwait => CalculationMethod.kuwait,
        CalculationMethodChoice.qatar => CalculationMethod.qatar,
        CalculationMethodChoice.turkey => CalculationMethod.turkey,
      };

  String get l10nKey => switch (this) {
        CalculationMethodChoice.automatic => 'calcMethodAuto',
        CalculationMethodChoice.ummAlQura => 'calcMethodUmmAlQura',
        CalculationMethodChoice.muslimWorldLeague => 'calcMethodMwl',
        CalculationMethodChoice.egyptian => 'calcMethodEgyptian',
        CalculationMethodChoice.karachi => 'calcMethodKarachi',
        CalculationMethodChoice.northAmerica => 'calcMethodIsna',
        CalculationMethodChoice.dubai => 'calcMethodDubai',
        CalculationMethodChoice.kuwait => 'calcMethodKuwait',
        CalculationMethodChoice.qatar => 'calcMethodQatar',
        CalculationMethodChoice.turkey => 'calcMethodTurkey',
      };
}

/// The rule the adhan authors recommend for a latitude: above 48°, a seventh of
/// the night; otherwise the middle of it. Same threshold as
/// `HighLatitudeRule.recommended` in the Swift and Kotlin ports.
HighLatitudeRule highLatitudeRuleFor(HighLatitudeChoice choice, double latitude) => switch (choice) {
      HighLatitudeChoice.middleOfTheNight => HighLatitudeRule.middle_of_the_night,
      HighLatitudeChoice.seventhOfTheNight => HighLatitudeRule.seventh_of_the_night,
      HighLatitudeChoice.twilightAngle => HighLatitudeRule.twilight_angle,
      HighLatitudeChoice.automatic =>
        latitude.abs() > 48 ? HighLatitudeRule.seventh_of_the_night : HighLatitudeRule.middle_of_the_night,
    };

/// Whether a latitude is far enough north or south that this setting matters.
/// Used to decide whether to show it at all — a woman in Jeddah should never be
/// asked about high latitudes, because for her it changes nothing.
bool highLatitudeMatters(double latitude) => latitude.abs() >= 48;

AsrMadhab readMadhab() {
  try {
    final saved = Hive.box('settings').get(_kMadhab, defaultValue: AsrMadhab.shafi.name) as String;
    return AsrMadhab.values.firstWhere((m) => m.name == saved, orElse: () => AsrMadhab.shafi);
  } catch (_) {
    return AsrMadhab.shafi;
  }
}

void writeMadhab(AsrMadhab m) {
  try {
    Hive.box('settings').put(_kMadhab, m.name);
  } catch (_) {}
}

HighLatitudeChoice readHighLatitude() {
  try {
    final saved = Hive.box('settings').get(_kHighLat, defaultValue: HighLatitudeChoice.automatic.name) as String;
    return HighLatitudeChoice.values.firstWhere((h) => h.name == saved, orElse: () => HighLatitudeChoice.automatic);
  } catch (_) {
    return HighLatitudeChoice.automatic;
  }
}

void writeHighLatitude(HighLatitudeChoice h) {
  try {
    Hive.box('settings').put(_kHighLat, h.name);
  } catch (_) {}
}


/// The chosen school for Asr. Changing it re-reads every prayer time at once.
final madhabProvider = StateNotifierProvider<MadhabNotifier, AsrMadhab>((ref) => MadhabNotifier());

class MadhabNotifier extends StateNotifier<AsrMadhab> {
  MadhabNotifier() : super(readMadhab());

  void set(AsrMadhab m) {
    state = m;
    writeMadhab(m);
  }
}

/// The chosen high-latitude rule. Only shown to people it can affect.
final highLatitudeProvider = StateNotifierProvider<HighLatitudeNotifier, HighLatitudeChoice>((ref) => HighLatitudeNotifier());

class HighLatitudeNotifier extends StateNotifier<HighLatitudeChoice> {
  HighLatitudeNotifier() : super(readHighLatitude());

  void set(HighLatitudeChoice h) {
    state = h;
    writeHighLatitude(h);
  }
}

CalculationMethodChoice readCalculationMethod() {
  try {
    final saved = Hive.box('settings').get(_kCalcMethod, defaultValue: CalculationMethodChoice.automatic.name) as String;
    return CalculationMethodChoice.values.firstWhere((c) => c.name == saved, orElse: () => CalculationMethodChoice.automatic);
  } catch (_) {
    return CalculationMethodChoice.automatic;
  }
}

void writeCalculationMethod(CalculationMethodChoice c) {
  try {
    Hive.box('settings').put(_kCalcMethod, c.name);
  } catch (_) {}
}

/// The chosen calculation method. Changing it re-reads every prayer time.
final calculationMethodProvider =
    StateNotifierProvider<CalculationMethodNotifier, CalculationMethodChoice>((ref) => CalculationMethodNotifier());

class CalculationMethodNotifier extends StateNotifier<CalculationMethodChoice> {
  CalculationMethodNotifier() : super(readCalculationMethod());

  void set(CalculationMethodChoice c) {
    state = c;
    writeCalculationMethod(c);
  }
}
