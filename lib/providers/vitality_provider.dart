import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../logic/vitality.dart';

/// Aggregate values for today, kept only on this device (no cloud payload).
/// One write path per origin: [VitalityController.saveManual] for typed
/// values, [VitalityController.saveConfirmed] for a proposal (add-health
/// link or native health reading) the person explicitly confirmed.
class VitalityController extends StateNotifier<VitalityDay> {
  VitalityController(this._box)
      : super(_read(_box.get('vitalityDay')) ?? VitalityDay.unavailable);

  final Box<dynamic> _box;
  static const _key = 'vitalityDay';

  static VitalityDay? _read(Object? raw) => VitalityDay.fromMap(raw);

  Future<void> saveManual({
    required int steps,
    required int sleepMinutes,
    required int exerciseMinutes,
    required bool fasting,
  }) async {
    state = VitalityDay(
      steps: steps < 0 ? 0 : steps,
      sleepMinutes: sleepMinutes < 0 ? 0 : sleepMinutes,
      exerciseMinutes: exerciseMinutes < 0 ? 0 : exerciseMinutes,
      fasting: fasting,
    );
    await _box.put(_key, state.toMap());
  }

  /// Saves a confirmed proposal, merging over today's saved values:
  /// a null field means "not proposed", so the current value (and fasting,
  /// which no proposal carries) survives. [source] records provenance —
  /// manual for add-health links, platform for a native health reading.
  Future<void> saveConfirmed({
    int? steps,
    int? sleepMinutes,
    int? exerciseMinutes,
    required VitalityInputSource source,
  }) async {
    assert(source != VitalityInputSource.unavailable);
    int clamp(int? v, int current) => v == null ? current : (v < 0 ? 0 : v);
    state = VitalityDay(
      steps: clamp(steps, state.steps),
      sleepMinutes: clamp(sleepMinutes, state.sleepMinutes),
      exerciseMinutes: clamp(exerciseMinutes, state.exerciseMinutes),
      fasting: state.fasting,
      source: source,
    );
    await _box.put(_key, state.toMap());
  }

  Future<void> clear() async {
    state = VitalityDay.unavailable;
    await _box.delete(_key);
  }

  VitalitySuggestion get suggestion => vitalitySuggestion(state);
}

final vitalityBoxProvider = Provider<Box<dynamic>>((ref) => Hive.box('settings'));

final vitalityProvider = StateNotifierProvider<VitalityController, VitalityDay>((ref) {
  return VitalityController(ref.watch(vitalityBoxProvider));
});
