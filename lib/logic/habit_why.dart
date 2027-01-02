import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Why the user wants each small habit, in their own line. The coach says it
/// back when the habit's time has come and it isn't done yet.
class HabitWhyNotifier extends StateNotifier<Map<String, String>> {
  HabitWhyNotifier() : super(_load());

  static Map<String, String> _load() {
    final raw = Hive.box('settings').get('habitWhy');
    return raw is Map ? {for (final e in raw.entries) '${e.key}': '${e.value}'} : const {};
  }

  void set(String habit, String why) {
    final w = why.trim();
    state = {...state}..removeWhere((k, _) => k == habit);
    if (w.isNotEmpty) state = {...state, habit: w};
    Hive.box('settings').put('habitWhy', state);
  }
}

final habitWhyProvider = StateNotifierProvider<HabitWhyNotifier, Map<String, String>>((ref) => HabitWhyNotifier());
