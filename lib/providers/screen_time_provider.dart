import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/screen_time.dart';
import '../services/usage_stats_service.dart';
import 'preferences_provider.dart';

/// The latest on-device screen-time snapshot, or null before the first read.
final usageStatsProvider =
    StateNotifierProvider<UsageStatsNotifier, ScreenTimeSnapshot?>((ref) => UsageStatsNotifier(ref));

class UsageStatsNotifier extends StateNotifier<ScreenTimeSnapshot?> {
  UsageStatsNotifier(this._ref) : super(null) {
    // A microtask (not the constructor body) so test fakes can finish
    // initializing their fields before this fires.
    Future.microtask(refresh);
  }

  final Ref _ref;
  Future<ScreenTimeSnapshot>? _inFlight;

  Future<ScreenTimeSnapshot> refresh() {
    final running = _inFlight;
    if (running != null) return running;
    final future = _load();
    _inFlight = future;
    return future.whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
  }

  Future<ScreenTimeSnapshot> _load() async {
    final prefs = _ref.read(screenTimePrefsProvider);
    if (!prefs.enabled) {
      final snap = ScreenTimeSnapshot.empty(ScreenTimeStatus.disabled, DateTime.now());
      state = snap;
      return snap;
    }
    final snap = await UsageStats.loadToday();
    state = snap;
    return snap;
  }

  /// Sends the user to Android's usage-access switch, then re-reads when the
  /// platform reports back. The settings card also refreshes on resume,
  /// because some launchers keep this app paused after returning.
  Future<bool> openSettings() async {
    final opened = await UsageStats.openSettings();
    if (opened) await refresh();
    return opened;
  }
}
