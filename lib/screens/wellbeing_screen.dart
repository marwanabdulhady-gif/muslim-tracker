import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../data/wellbeing_words.dart';
import '../logic/companion.dart' show Say;
import '../logic/prayer_schedule.dart';
import '../logic/wellbeing.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart';
import '../providers/wellbeing_provider.dart';
import '../services/floating_coach.dart';
import '../services/notification_service.dart';
import '../services/wellbeing.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/companion/companion_card.dart' show AnswerChip;
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';
import '../widgets/wellbeing/wellbeing_card.dart';

/// The last week's sleep, and what the coach reminds of.
class WellbeingScreen extends ConsumerWidget {
  const WellbeingScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const WellbeingScreen()));

  Future<void> _wipe(BuildContext context, WidgetRef ref, String Function(Say) say) async {
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(say(WellWords.wipeAsk)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(say(WellWords.cancel))),
          PaperButton(label: say(WellWords.wipe), onTap: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (go == true) ref.read(wellbeingProvider.notifier).wipe();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final s = ref.watch(wellbeingProvider);
    final notifier = ref.read(wellbeingProvider.notifier);
    final reminders = ref.watch(remindersProvider);
    final guide = ref.watch(guideSpeaksProvider).value ?? false; // one voice is enough
    String say(Say line) => wellSay(ref, line);
    final bed = TimeOfDay(hour: s.bedAt ~/ 60, minute: s.bedAt % 60);

    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        margin: false,
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.xxl, 8, AppSpace.xxl, 40),
            children: [
              const Align(alignment: AlignmentDirectional.centerStart, child: BackButton()),
              Text(say(WellWords.title), style: bigTitle(context)),
              const SizedBox(height: 18),
              if (!s.on)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: PaperButton(label: say(WellWords.start), filled: true, onTap: () => startWellbeing(context, ref, onPage: true)),
                )
              else ...[
                if (!s.access) ...[
                  Text(say(WellWords.noAccess), style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.5)),
                  const SizedBox(height: 6),
                  Text(say(WellWords.blocked), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
                  for (final (i, step) in WellWords.unlockSteps.indexed)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('${i + 1}. ${say(step)}', style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.5)),
                    ),
                  const SizedBox(height: 10),
                  Wrap(spacing: 10, runSpacing: 8, children: [
                    PaperButton(label: say(WellWords.askGo), filled: true, onTap: Wellbeing.askAccess),
                    PaperButton(label: say(WellWords.appInfo), onTap: FloatingCoach.openAppInfo),
                  ]),
                  const SizedBox(height: 8),
                  Text(say(WellWords.noMenu), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
                  const SizedBox(height: 24),
                ],
                Text(say(WellWords.week), style: context.text.titleLarge?.copyWith(color: p.ink)),
                const SizedBox(height: 12),
                const _Week(),
                const SizedBox(height: 28),
                Text(say(WellWords.reminders), style: context.text.titleLarge?.copyWith(color: p.ink)),
                const SizedBox(height: 6),
                if (s.access) ...[
                  CheckRow(
                    emoji: '😴',
                    label: say(WellWords.bedOn),
                    subtitle: say(WellWords.bedOnSub),
                    color: CategoryColors.evening,
                    checked: s.bed,
                    onTap: () => notifier.set(s.copyWith(bed: !s.bed)),
                  ),
                  if (guide)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(say(WellWords.breaksGuide), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
                    )
                  else
                    CheckRow(
                      emoji: '📱',
                      label: say(WellWords.breaksOn),
                      subtitle: say(WellWords.breaksOnSub),
                      color: CategoryColors.water,
                      checked: s.breaks,
                      onTap: () => notifier.set(s.copyWith(breaks: !s.breaks)),
                    ),
                  if (s.breaks && !guide)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 38, top: 2, bottom: 8),
                      child: Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final (m, e) in const [(30, '🌱'), (45, '🌿'), (90, '🌳')])
                          AnswerChip(
                            emoji: e,
                            label: say(WellWords.minutes).replaceAll('{m}', '$m'),
                            selected: s.limit == m,
                            ink: p.ink,
                            onTap: () => notifier.set(s.copyWith(limit: m)),
                          ),
                      ]),
                    ),
                ],
                CheckRow(
                  emoji: '🏃',
                  label: say(WellWords.moveOn),
                  subtitle: say(WellWords.moveOnSub),
                  color: CategoryColors.fitness,
                  checked: reminders.exercise,
                  onTap: () async {
                    if (!reminders.exercise && !await NotificationService.requestPermission()) return;
                    ref.read(remindersProvider.notifier).set(ref.read(remindersProvider).copyWith(exercise: !reminders.exercise));
                  },
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(child: Text(say(WellWords.bedAt), style: context.text.titleMedium?.copyWith(color: p.ink))),
                  PaperButton(
                    label: MaterialLocalizations.of(context).formatTimeOfDay(bed),
                    onTap: () async {
                      final t = await showTimePicker(context: context, initialTime: bed);
                      if (t != null) notifier.set(ref.read(wellbeingProvider).copyWith(bedAt: t.hour * 60 + t.minute));
                    },
                  ),
                ]),
                const SizedBox(height: 28),
                Wrap(spacing: 6, runSpacing: 4, children: [
                  TextButton(onPressed: notifier.turnOff, child: Text(say(WellWords.off))),
                  if (s.nights.isNotEmpty || s.phone.isNotEmpty) TextButton(onPressed: () => _wipe(context, ref, say), child: Text(say(WellWords.wipe))),
                ]),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Seven nights as pen-drawn bars, today last. A tap on one corrects it.
class _Week extends ConsumerWidget {
  const _Week();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final now = currentTime(ref);
    final s = ref.watch(wellbeingProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final days = [for (var i = 6; i >= 0; i--) DateTime(now.year, now.month, now.day - i)];
    final nights = [for (final d in days) s.nightOf(d)];
    const high = 120.0, most = 10 * 60;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final (i, d) in days.indexed)
          Expanded(
            child: TapScale(
              onTap: () => askNight(context, ref, d),
              child: Semantics(
                button: true,
                label: '${DateFormat.EEEE(lang).format(d)} ${nights[i] == null ? '' : hoursText(nights[i]!.asleep.inMinutes)}',
                excludeSemantics: true,
                child: Column(children: [
                  if (nights[i] case final n?) ...[
                    Text(hoursText(n.asleep.inMinutes), style: context.text.labelMedium?.copyWith(color: p.ink)),
                    const SizedBox(height: 4),
                  ],
                  SizedBox(
                    width: 26,
                    height: nights[i] == null ? 14 : (high * nights[i]!.asleep.inMinutes / most).clamp(16, high),
                    child: SketchBorder(
                      color: nights[i] == null ? p.border : CategoryColors.evening,
                      width: 1.6,
                      seed: i + 3,
                      fill: nights[i] == null ? null : CategoryColors.evening.withValues(alpha: nights[i]!.asleep >= sleepGoal ? 0.45 : 0.16),
                      padding: EdgeInsets.zero,
                      child: const SizedBox.expand(),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(DateFormat.E(lang).format(d), maxLines: 1, style: context.text.labelSmall?.copyWith(color: p.muted)),
                ]),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 10),
      Text(wellSay(ref, nights.any((n) => n != null) ? WellWords.guessNote : WellWords.weekEmpty),
          style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4)),
    ]);
  }
}
