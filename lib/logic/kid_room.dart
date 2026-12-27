import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/kid_room.dart';
import '../data/docs/synced_doc.dart' show authUserIdProvider;
import '../models/daily_entry.dart';
import 'day_score.dart';
import 'doodle.dart';
import 'next_step.dart' show waterPace;
import 'prayer_schedule.dart';

/// What a child does in their room with the coach. [key] is its place in the
/// day's tasks; the others have a field of their own there.
enum KidDeed {
  prayer,
  water,
  bed('kid:bed'),
  teethAm('kid:teethAm'),
  teethPm('kid:teethPm'),
  wash('kid:wash'),
  shower('kid:shower'),
  clothes('kid:clothes'),
  bag('kid:bag'),
  study('homework'),
  training('play'),
  tidy('kid:tidy'),
  quran,
  adhkarAm,
  adhkarPm,
  adhkarSleep,
  story('reading'),
  nap('nap'),
  food('food'),
  helping('helping'),
  drawing('kid:drawing');

  final String? key;
  const KidDeed([this.key]);

  bool done(DailyEntry day, PrayerSchedule schedule, DateTime now) => switch (this) {
        prayer => switch (schedule.currentFard(now)) { null => true, final fard => day.prayerStatus[fard]?.fard == true },
        water => day.waterIntake >= waterPace(now),
        quran => day.quranRead,
        adhkarAm => day.azkar['morning'] == true,
        adhkarPm => day.azkar['evening'] == true,
        adhkarSleep => day.azkar['sleep'] == true,
        _ => day.roleSpecificTasks[key] == true,
      };
}

/// The day whose things go in the school bag: today's in the morning, and
/// tomorrow's from noon on.
int bagDay(DateTime now) => now.hour < 12 ? now.weekday : now.weekday % 7 + 1;

/// What the coach may ask for at [now], the best first. One is asked for at a
/// time, and nothing is ever late: what has passed is simply not asked for.
List<KidDeed> kidNext({required DailyEntry day, required KidRoomDoc room, required PrayerSchedule schedule, required DateTime now, bool fasting = false}) {
  final today = room.on(now.weekday), out = <KidDeed>[];
  if (now.isBefore(schedule.fajr)) return const [];
  bool due(int hour) => hour > 0 && now.hour >= hour + 12 && now.hour < hour + 15;
  final morning = now.isBefore(schedule.dhuhr), night = !now.isBefore(schedule.isha);
  out.add(KidDeed.prayer);
  if (due(today.study)) out.add(KidDeed.study);
  if (today.sport != null && due(today.sportAt)) out.addAll(const [KidDeed.training, KidDeed.clothes]);
  if (morning) {
    out.addAll([KidDeed.bed, KidDeed.teethAm, KidDeed.adhkarAm, if (today.lessons.isNotEmpty && now.hour < 8) KidDeed.bag]);
  } else if (night) {
    out.addAll([if (room.on(bagDay(now)).lessons.isNotEmpty) KidDeed.bag, KidDeed.teethPm, KidDeed.adhkarSleep]);
  } else {
    if (!now.isBefore(schedule.maghrib)) out.addAll(const [KidDeed.quran, KidDeed.story]);
    if (!now.isBefore(schedule.asr)) out.addAll(const [KidDeed.adhkarPm, KidDeed.tidy]);
  }
  if (!fasting && !night) out.add(KidDeed.water);
  if (!night && !now.isBefore(schedule.dhuhr)) out.add(KidDeed.quran);
  return [for (final d in {...out}) if (!d.done(day, schedule, now)) d];
}

/// One star for each good thing of a day.
int kidStars(DailyEntry d) =>
    fardPrayers.where((k) => d.prayerStatus[k]?.fard == true).length +
    (d.quranRead ? 1 : 0) +
    (d.waterIntake >= 4 ? 1 : 0) +
    d.azkar.values.where((v) => v).length +
    d.roleSpecificTasks.entries.where((e) => e.value && (e.key.startsWith('kid:') || kidActivityKeys.contains(e.key))).length;

/// The child's drawings, apart from the grown-ups' on the same phone.
final kidDoodlesProvider = StateNotifierProvider<DoodlesNotifier, List<Drawing>>((ref) => DoodlesNotifier('child_${ref.watch(authUserIdProvider).value ?? 'guest'}'));
