import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/cities.dart';

/// Every habit area the Today page can show for adults.
class Habit {
  static const prayer = 'prayer';
  static const quran = 'quran';
  static const tasks = 'tasks';
  static const household = 'household'; // women only
  static const parents = 'parents';
  static const knowledge = 'knowledge';
  static const fitness = 'fitness';
  static const selfCare = 'selfCare';
  static const water = 'water';
  static const money = 'money'; // adults: expense tracker

  static const all = [prayer, quran, tasks, household, parents, knowledge, fitness, selfCare, water, money];

  /// Suggested light start for new users ("start small").
  static const starter = {prayer, quran, parents, water};
}

Box get _settings => Hive.box('settings');

/// Which habit areas the user chose to track (saved in settings).
/// Users who never chose keep everything, so nothing disappears for them.
final habitsProvider = StateNotifierProvider<HabitsNotifier, Set<String>>((ref) => HabitsNotifier());

class HabitsNotifier extends StateNotifier<Set<String>> {
  HabitsNotifier() : super(_load());

  static Set<String> _load() {
    final saved = _settings.get('habits');
    if (saved is List) {
      final set = saved.cast<String>().toSet()..add(Habit.prayer);
      // New area added after the user chose: show it once, they can hide it.
      if (_settings.get('habitsSeenMoney') != true) {
        set.add(Habit.money);
        _settings.put('habitsSeenMoney', true);
        _settings.put('habits', set.toList());
      }
      return set;
    }
    return Habit.all.toSet();
  }

  void toggle(String id) {
    if (id == Habit.prayer) return; // prayer always stays
    final next = {...state};
    next.contains(id) ? next.remove(id) : next.add(id);
    set(next);
  }

  void set(Set<String> habits) {
    state = {...habits, Habit.prayer};
    _settings.put('habits', state.toList());
    _settings.put('habitsSeenMoney', true);
  }
}

/// City used for prayer times.
final cityProvider = StateNotifierProvider<CityNotifier, City>((ref) => CityNotifier());

class CityNotifier extends StateNotifier<City> {
  CityNotifier() : super(_load());

  static City _load() {
    final id = _settings.get('cityId') as String?;
    if (id == customCityId) {
      final lat = _settings.get('customLat') as double?;
      final lng = _settings.get('customLng') as double?;
      if (lat != null && lng != null) return City.custom(lat, lng);
    }
    return cityById(id);
  }

  void set(City city) {
    state = city;
    _settings.put('cityId', city.id);
    if (city.isCustom) {
      _settings.put('customLat', city.lat);
      _settings.put('customLng', city.lng);
    }
  }
}

/// Reminder preferences (both off until the user opts in).
class ReminderPrefs {
  final bool prayers;
  final bool azkar;
  // light habit nudges
  final bool water;
  final int waterEvery; // hours between nudges
  final int waterFrom, waterTo; // hours of the day (24h)
  final bool exercise;
  final int exerciseAt; // minutes after midnight
  final bool silat;
  final int silatDay; // DateTime.monday … DateTime.sunday
  final int silatAt; // minutes after midnight

  const ReminderPrefs({
    this.prayers = false,
    this.azkar = false,
    this.water = false,
    this.waterEvery = 2,
    this.waterFrom = 9,
    this.waterTo = 22,
    this.exercise = false,
    this.exerciseAt = 18 * 60,
    this.silat = false,
    this.silatDay = DateTime.friday,
    this.silatAt = 19 * 60,
  });

  bool get any => prayers || azkar || water || exercise || silat;

  ReminderPrefs copyWith({
    bool? prayers,
    bool? azkar,
    bool? water,
    int? waterEvery,
    int? waterFrom,
    int? waterTo,
    bool? exercise,
    int? exerciseAt,
    bool? silat,
    int? silatDay,
    int? silatAt,
  }) =>
      ReminderPrefs(
        prayers: prayers ?? this.prayers,
        azkar: azkar ?? this.azkar,
        water: water ?? this.water,
        waterEvery: waterEvery ?? this.waterEvery,
        waterFrom: waterFrom ?? this.waterFrom,
        waterTo: waterTo ?? this.waterTo,
        exercise: exercise ?? this.exercise,
        exerciseAt: exerciseAt ?? this.exerciseAt,
        silat: silat ?? this.silat,
        silatDay: silatDay ?? this.silatDay,
        silatAt: silatAt ?? this.silatAt,
      );
}

final remindersProvider = StateNotifierProvider<RemindersNotifier, ReminderPrefs>((ref) => RemindersNotifier());

class RemindersNotifier extends StateNotifier<ReminderPrefs> {
  RemindersNotifier()
      : super(ReminderPrefs(
          prayers: _settings.get('remindPrayers', defaultValue: false) as bool,
          azkar: _settings.get('remindAzkar', defaultValue: false) as bool,
          water: _settings.get('remindWater', defaultValue: false) as bool,
          waterEvery: _settings.get('remindWaterEvery', defaultValue: 2) as int,
          waterFrom: _settings.get('remindWaterFrom', defaultValue: 9) as int,
          waterTo: _settings.get('remindWaterTo', defaultValue: 22) as int,
          exercise: _settings.get('remindExercise', defaultValue: false) as bool,
          exerciseAt: _settings.get('remindExerciseAt', defaultValue: 18 * 60) as int,
          silat: _settings.get('remindSilat', defaultValue: false) as bool,
          silatDay: _settings.get('remindSilatDay', defaultValue: DateTime.friday) as int,
          silatAt: _settings.get('remindSilatAt', defaultValue: 19 * 60) as int,
        ));

  void set(ReminderPrefs prefs) {
    state = prefs;
    _settings.putAll({
      'remindPrayers': prefs.prayers,
      'remindAzkar': prefs.azkar,
      'remindWater': prefs.water,
      'remindWaterEvery': prefs.waterEvery,
      'remindWaterFrom': prefs.waterFrom,
      'remindWaterTo': prefs.waterTo,
      'remindExercise': prefs.exercise,
      'remindExerciseAt': prefs.exerciseAt,
      'remindSilat': prefs.silat,
      'remindSilatDay': prefs.silatDay,
      'remindSilatAt': prefs.silatAt,
    });
  }
}

/// Digital-wellbeing preferences. Reading stays on the phone; Android still
/// needs its own usage-access switch before any numbers exist.
class ScreenTimePrefs {
  final bool enabled;
  final int limitMinutes;

  const ScreenTimePrefs({this.enabled = true, this.limitMinutes = 240});

  ScreenTimePrefs copyWith({bool? enabled, int? limitMinutes}) => ScreenTimePrefs(
        enabled: enabled ?? this.enabled,
        limitMinutes: limitMinutes ?? this.limitMinutes,
      );
}

final screenTimePrefsProvider =
    StateNotifierProvider<ScreenTimePrefsNotifier, ScreenTimePrefs>((ref) => ScreenTimePrefsNotifier());

class ScreenTimePrefsNotifier extends StateNotifier<ScreenTimePrefs> {
  ScreenTimePrefsNotifier()
      : super(ScreenTimePrefs(
          enabled: _settings.get('screenTimeEnabled', defaultValue: true) as bool,
          limitMinutes: _settings.get('screenTimeLimitMinutes', defaultValue: 240) as int,
        ));

  void set(ScreenTimePrefs prefs) {
    state = prefs;
    _settings.putAll({
      'screenTimeEnabled': prefs.enabled,
      'screenTimeLimitMinutes': prefs.limitMinutes,
    });
  }
}

/// Whether the first-run setup has been completed.
final onboardedProvider = StateNotifierProvider<OnboardedNotifier, bool>((ref) => OnboardedNotifier());

class OnboardedNotifier extends StateNotifier<bool> {
  OnboardedNotifier() : super(_settings.get('onboarded', defaultValue: false) as bool);

  void complete() {
    state = true;
    _settings.put('onboarded', true);
  }
}
