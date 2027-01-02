import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/prayer_schedule.dart';
import '../logic/rest_days.dart';
import '../models/user_role.dart';
import 'app_providers.dart' show userRoleProvider;
import 'companion_provider.dart' show prayerRestProvider;
import 'preferences_provider.dart' show cityProvider;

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
  return RukhsahNotifier(ref);
});

class RukhsahNotifier extends StateNotifier<bool> {
  final Ref ref;
  RukhsahNotifier(this.ref) : super(false) {
    // Hive box 'settings' is opened in main before providers are read.
    try {
      state = Hive.box('settings').get(_kRukhsah, defaultValue: false) as bool;
    } catch (_) {
      state = false;
    }
  }

  /// Turns it on or off from [now] on, and remembers the days.
  void set(bool active) {
    ref.read(restDaysProvider.notifier).mark(active, ref.read(timeProvider));
    state = active;
    try {
      Hive.box('settings').put(_kRukhsah, active);
    } catch (_) {
      // Settings box not open yet — state still correct for this session.
    }
  }

  void toggle() => set(!state);

  /// Back to how things were, days and all.
  void restore(bool active, RestDays days) {
    set(active);
    ref.read(restDaysProvider.notifier).put(days);
  }
}

/// The days themselves. Kept on this phone only.
final restDaysProvider = StateNotifierProvider<RestDaysNotifier, RestDays>((ref) => RestDaysNotifier(ref));

class RestDaysNotifier extends StateNotifier<RestDays> {
  final Ref ref;
  RestDaysNotifier(this.ref) : super(RestDays.saved()) {
    // the switch was on before the days were kept
    if (Hive.isBoxOpen('settings') && Hive.box('settings').get(_kRukhsah) == true && state.open == null) put(state.begin(DateTime.now()));
  }

  void put(RestDays days) {
    state = days;
    if (Hive.isBoxOpen('settings')) Hive.box('settings').put(RestDays.key, days.encode());
  }

  void mark(bool resting, DateTime now) {
    final s = PrayerSchedule.of(ref.read(cityProvider), now);
    put(resting ? state.begin(now, fastStood: !now.isBefore(s.maghrib)) : state.end(now, lastLost: !now.isBefore(s.fajr)));
  }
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
