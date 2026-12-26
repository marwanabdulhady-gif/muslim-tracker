import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show dayKey;
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart' show userRoleProvider;
import 'prayer_schedule.dart';

/// The two small things a light day keeps beside the five prayers.
enum LightThing { azkar, water, sleepAzkar }

/// A light day: tired, ill or busy, the user asks for less. The five prayers
/// stay, with two small things, and the rest waits as it is.
///
/// It ends by itself, so nobody is left on less for having forgotten it. The
/// app never turns it on, never asks why, and keeps it on this phone.
class LightDays {
  static const key = 'lightDays', most = 3;

  /// The days asked for, as `yyyy-MM-dd`.
  static Set<String> saved() => Hive.isBoxOpen('settings') ? ((Hive.box('settings').get(key) as List?) ?? const []).cast<String>().toSet() : const {};

  /// Whether [entry]'s day was a light one, so its score asks for less too.
  static bool covers(DailyEntry entry) => saved().contains(entry.id.split('_').first);

  /// How many days are left from [now] on, today included.
  static int left(Set<String> days, DateTime now) {
    var n = 0;
    while (n < most && days.contains(dayKey(DateTime(now.year, now.month, now.day + n)))) {
      n++;
    }
    return n;
  }

  /// What today's two small things are: nobody fasting is told to drink.
  static List<LightThing> things({required bool fasting}) => [LightThing.azkar, fasting ? LightThing.sleepAzkar : LightThing.water];

  /// Which adhkar the hour is for.
  static String azkarAt(DateTime now, PrayerSchedule s) => now.isBefore(s.asr) ? 'morning' : 'evening';

  static bool azkarDone(DailyEntry d) => d.azkar['morning'] == true || d.azkar['evening'] == true;

  /// Either second thing counts: the day may have been a fast.
  static bool secondDone(DailyEntry d) => d.waterIntake > 0 || d.azkar['sleep'] == true;

  /// The only suggestions the coach still makes, by id.
  static bool keeps(String step) => step.startsWith('prayer_') || step.startsWith('azkar_') || step == 'rest_back' || step == 'water';
}

class LightDaysNotifier extends StateNotifier<Set<String>> {
  LightDaysNotifier() : super(LightDays.saved());

  void start(DateTime now, {int days = 1}) =>
      _keep({...state, for (var i = 0; i < days.clamp(1, LightDays.most); i++) dayKey(DateTime(now.year, now.month, now.day + i))});

  /// Back to a full day, from today on. Light days gone by stay light.
  void stop(DateTime now) {
    final today = dayKey(now);
    _keep({for (final d in state) if (d.compareTo(today) < 0) d});
  }

  void _keep(Set<String> days) {
    state = days;
    Hive.box('settings').put(LightDays.key, days.toList()..sort());
  }
}

final lightDaysProvider = StateNotifierProvider<LightDaysNotifier, Set<String>>((ref) => LightDaysNotifier());

/// Days left of the light days, today included; 0 on an ordinary day.
/// Children have a small enough day already.
final lightLeftProvider = Provider<int>((ref) {
  if (ref.watch(userRoleProvider) == UserRole.child) return 0;
  return LightDays.left(ref.watch(lightDaysProvider), ref.watch(timeProvider));
});
