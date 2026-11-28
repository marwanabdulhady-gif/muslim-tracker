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

  static const all = [prayer, quran, tasks, household, parents, knowledge, fitness, selfCare, water];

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
    if (saved is List) return saved.cast<String>().toSet()..add(Habit.prayer);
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
  const ReminderPrefs({this.prayers = false, this.azkar = false});
  ReminderPrefs copyWith({bool? prayers, bool? azkar}) =>
      ReminderPrefs(prayers: prayers ?? this.prayers, azkar: azkar ?? this.azkar);
}

final remindersProvider = StateNotifierProvider<RemindersNotifier, ReminderPrefs>((ref) => RemindersNotifier());

class RemindersNotifier extends StateNotifier<ReminderPrefs> {
  RemindersNotifier()
      : super(ReminderPrefs(
          prayers: _settings.get('remindPrayers', defaultValue: false) as bool,
          azkar: _settings.get('remindAzkar', defaultValue: false) as bool,
        ));

  void set(ReminderPrefs prefs) {
    state = prefs;
    _settings.put('remindPrayers', prefs.prayers);
    _settings.put('remindAzkar', prefs.azkar);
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
