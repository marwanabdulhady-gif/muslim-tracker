import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';

import '../logic/vitality.dart';

/// Aggregate values entered by the user on this device. There is deliberately
/// no OS health integration and no cloud payload in this provider.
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
