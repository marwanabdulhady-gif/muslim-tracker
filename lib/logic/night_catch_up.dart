import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider, dayKey;
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart';
import '../providers/rukhsah_provider.dart';
import 'day_score.dart' show HistoryRepo;
import 'prayer_schedule.dart';
import 'prayer_settings.dart';

/// What can still be made up in the morning, for someone who usually has it at
/// night. Voluntary deeds only: the obligatory ones have their own log.
enum NightThing { quran, prayer }

/// What last night's page leaves open, for whoever usually does it: at least
/// twice in the week before. The journal can't tell what was done and not
/// written, so this is an offer and never a count.
List<NightThing> leftLastNight(DateTime now, DailyEntry? Function(DateTime day) pageOf, {bool quran = true}) {
  DailyEntry? back(int days) => pageOf(DateTime(now.year, now.month, now.day - days));
  bool did(NightThing x, DailyEntry? d) => d != null && (x == NightThing.quran ? d.quranRead : d.prayerStatus['witr']?.fard == true);
  return [
    for (final x in NightThing.values)
      if (x != NightThing.quran || quran)
        // after midnight, last night is written on today's page
        if (!did(x, back(1)) && !did(x, back(0)) && [for (var i = 2; i <= 8; i++) back(i)].where((d) => did(x, d)).length >= 2) x,
  ];
}

/// From when, and until when. The Quran: between Fajr and Dhuhr. Prayer: once
/// the sun is up, and not right before Dhuhr.
(DateTime, DateTime) catchUpTime(NightThing x, PrayerSchedule s) => x == NightThing.quran ? (s.fajr, s.dhuhr) : s.windowOf('duha')!;

bool isOpenNow(NightThing x, PrayerSchedule s, DateTime now) {
  final (from, to) = catchUpTime(x, s);
  return !now.isBefore(from) && now.isBefore(to);
}

/// What was made up this morning. On this phone only, and never scored.
final nightDoneProvider = StateNotifierProvider<NightDoneNotifier, Set<NightThing>>((ref) {
  ref.watch(authUserIdProvider);
  return NightDoneNotifier(ref.read(currentUserIdProvider), dayKey(ref.watch(timeProvider)));
});

class NightDoneNotifier extends StateNotifier<Set<NightThing>> {
  final String _key, _day;
  NightDoneNotifier(String user, this._day)
      : _key = keyFor(user),
        super(_load(keyFor(user), _day));

  static String keyFor(String user) => 'nightDone_$user';

  static Set<NightThing> _load(String key, String day) {
    final saved = Hive.box('settings').get(key);
    if (saved is! Map || saved['day'] != day) return const {};
    return {for (final x in NightThing.values) if ((saved['done'] as List?)?.contains(x.name) ?? false) x};
  }

  void set(NightThing x, bool done) {
    state = {for (final y in NightThing.values) if (y == x ? done : state.contains(y)) y};
    Hive.box('settings').put(_key, {'day': _day, 'done': [for (final y in state) y.name]});
  }
}

/// Last night's, for today: empty for children, on rest days, and outside the
/// morning.
final nightLeftProvider = Provider<List<NightThing>>((ref) {
  final role = ref.watch(userRoleProvider), now = ref.watch(timeProvider);
  if (role == UserRole.child || ref.watch(restingProvider)) return const [];
  if (role == UserRole.adultFemale && ref.watch(restDaysProvider).touches(DateTime(now.year, now.month, now.day - 1))) return const [];
  final s = PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider));
  if (now.isBefore(s.fajr) || !now.isBefore(s.dhuhr)) return const [];
  final open = ref.watch(currentDateProvider), page = ref.watch(dailyEntryProvider), history = HistoryRepo.forRole(role);
  return leftLastNight(now, (d) => isSameDay(d, open) ? page : HistoryRepo.onDay(history, d), quran: ref.watch(habitsProvider).contains('quran'));
});

/// Whether the coach has something to offer from it right now.
final nightOfferProvider = Provider<bool>((ref) {
  final now = ref.watch(timeProvider), done = ref.watch(nightDoneProvider);
  final s = PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider));
  return ref.watch(nightLeftProvider).any((x) => !done.contains(x) && isOpenNow(x, s, now));
});
