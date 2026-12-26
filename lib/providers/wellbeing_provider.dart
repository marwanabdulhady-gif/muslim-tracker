import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/digital_wellbeing.dart';

/// Digital wellbeing state (roadmap 10): opt-in, off by default, local-only.
///
/// The keys below are deliberately **not** in CloudBackup's settings
/// allowlist, so they never leave the phone; a test pins that. Nothing here
/// is scored, shown to the coach, or used to decide suggestions — see
/// `digital_wellbeing.dart` for the full reasoning.
const wellbeingEnabledKey = 'wellbeingEnabled';
const wellbeingLogKey = 'wellbeingLog';
const wellbeingHoursKey = 'wellbeingHours';

class WellbeingState {
  final bool enabled;
  final UsageLog log;
  final List<int> hoursSeen;

  const WellbeingState({required this.enabled, required this.log, required this.hoursSeen});

  WellbeingSummary summary(DateTime today) => summariseUsage(log, today, hoursSeen: hoursSeen);
}

WellbeingState _load() {
  try {
    final box = Hive.box('settings');
    final hours = box.get(wellbeingHoursKey);
    return WellbeingState(
      enabled: box.get(wellbeingEnabledKey, defaultValue: false) == true,
      log: UsageLog.fromList(box.get(wellbeingLogKey)),
      hoursSeen: hours is List ? [for (final h in hours) if (h is int) h] : const [],
    );
  } catch (_) {
    return WellbeingState(enabled: false, log: UsageLog(), hoursSeen: const []);
  }
}

final wellbeingProvider = StateNotifierProvider<WellbeingNotifier, WellbeingState>((ref) => WellbeingNotifier());

class WellbeingNotifier extends StateNotifier<WellbeingState> {
  WellbeingNotifier() : super(_load());

  void setEnabled(bool on) {
    state = WellbeingState(enabled: on, log: state.log, hoursSeen: state.hoursSeen);
    try {
      Hive.box('settings').put(wellbeingEnabledKey, on);
    } catch (_) {}
  }

  /// Fold one finished session in — only if she opted in. A no-op otherwise,
  /// so the lifecycle recorder can call this unconditionally.
  void recordSpan(DateTime from, DateTime to) {
    if (!state.enabled) return;
    final next = state.log.add(UsageSpan(from: from, to: to));
    if (identical(next, state.log)) return; // mis-tap-length session
    final hours = [...state.hoursSeen, from.hour];
    final capped = hours.length > 200 ? hours.sublist(hours.length - 200) : hours;
    state = WellbeingState(enabled: true, log: next, hoursSeen: capped);
    try {
      Hive.box('settings').putAll({wellbeingLogKey: next.toList(), wellbeingHoursKey: capped});
    } catch (_) {}
  }

  /// One tap, everything gone. The opt-in choice itself is kept.
  void clearData() {
    state = WellbeingState(enabled: state.enabled, log: UsageLog(), hoursSeen: const []);
    try {
      Hive.box('settings').deleteAll([wellbeingLogKey, wellbeingHoursKey]);
    } catch (_) {}
  }
}
