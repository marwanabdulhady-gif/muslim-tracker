import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Hide-the-numbers mode (roadmap 26): some days the score, streak, level
/// and XP-remaining numbers feel like pressure instead of encouragement.
/// Off by default — nothing is hidden unless she asks — and it only ever
/// hides the digits: progress ring/bar, encouragement and growth caption
/// stay, and tracking/scoring underneath is untouched.
const hideNumbersKey = 'hideNumbers';

bool readHideNumbers() {
  try {
    return Hive.box('settings').get(hideNumbersKey, defaultValue: false) == true;
  } catch (_) {
    return false;
  }
}

final hideNumbersProvider =
    StateNotifierProvider<HideNumbersNotifier, bool>((ref) => HideNumbersNotifier());

class HideNumbersNotifier extends StateNotifier<bool> {
  HideNumbersNotifier() : super(readHideNumbers());

  void set(bool on) {
    state = on;
    try {
      Hive.box('settings').put(hideNumbersKey, on);
    } catch (_) {}
  }
}
