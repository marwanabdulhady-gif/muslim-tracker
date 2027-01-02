import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/together_lines.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/my_habits_provider.dart';
import '../providers/preferences_provider.dart';
import '../widgets/illustrations/figures.dart' show CoachMood;
import 'ambience.dart';
import 'companion.dart' show Say;
import 'day_score.dart';
import 'prayer_schedule.dart';

/// Something the coach can do along with the user, from beginning to end. The
/// app is one loop everywhere: the coach calls, does it with them, it's
/// recorded, and the coach is glad.
enum Deed {
  prayer('prayer', CoachMood.pray),
  quran('quran', CoachMood.read),
  task('tasks', CoachMood.write),
  sport('fitness', CoachMood.run),
  reading('knowledge', CoachMood.read),

  /// Done in a moment: recorded right away, and drunk together.
  water('water', CoachMood.water),

  /// The same at Maghrib in Ramadan: a date and a glass of water.
  iftar('water', CoachMood.iftar);

  final String page; // the section it belongs to
  final CoachMood move;
  const Deed(this.page, this.move);
}

/// What's left to do together on a section's page; null when there's nothing,
/// or it isn't the time.
Deed? deedOn(String page, DailyEntry day, {String? currentFard, bool resting = false, bool fasting = false, bool breaking = false}) => switch (page) {
      'prayer' when !resting && currentFard != null && day.prayerStatus[currentFard]?.fard != true => Deed.prayer,
      'quran' when !resting && !day.quranRead => Deed.quran,
      'tasks' when day.mainTask.trim().isNotEmpty && !day.mainTaskCompleted => Deed.task,
      'fitness' => Deed.sport,
      'knowledge' when !day.knowledgeCompleted => Deed.reading,
      'water' when breaking => Deed.iftar,
      'water' when !fasting && day.waterIntake < 8 => Deed.water,
      _ => null,
    };

/// The same for the page that's open; only today is lived together.
final deedProvider = Provider.family<Deed?, String>((ref, page) {
  final now = ref.watch(timeProvider), open = ref.watch(currentDateProvider);
  if (open.year != now.year || open.month != now.month || open.day != now.day) return null;
  final around = ref.watch(ambienceProvider);
  return deedOn(page, ref.watch(dailyEntryProvider), currentFard: PrayerSchedule.of(ref.watch(cityProvider), now).currentFard(now), resting: around.resting, fasting: around.fasting, breaking: around.breaking);
});

typedef Act = ({CoachMood move, List<Say> says});

/// What the coach does along with something just recorded: [after] against
/// [before], the same day's page. [habits] are the moves of the user's small
/// habits. Null when it's nothing with a move of its own.
Act? actFor(DailyEntry before, DailyEntry after, {Map<String, CoachMood> habits = const {}, bool resting = false, bool fasting = false, bool breaking = false}) {
  Act act(CoachMood move, String lines) => (move: move, says: withYouLines[lines]!);
  if (fardPrayers.any((k) => after.prayerStatus[k]?.fard == true && before.prayerStatus[k]?.fard != true)) return act(CoachMood.dua, 'prayer');
  if (after.azkar.entries.any((e) => e.value && before.azkar[e.key] != true)) return act(CoachMood.happy, 'prayer');
  if ((after.quranRead && !before.quranRead) || after.quranPages > before.quranPages) return act(CoachMood.read, 'quran');
  if (after.waterIntake > before.waterIntake) return fasting ? null : (breaking ? act(CoachMood.iftar, 'iftar') : act(CoachMood.water, 'water'));
  if (after.fitnessDuration > before.fitnessDuration) return act(resting ? CoachMood.stretch : CoachMood.run, 'fitness');
  if (after.silatRahim && !before.silatRahim) return act(CoachMood.call, 'parents');
  if (after.knowledgeCompleted && !before.knowledgeCompleted) return act(CoachMood.read, 'knowledge');
  for (final e in after.roleSpecificTasks.entries) {
    if (!e.value || before.roleSpecificTasks[e.key] == true) continue;
    if (isHabitKey(e.key)) {
      final move = habits[e.key];
      if (move == null || (fasting && const {CoachMood.water, CoachMood.tea, CoachMood.dates}.contains(move))) return null;
      return act(move, 'habits');
    }
    if (householdKeys.contains(e.key)) return act(CoachMood.sweep, 'household');
    if (e.key == 'callParents' || e.key == 'remindParents') return act(CoachMood.call, 'parents');
    if (e.key == 'duaaParents') return resting ? null : act(CoachMood.dua, 'prayer');
    if (e.key.startsWith('knowledge_')) return act(CoachMood.read, 'knowledge');
    if (e.key.startsWith('fitness_')) return act(CoachMood.strong, 'fitness');
    if (isCustomTodoKey(e.key)) return act(CoachMood.write, 'tasks');
  }
  return null;
}

/// [actFor] with everything it depends on, as things are now.
Act? actNow(WidgetRef ref, DailyEntry before, DailyEntry after) {
  final around = ref.read(ambienceProvider);
  return actFor(before, after,
      habits: ref.read(userRoleProvider) == UserRole.child ? const {} : {for (final h in ref.read(myHabitsProvider)) h.id: h.move}, resting: around.resting, fasting: around.fasting, breaking: around.breaking);
}
