import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/customs.dart';
import '../logic/feast.dart';
import '../logic/prayer_schedule.dart';
import '../logic/prayer_settings.dart';
import '../logic/seasonal_resolver.dart';
import 'companion_provider.dart' show coachDialectProvider;
import 'preferences_provider.dart';
import 'seasonal_provider.dart';

final customsProvider = Provider<Customs>((ref) => Customs.of(ref.watch(coachDialectProvider)));

/// Where today is in the year's feasts. It knows the days before Dhul-Hijjah
/// too, when no season is on yet; with the seasonal look off there's nothing.
final feastProvider = Provider<Feast>((ref) {
  final mode = ref.watch(seasonalModeProvider), event = ref.watch(seasonalProvider).event, customs = ref.watch(customsProvider);
  if (mode == SeasonalMode.off && event == SeasonalEvent.none) return Feast(customs: customs);
  if (mode == SeasonalMode.pinned) return Feast.sample(event, customs: customs);
  final now = ref.watch(timeProvider);
  final maghrib = PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider)).maghrib;
  final offset = ref.watch(hijriOffsetProvider);
  if (SeasonalResolver.resolve(now: now, maghrib: maghrib, offsetDays: offset).event != event) return Feast.sample(event, customs: customs);
  final h = SeasonalResolver.hijri(now, maghrib: maghrib, offsetDays: offset);
  return Feast.on(month: h.month, day: h.day, monthDays: h.monthDays, event: event, customs: customs);
});
