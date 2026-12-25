import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/prayer_anchors.dart';

const prayerAnchorRoutinesKey = 'prayerAnchorRoutines';

/// One chosen routine id per prayer. The map is deliberately small and local;
/// it contains no prayer-time inference or health data.
final prayerAnchorProvider = StateNotifierProvider<PrayerAnchorNotifier, Map<String, String>>((ref) {
  return PrayerAnchorNotifier();
});

class PrayerAnchorNotifier extends StateNotifier<Map<String, String>> {
  PrayerAnchorNotifier() : super(_read());

  static Map<String, String> _read() {
    final defaults = <String, String>{
      for (final spec in prayerAnchorSpecs) spec.prayerKey: spec.defaultRoutineId,
    };
    try {
      final saved = Hive.box('settings').get(prayerAnchorRoutinesKey);
      if (saved is! Map) return defaults;
      for (final entry in saved.entries) {
        final prayerKey = entry.key;
        final routineId = entry.value;
        if (prayerKey is! String || routineId is! String) continue;
        final spec = prayerAnchorSpec(prayerKey);
        if (spec == null || !spec.routines.any((routine) => routine.id == routineId)) continue;
        defaults[prayerKey] = routineId;
      }
    } catch (_) {
      // A corrupt preference leaves every anchor at its gentle default.
    }
    return defaults;
  }

  void selectRoutine(String prayerKey, String routineId) {
    final spec = prayerAnchorSpec(prayerKey);
    if (spec == null || !spec.routines.any((routine) => routine.id == routineId)) return;
    state = {...state, prayerKey: routineId};
    try {
      Hive.box('settings').put(prayerAnchorRoutinesKey, state);
    } catch (_) {
      // The choice still works for this session if the box is closed.
    }
  }
}
