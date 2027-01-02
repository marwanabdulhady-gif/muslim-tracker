import 'sleep_cycles.dart';
import 'sleep_sunnah.dart';
import '../../logic/habit_why.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/companion_provider.dart';
import '../../providers/my_habits_provider.dart';
import '../../screens/habit_pack_screen.dart';
import '../../screens/swap_screen.dart';
import '../../services/notification_service.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart';
import '../illustrations/base.dart';
import '../illustrations/coach_scenes.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';

const habitsColor = Color(0xFF3BA3C4);

String clockOf(BuildContext context, int minute) =>
    MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay(hour: minute ~/ 60, minute: minute % 60));

/// The small habits the user picked. The coach does the next one with them.
class MyHabitsCard extends ConsumerWidget {
  final int index;

  /// Just this one habit, on its own page where it belongs; null for all of them.
  final String? only;
  const MyHabitsCard({super.key, this.index = 0, this.only});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final habits = [for (final h in ref.watch(myHabitsProvider)) if (only == null || h.id == only) h];
    final ticks = ref.watch(dailyEntryProvider).roleSpecificTasks;
    final remind = ref.watch(habitPrefsProvider).remind;
    bool done(MyHabit h) => ticks[h.id] == true;
    final open = [for (final h in habits) if (!done(h)) h];

    // the one whose time came last, or the first to come
    final now = ref.watch(timeProvider), minute = now.hour * 60 + now.minute;
    final next = open.where((h) => h.from <= minute).lastOrNull ?? open.firstOrNull;
    final why = ref.watch(habitWhyProvider);
    // its time has come and it isn't done: the user's own reason, said back
    final reason = next != null && next.from <= minute ? why[next.id] : null;

    Future<void> ask(MyHabit h) async {
      final c = TextEditingController(text: why[h.id] ?? '');
      final out = await showDialog<String>(
        context: context,
        builder: (d) => AlertDialog(
          title: Text(l10n.fmt('whyAsk', {'h': h.name.of(lang, her: her)}, her: her)),
          content: TextField(controller: c, autofocus: true, maxLength: 120, decoration: InputDecoration(hintText: l10n.get('whyHint', her: her), counterText: '')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d), child: Text(l10n.get('cancel'))),
            FilledButton(onPressed: () => Navigator.pop(d, c.text), child: Text(l10n.get('save'))),
          ],
        ),
      );
      if (out != null) ref.read(habitWhyProvider.notifier).set(h.id, out);
    }

    void tick(MyHabit h) {
      if (!done(h)) PaperSounds.play(PaperSound.check);
      ref.read(dailyEntryProvider.notifier).updateRoleTask(h.id, !done(h));
    }

    return SectionCard(
      index: index,
      title: only != null && habits.isNotEmpty ? habits.first.name.of(lang, her: her) : l10n.get('myPack'),
      emoji: '🌱',
      color: habitsColor,
      progress: habits.isEmpty ? null : (habits.length - open.length) / habits.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // an early night: when to lie down to wake for fajr rested
          // and three quiet steps before it, as the sunnah has them
          if (only == 'habit:sleep') ...[SleepCycles(color: habits.isEmpty ? habitsColor : habits.first.color), const SizedBox(height: 10), SleepSunnah(color: habits.isEmpty ? habitsColor : habits.first.color), const SizedBox(height: 18)],
          Center(
            child: habits.isEmpty
                ? CoachMoment(scene: CoachScene.hello, size: 170, title: l10n.get('packEmpty', her: her), line: l10n.get('packEmptyLine', her: her))
                : next == null
                    ? CoachMoment(scene: CoachScene.proud, size: 170, title: l10n.get('packAllDone', her: her))
                    : CoachMoment(
                        key: ValueKey(next.id),
                        scene: CoachScene.hello,
                        doing: next.move,
                        size: 170,
                        title: next.name.of(lang, her: her),
                        line: reason != null ? l10n.fmt('whySaid', {'w': reason}, her: her) : next.call.of(lang, her: her)),
          ),
          const SizedBox(height: 16),
          for (final h in habits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Expanded(
                  child: Semantics(
                    button: true,
                    checked: done(h),
                    label: h.name.of(lang, her: her),
                    excludeSemantics: true,
                    child: TapScale(
                      onTap: () => tick(h),
                      scale: 0.98,
                      child: Row(children: [
                        SketchCheckbox(checked: done(h), color: h.color, boxColor: p.ink.withValues(alpha: 0.7), size: 28),
                        const SizedBox(width: 10),
                        Illustration(painter: h.painter, color: h.color, size: 58, done: done(h)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Highlight(
                              color: h.color.withValues(alpha: 0.25),
                              on: done(h),
                              child: Text(h.name.of(lang, her: her), style: context.text.titleMedium?.copyWith(color: p.ink)),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l10n.get('whyTip', her: her),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => ask(h),
                  icon: Icon(why[h.id] == null ? Icons.help_outline_rounded : Icons.edit_note_rounded, color: why[h.id] == null ? p.muted : h.color),
                ),
                TextButton(
                  onPressed: () async {
                    final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: h.from ~/ 60, minute: h.from % 60));
                    if (t != null) ref.read(habitPrefsProvider.notifier).setTime(h.id, t.hour * 60 + t.minute);
                  },
                  child: Text(clockOf(context, h.from), style: context.text.labelLarge?.copyWith(color: p.muted)),
                ),
              ]),
            ),
          if (only == null) ...[
          const SizedBox(height: 10),
          Center(child: PaperButton(label: '+ ${l10n.get('packAdd', her: her)}', color: habitsColor, filled: habits.isEmpty, onTap: () => HabitPackScreen.open(context))),
          const SizedBox(height: 10),
          Center(child: PaperButton(label: l10n.get('swTitle', her: her), color: swapColor, onTap: () => SwapScreen.open(context))),
          if (habits.isNotEmpty) ...[
            const SizedBox(height: 8),
            CheckRow(
              label: l10n.get('packRemind', her: her),
              subtitle: l10n.get('packRemindSub', her: her),
              color: habitsColor,
              checked: remind,
              onTap: () async {
                if (!remind && !await NotificationService.requestPermission()) {
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('notifDenied'))));
                  return;
                }
                ref.read(habitPrefsProvider.notifier).remind(!remind);
              },
            ),
          ],
          ],
        ],
      ),
    );
  }
}
