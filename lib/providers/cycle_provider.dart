import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/cycle_care.dart';

/// Private, local cycle log. Lives in the `settings` box under its own key and
/// is deliberately **not** in [CloudBackup]'s allow-list of backed-up keys —
/// a woman's period is hers. A test in `cycle_care_test.dart` asserts that.
const _kCycleLog = 'cycleLog';

CycleLog loadCycleLog() {
  try {
    final raw = Hive.box('settings').get(_kCycleLog);
    if (raw is Map) return CycleLog.fromJson(Map<String, dynamic>.from(raw));
  } catch (_) {
    // Settings box not open yet, or an old shape — start empty, never crash.
  }
  return CycleLog.empty;
}

final cycleProvider = StateNotifierProvider<CycleNotifier, CycleLog>((ref) => CycleNotifier());

class CycleNotifier extends StateNotifier<CycleLog> {
  CycleNotifier() : super(loadCycleLog());

  Future<void> _save(CycleLog next) async {
    state = next;
    try {
      await Hive.box('settings').put(_kCycleLog, next.toJson());
    } catch (_) {
      // Box not open — state is still right for this session.
    }
  }

  Future<void> toggleDay(DateTime day) => _save(state.toggle(day));

  Future<void> setDay(DateTime day, bool on) => _save(state.setDay(day, on));

  Future<void> setGentleHeadsUp(bool on) => _save(state.copyWith(gentleHeadsUp: on));

  /// Undo is always offered (grandmother test: nothing looks irreversible).
  Future<void> clearDay(DateTime day) => _save(state.setDay(day, false));
}
