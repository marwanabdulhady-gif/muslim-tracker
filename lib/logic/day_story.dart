import '../data/docs/moments.dart';
import '../l10n/app_localizations.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'day_score.dart';

/// What the user did today, a line for each thing, as the floating coach
/// tells it. Only what is written in the day: no advice, nothing missing
/// pointed out. Money and the evening's notes are left out, since this can be
/// opened over any app with someone looking.
List<({String emoji, String text})> dayStory(DailyEntry d, AppLocalizations l10n, {required UserRole role, List<Moment> moments = const [], String Function(Moment)? tell}) {
  String names(Iterable<String> keys) => keys.map(l10n.get).join(l10n.get('listComma'));
  final done = [for (final t in d.roleSpecificTasks.entries) if (t.value) t.key];
  final fard = fardPrayers.where((k) => d.prayerStatus[k]?.fard == true);
  final extra = ['duha', 'witr'].where((k) => d.prayerStatus[k]?.fard == true);
  final azkar = [
    if (d.azkar['morning'] == true) 'morningAzkar',
    if (d.azkar['evening'] == true) 'eveningAzkar',
  ];
  final home = role == UserRole.adultFemale ? done.where(householdKeys.contains) : const <String>[];
  return [
    if (fard.isNotEmpty || extra.isNotEmpty) (emoji: '🕌', text: l10n.fmt('storyPrayed', {'p': names([...fard, ...extra])})),
    if (d.quranPages > 0)
      (emoji: '📖', text: l10n.fmt('storyQuran', {'n': d.quranPages}))
    else if (d.quranRead)
      (emoji: '📖', text: l10n.get('storyQuranRead')),
    if (azkar.isNotEmpty) (emoji: '🌅', text: names(azkar)),
    if (d.salawatCount > 0) (emoji: '🤲', text: l10n.fmt('storySalawat', {'n': d.salawatCount})),
    if (d.mainTaskCompleted && d.mainTask.trim().isNotEmpty) (emoji: '🎯', text: d.mainTask.trim()),
    for (final t in done)
      if (isCustomTodoKey(t)) (emoji: '✅', text: t),
    if (home.isNotEmpty) (emoji: '🏡', text: names(home)),
    if (d.silatRahim) (emoji: '🤝', text: l10n.get('silatRahim')),
    if (d.knowledgeCompleted) (emoji: '📚', text: d.knowledgeTask.trim().isEmpty ? l10n.get('storyLearned') : d.knowledgeTask.trim()),
    if (d.fitnessDuration > 0) (emoji: '🏃', text: l10n.fmt('storyExercise', {'n': d.fitnessDuration})),
    if (d.waterIntake > 0) (emoji: '💧', text: l10n.fmt('storyWater', {'n': d.waterIntake})),
    for (final m in moments)
      if (tell?.call(m) case final String words when words.trim().isNotEmpty) (emoji: m.emoji.isEmpty ? '✍️' : m.emoji, text: words.trim()),
  ];
}
