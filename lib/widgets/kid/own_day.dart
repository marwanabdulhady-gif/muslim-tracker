import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/adhkar.dart';
import '../../data/docs/kid_room.dart';
import '../../data/home_words.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/companion.dart' show Say;
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/kid_room.dart';
import '../../logic/prayer_schedule.dart';
import '../../models/daily_entry.dart';
import '../../providers/app_providers.dart';
import '../../screens/adhkar_screen.dart';
import '../../screens/family_tree_screen.dart';
import '../../screens/kid_timetable_screen.dart';
import '../../services/paper_sounds.dart';
import '../family/grown_door.dart' show askLine;
import 'kid_notes.dart';

/// The day as a list its owner runs: what belongs to this hour, one thing of
/// their own, and the way to their timetable and their family.
class OwnDaySlip extends ConsumerWidget {
  final ValueChanged<int>? onLamp; // the prayer that was just ticked
  final VoidCallback? onTimetable;
  const OwnDaySlip({super.key, this.onLamp, this.onTimetable});

  static const _adhkar = {KidDeed.adhkarAm: AdhkarTime.morning, KidDeed.adhkarPm: AdhkarTime.evening, KidDeed.adhkarSleep: AdhkarTime.sleep};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(kidRoomProvider), day = ref.watch(dailyEntryProvider), now = ref.watch(timeProvider), times = ref.watch(scheduleProvider), lang = ref.watch(localeProvider).languageCode, l10n = AppLocalizations.of(context);
    final fard = times.currentFard(now), write = ref.read(dailyEntryProvider.notifier), mine = day.mainTask.trim();
    String w(Say s) => s.of(lang, her: room.girl ?? false).replaceAll('{p}', fard == null ? '' : l10n.get(fard)).replaceAll('{d}', kidDayName(bagDay(now)).of(lang));
    void sound(bool was) {
      PaperSounds.play(was ? PaperSound.crinkle : PaperSound.check);
      HapticFeedback.selectionClick();
    }

    void tick(KidDeed deed, bool done) {
      if (!done && _adhkar[deed] != null) {
        AdhkarScreen.open(context, _adhkar[deed]!);
        return;
      }
      sound(done);
      switch (deed) {
        case KidDeed.prayer:
          final was = day.prayerStatus[fard!] ?? PrayerDetails();
          write.updatePrayer(fard, PrayerDetails(sunnahBefore: was.sunnahBefore, sunnahAfter: was.sunnahAfter, fard: !done, onTime: !done && times.isOnTime(fard, now)));
          if (!done) onLamp?.call(fardPrayers.indexOf(fard));
        case KidDeed.quran:
          write.updateQuranRead(!done);
          if (!done && room.surah.isNotEmpty) write.updateQuranSurah(room.surah);
        case KidDeed.adhkarAm || KidDeed.adhkarPm || KidDeed.adhkarSleep:
          write.updateAzkar(_adhkar[deed]!.name, false);
        default:
          write.updateRoleTask(deed.key!, !done);
      }
    }

    final lines = <DayLine>[
      if (mine.isNotEmpty)
        (key: 'mine', word: mine, done: day.mainTaskCompleted, tap: () {
          sound(day.mainTaskCompleted);
          write.updateMainTaskCompleted(!day.mainTaskCompleted);
        }),
      // everything of this part of the day, as if none of it were done yet
      for (final d in kidNext(day: DailyEntry(id: 'blank'), room: room, schedule: times, now: now, fasting: ref.watch(ambienceProvider).fasting))
        if (deedLines.containsKey(d) && d != KidDeed.water)
          if (d.done(day, times, now) case final done) (key: d.name, word: w(deedLines[d]!), done: done, tap: () => tick(d, done)),
    ];
    // a slip holds five: what's done makes room first
    while (lines.length > 5) {
      final i = lines.indexWhere((l) => l.done);
      i < 0 ? lines.removeLast() : lines.removeAt(i);
    }
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: DaySlip(title: w(myDay), clear: w(dayClear), lines: lines, doing: [
        kidWord(w(addMine), () async {
          final said = await askLine(context, title: w(addMineAsk), done: w(keepIt), start: mine);
          if (said == null || said == mine) return;
          write
            ..updateMainTask(said)
            ..updateMainTaskCompleted(false);
        }, main: mine.isEmpty),
        kidWord(w(timetable), onTimetable ?? () => KidTimetableScreen.open(context)),
        if (ref.watch(kidHasTreeProvider)) kidWord(w(myTree), () => FamilyTreeScreen.open(context)),
      ]),
    );
  }
}
