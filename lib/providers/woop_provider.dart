import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/woop_plan.dart';

/// Current WOOP / if-then plan (local Hive only).
final woopProvider = StateNotifierProvider<WoopNotifier, WoopPlan>((ref) {
  return WoopNotifier();
});

class WoopNotifier extends StateNotifier<WoopPlan> {
  WoopNotifier() : super(loadWoopPlan());

  Future<void> save(WoopPlan plan) async {
    final next = plan.copyWith(updatedAt: DateTime.now());
    state = next;
    await saveWoopPlan(next);
  }

  Future<void> clear() async {
    state = const WoopPlan();
    await saveWoopPlan(state);
  }
}
