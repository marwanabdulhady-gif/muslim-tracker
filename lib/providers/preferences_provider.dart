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
  CityNotifier() : super(cityById(_settings.get('cityId') as String?));

  void set(City city) {
    state = city;
    _settings.put('cityId', city.id);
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
