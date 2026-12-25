import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/fatigue_mode.dart';

/// «اليوم صعب؟» — whether she asked for a lighter day, and until when.
///
/// Its own Hive key, deliberately **not** shared with rukhsah. Rukhsah is the
/// legal excuse in which prayer itself is lifted; this is the case where she is
/// tired and prayer is exactly what stays. Merging the two would be a religious
/// error wearing the costume of a tidy refactor, so a test asserts they stay
/// apart.
const _kFatigue = 'fatigueMode';

final fatigueProvider = StateNotifierProvider<FatigueNotifier, FatigueMode>((ref) {
  return FatigueNotifier();
});

class FatigueNotifier extends StateNotifier<FatigueMode> {
  FatigueNotifier() : super(FatigueMode.off) {
    // The 'settings' box is opened in main before any provider is read.
    try {
      state = FatigueMode.fromMap(Hive.box('settings').get(_kFatigue));
    } catch (_) {
      state = FatigueMode.off;
    }
  }

  /// She pressed the button.
  void start({int days = kFatigueDefaultDays, FatigueReason reason = FatigueReason.unsaid}) {
    state = state.start(DateTime.now(), days: days, reason: reason);
    _save();
  }

  /// She changed her mind, or the days ran out and she moved on.
  void stop() {
    state = FatigueMode.off.stop();
    _save();
  }

  /// Called on launch: an excuse whose days have passed is cleared, so the
  /// stored value cannot drift away from the truth.
  ///
  /// Note that this is tidiness, not behaviour — `isActiveOn` already answers
  /// false for an expired excuse whether or not this ever runs.
  void clearIfExpired() {
    if (state.active && !state.isActiveOn(DateTime.now())) {
      state = FatigueMode.off.stop();
      _save();
    }
  }

  void _save() {
    try {
      Hive.box('settings').put(_kFatigue, state.toMap());
    } catch (_) {
      // Box not open yet. The state is still right for this session.
    }
  }
}

/// What the home screen should actually show right now.
///
/// Watches the stored mode and the clock, and nothing else — no network, no
/// profile, no inference. Whether somebody is having a hard day is not
/// something this app is willing to work out on its own.
final fatiguePlanProvider = Provider<FatiguePlan>((ref) {
  final mode = ref.watch(fatigueProvider);
  return planFatigue(mode, DateTime.now());
});
