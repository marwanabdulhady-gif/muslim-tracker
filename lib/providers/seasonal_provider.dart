import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/prayer_schedule.dart';
import '../logic/prayer_settings.dart';
import '../logic/seasonal_resolver.dart';
import '../models/user_role.dart';
import 'app_providers.dart' show userRoleProvider;
import 'preferences_provider.dart';
import 'rukhsah_provider.dart';

/// How the seasonal look is chosen.
/// Off > Pinned > Automatic — same precedence as production Islamic apps.
enum SeasonalMode { automatic, pinned, off }

const _kMode = 'seasonalMode';
const _kPinned = 'seasonalPinned';
const _kOffset = 'hijriOffset';

/// Persisted seasonal theme mode (auto / pinned / off).
final seasonalModeProvider = StateNotifierProvider<SeasonalModeNotifier, SeasonalMode>((ref) {
  return SeasonalModeNotifier();
});

class SeasonalModeNotifier extends StateNotifier<SeasonalMode> {
  SeasonalModeNotifier() : super(SeasonalMode.automatic) {
    final saved = Hive.box('settings').get(_kMode, defaultValue: 'automatic') as String;
    state = SeasonalMode.values.firstWhere((m) => m.name == saved, orElse: () => SeasonalMode.automatic);
  }

  void set(SeasonalMode mode) {
    state = mode;
    Hive.box('settings').put(_kMode, mode.name);
  }
}

/// Persisted pinned season (used when [seasonalModeProvider] is [SeasonalMode.pinned]).
final seasonalPinnedProvider = StateNotifierProvider<SeasonalPinnedNotifier, SeasonalEvent>((ref) {
  return SeasonalPinnedNotifier();
});

class SeasonalPinnedNotifier extends StateNotifier<SeasonalEvent> {
  SeasonalPinnedNotifier() : super(SeasonalEvent.ramadan) {
    final saved = Hive.box('settings').get(_kPinned, defaultValue: SeasonalEvent.ramadan.name) as String;
    state = SeasonalEvent.values.firstWhere(
      (e) => e.name == saved && e != SeasonalEvent.none,
      orElse: () => SeasonalEvent.ramadan,
    );
  }

  void set(SeasonalEvent event) {
    final next = event == SeasonalEvent.none ? SeasonalEvent.ramadan : event;
    state = next;
    Hive.box('settings').put(_kPinned, next.name);
  }
}

/// Persisted moon-sighting offset in days (-2..+2).
final hijriOffsetProvider = StateNotifierProvider<HijriOffsetNotifier, int>((ref) {
  return HijriOffsetNotifier();
});

class HijriOffsetNotifier extends StateNotifier<int> {
  HijriOffsetNotifier() : super(0) {
    final saved = (Hive.box('settings').get(_kOffset, defaultValue: 0) as num).toInt();
    state = saved.clamp(-2, 2);
  }

  void set(int days) {
    final clamped = days.clamp(-2, 2);
    state = clamped;
    Hive.box('settings').put(_kOffset, clamped);
  }
}

/// The active season, resolved from the Hijri calendar using the selected
/// city's real maghrib time so the day rolls over at local sunset.
final seasonalProvider = Provider<SeasonalResolution>((ref) {
  final mode = ref.watch(seasonalModeProvider);
  if (mode == SeasonalMode.off) {
    return const SeasonalResolution(SeasonalEvent.none, SeasonalPhase.none);
  }
  if (mode == SeasonalMode.pinned) {
    final pinned = ref.watch(seasonalPinnedProvider);
    return SeasonalResolution(pinned, SeasonalPhase.none);
  }
  final offset = ref.watch(hijriOffsetProvider);
  final now = ref.watch(nowProvider).value ?? DateTime.now();
  final city = ref.watch(cityProvider);
  final maghrib = PrayerSchedule.of(city, now, rules: ref.watch(prayerRulesProvider)).maghrib;
  return SeasonalResolver.resolve(now: now, maghrib: maghrib, offsetDays: offset);
});

/// Fajr to Maghrib in Ramadan, for an adult who isn't on days of rest: nobody
/// is told to drink. By the calendar, whatever look is chosen.
final fastingProvider = Provider<bool>((ref) {
  if (ref.watch(userRoleProvider) == UserRole.child || ref.watch(restingProvider)) return false;
  final now = ref.watch(timeProvider);
  final s = PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider));
  return SeasonalResolver.isFastingTime(now, fajr: s.fajr, maghrib: s.maghrib, offsetDays: ref.watch(hijriOffsetProvider));
});

/// Text the hero / banner should show, or empty when no season.
String seasonalGreeting(SeasonalResolution r, String lang) =>
    SeasonalResolver.greeting(r, lang);
