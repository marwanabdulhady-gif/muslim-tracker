import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../models/user_role.dart';
import '../logic/prayer_schedule.dart' show timeProvider;
import 'app_providers.dart' show userRoleProvider;
import 'companion_provider.dart' show prayerRestProvider;

/// Rukhsah (legal excuse) — menstruation / postpartum / illness rest days.
///
/// Design rules from the women's tone guide + the purification doc:
/// - **Never** a red "streak broken" screen; prayer tracking pauses and
///   worship reframes to azkar / dua / listening / sadaqa.
/// - Fully **local & private**: Hive key only, no cloud sync of this flag
///   unless the user opts in later. One-tap elegant toggle.
/// - Gamification streak keeps the Never-Miss-Twice grace (a rukhsah day
///   is not a miss).
const _kRukhsah = 'rukhsahActive';

final rukhsahProvider = StateNotifierProvider<RukhsahNotifier, bool>((ref) {
  return RukhsahNotifier();
});

class RukhsahNotifier extends StateNotifier<bool> {
  RukhsahNotifier() : super(false) {
    // Hive box 'settings' is opened in main before providers are read.
    try {
      state = Hive.box('settings').get(_kRukhsah, defaultValue: false) as bool;
    } catch (_) {
      state = false;
    }
  }

  void set(bool active) {
    state = active;
    try {
      Hive.box('settings').put(_kRukhsah, active);
    } catch (_) {
      // Settings box not open yet — state still correct for this session.
    }
  }

  void toggle() => set(!state);
}

/// Only women have the switch, so one left on under another role does nothing.
final openRestProvider = Provider<bool>((ref) => ref.watch(rukhsahProvider) && ref.watch(userRoleProvider) == UserRole.adultFemale);

/// Whether the coach leaves prayer and Quran alone for now: with the switch, or
/// for the days she told the coach over other apps.
final restingProvider = Provider<bool>(
    (ref) => ref.watch(openRestProvider) || (ref.watch(prayerRestProvider)?.covers(ref.watch(timeProvider)) ?? false));

/// Whether the day should count as "excused" for streak / prayer UI.
/// True when rukhsah is on for the current user session.
bool isRukhsahDay(bool rukhsahActive) => rukhsahActive;
