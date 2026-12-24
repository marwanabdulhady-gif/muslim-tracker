import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/seasonal_resolver.dart';

/// How the seasonal look is chosen.
/// Off > Pinned > Automatic — same precedence as production Islamic apps.
enum SeasonalMode { automatic, pinned, off }

/// The active season, resolved from the Hijri calendar (day turns at
/// maghrib). Refreshed when the app resumes and at the next day rollover.
final seasonalProvider = StateNotifierProvider<SeasonalNotifier, SeasonalResolution>((ref) {
  return SeasonalNotifier();
});

final seasonalModeProvider = StateNotifierProvider<SeasonalModeNotifier, SeasonalMode>((ref) {
  return SeasonalModeNotifier();
});

class SeasonalModeNotifier extends StateNotifier<SeasonalMode> {
  SeasonalModeNotifier() : super(SeasonalMode.automatic) {
    final saved = Hive.box('settings').get('seasonalMode', defaultValue: 'automatic') as String;
    state = SeasonalMode.values.firstWhere((m) => m.name == saved, orElse: () => SeasonalMode.automatic);
  }

  void set(SeasonalMode mode) {
    state = mode;
    Hive.box('settings').put('seasonalMode', mode.name);
  }
}

class SeasonalNotifier extends StateNotifier<SeasonalResolution> {
  SeasonalNotifier() : super(const SeasonalResolution(SeasonalEvent.none, SeasonalPhase.none)) {
    _refresh();
  }

  /// Pinned event for previewing a season out of calendar (settings / debug).
  SeasonalEvent? pinnedEvent;

  void _refresh() {
    final mode = Hive.box('settings').get('seasonalMode', defaultValue: 'automatic') as String;
    if (mode == SeasonalMode.off.name) {
      state = const SeasonalResolution(SeasonalEvent.none, SeasonalPhase.none);
      return;
    }
    if (mode == SeasonalMode.pinned.name && pinnedEvent != null) {
      // Pinned: wear the season without day counters.
      state = SeasonalResolution(pinnedEvent!, SeasonalPhase.none);
      return;
    }
    final offset = (Hive.box('settings').get('hijriOffset', defaultValue: 0) as num).toInt();
    state = SeasonalResolver.resolve(now: DateTime.now(), offsetDays: offset);
  }

  /// Call on app resume and when the local day may have rolled over.
  void refresh() => _refresh();

  void pin(SeasonalEvent? event) {
    pinnedEvent = event;
    _refresh();
  }
}

/// Text the hero / banner should show, or empty when no season.
String seasonalGreeting(SeasonalResolution r, String lang) =>
    SeasonalResolver.greeting(r, lang);
