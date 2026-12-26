import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/fitness.dart';
import '../../data/docs/synced_doc.dart';
import '../../data/training_plans.dart';
import '../../l10n/app_localizations.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../illustrations/base.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/inputs.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';

String sportName(Sport s, AppLocalizations l10n) => s.custom ? (s.name ?? '') : l10n.get(s.nameKey!);

/// Keeps the day entry's minutes/activity in sync with the workouts log.
void syncDayFitness(WidgetRef ref, String day) {
  final doc = ref.read(fitnessProvider);
  final m = doc.on(day);
  final total = doc.minutesOn(day);
  final notifier = ref.read(dailyEntryProvider.notifier);
  notifier.updateFitnessDuration(total);
  if (m.isNotEmpty) {
    final top = m.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
    notifier.updateFitnessActivity(top);
  }
}

/// The fitness section body: training plan, sports to log, today's total.
class FitnessPanel extends ConsumerWidget {
  final Color color;
  const FitnessPanel({super.key, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final doc = ref.watch(fitnessProvider);
    final day = dayKey(ref.watch(currentDateProvider));
    final todayMin = doc.minutesOn(day);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PlanCard(),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: Text('🏅 ${l10n.get('mySports')}', style: context.text.headlineSmall)),
            SketchRing(
              progress: (todayMin / 30).clamp(0.0, 1.0),
              size: 48,
              color: color,
              track: p.border.withValues(alpha: 0.5),
              child: Text('$todayMin', style: context.text.titleMedium?.copyWith(color: color, height: 1)),
            ),
            const SizedBox(width: 4),
            Text(l10n.get('minutes'), style: context.text.labelMedium?.copyWith(color: p.muted)),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(builder: (context, c) {
          const gap = 8.0;
          final w = (c.maxWidth - gap * 3) / 4;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final s in doc.sports)
                SizedBox(width: w, child: _SportChip(sport: s, minutes: doc.on(day)[s.id] ?? 0, color: color)),
              SizedBox(
                width: w,
                child: TapScale(
                  semanticLabel: l10n.get('newSport'),
                  minTarget: 48,
                  onTap: () => showAddSportSheet(context, ref),
                  child: SketchBorder(
                    color: color,
                    seed: 66,
                    fill: color.withValues(alpha: 0.06),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Column(
                      children: [
                        Doodle(Icons.add_rounded, color: color, size: 28),
                        Text(l10n.get('newSport'),
                            textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: color)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }
}

class _SportChip extends ConsumerWidget {
  final Sport sport;
  final int minutes;
  final Color color;
  const _SportChip({required this.sport, required this.minutes, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final on = minutes > 0;
    return TapScale(
      semanticLabel: on ? '${sportName(sport, l10n)}: $minutes ${l10n.get('minShort')}' : sportName(sport, l10n),
      semanticHint: sport.custom ? l10n.get('holdToDelete') : null,
      semanticSelected: on,
      onTap: () => showLogMinutesSheet(context, ref, sport),
      onLongPress: sport.custom
          ? () => ref.read(fitnessProvider.notifier).removeSport(sport.id)
          : null,
      child: SketchBorder(
          color: on ? color : p.border,
          width: on ? 2 : 1.2,
          seed: sport.id.hashCode % 50,
          fill: on ? color.withValues(alpha: 0.14) : null,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            children: [
              AnimatedEmoji(sport.emoji, motion: on ? EmojiMotion.bounce : EmojiMotion.float, size: 24, active: on),
              // Wrap, never ellipsis: custom sport names stay readable
              // at text scale 2.0 (accessibility-as-code).
              Text(sportName(sport, l10n),
                  textAlign: TextAlign.center, style: context.text.labelMedium),
              AnimatedSwitcher(
                duration: AppMotion.fast,
                child: Text(
                  on ? '$minutes ${l10n.get('minShort')}' : ' ',
                  key: ValueKey(minutes),
                  style: context.text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
      ),
    );
  }
}

Future<void> showLogMinutesSheet(BuildContext context, WidgetRef ref, Sport sport) async {
  final l10n = AppLocalizations.of(context);
  final day = dayKey(ref.read(currentDateProvider));
  var minutes = ref.read(fitnessProvider).on(day)[sport.id] ?? 0;
  await showModalBottomSheet(
    context: context,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      final c = CategoryColors.fitness;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  AnimatedEmoji(sport.emoji, motion: EmojiMotion.bounce, size: 34, active: true),
                  const SizedBox(width: 8),
                  Text(sportName(sport, l10n), style: context.text.headlineSmall),
                ],
              ),
              const SizedBox(height: 12),
              Center(child: NumberStepper(value: minutes, max: 600, color: c, editable: true, unit: l10n.get('minutes'), onChanged: (v) => setState(() => minutes = v))),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  for (final add in const [5, 10, 15, 30, 60])
                    TapScale(
                      semanticLabel: '+$add ${l10n.get('minutes')}',
                      minTarget: 48,
                      onTap: () => setState(() => minutes += add),
                      child: SketchBorder(
                        color: c,
                        seed: add,
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        child: Text('+$add', style: context.text.titleSmall?.copyWith(color: c)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  ref.read(fitnessProvider.notifier).setMinutes(day, sport.id, minutes);
                  syncDayFitness(ref, day);
                  Navigator.pop(context);
                },
                child: Text(l10n.get('save')),
              ),
            ],
          ),
        ),
      );
    }),
  );
}

Future<void> showAddSportSheet(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final name = TextEditingController();
  var emoji = sportEmojis.first;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      final p = context.palette;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  AnimatedEmoji(emoji, motion: EmojiMotion.bounce, size: 34, active: true),
                  const SizedBox(width: 8),
                  Text(l10n.get('newSport'), style: context.text.headlineSmall),
                ]),
                TextField(
                  controller: name,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) {
                    if (name.text.trim().isEmpty) return;
                    ref.read(fitnessProvider.notifier).addSport(name.text.trim(), emoji);
                    Navigator.pop(context);
                  },
                  style: context.text.titleMedium,
                  decoration: InputDecoration(labelText: '✎ ${l10n.get('sportName')}'),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in sportEmojis)
                      TapScale(
                        semanticLabel: e,
                        semanticSelected: e == emoji,
                        minTarget: 48,
                        onTap: () => setState(() => emoji = e),
                        child: AnimatedContainer(
                          duration: AppMotion.perhaps(context, AppMotion.fast),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: e == emoji ? p.highlighter : Colors.transparent,
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                          ),
                          child: Text(e, style: const TextStyle(fontSize: 24)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () {
                    if (name.text.trim().isEmpty) return;
                    ref.read(fitnessProvider.notifier).addSport(name.text.trim(), emoji);
                    Navigator.pop(context);
                  },
                  child: Text(l10n.get('save')),
                ),
              ],
            ),
          ),
        ),
      );
    }),
  );
}

/// The active plan's next session, or an invitation to pick a plan.
class PlanCard extends ConsumerWidget {
  const PlanCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    // Perf: only plan state, not every logged minute, rebuilds this card.
    final activePlan = ref.watch(fitnessProvider.select((d) => d.plan));
    final lang = ref.watch(localeProvider).languageCode;
    final female = ref.watch(userRoleProvider) == UserRole.adultFemale;
    final plan = planById(activePlan?.planId);

    if (plan == null) {
      return TapScale(
        onTap: () => showPlanPicker(context, ref),
        child: SketchBorder(
          color: CategoryColors.fitness,
          seed: 31,
          fill: CategoryColors.fitness.withValues(alpha: 0.06),
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              const Text('📋', style: TextStyle(fontSize: 26)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l10n.get('pickPlan'), style: context.text.titleMedium?.copyWith(color: CategoryColors.fitness)),
                    Text(l10n.get('pickPlanSub'), style: context.text.labelSmall?.copyWith(color: p.muted)),
                  ],
                ),
              ),
              const Doodle(Icons.chevron_right_rounded, color: CategoryColors.fitness),
            ],
          ),
        ),
      );
    }

    final sessions = plan.sessions(lang);
    final active = activePlan!;
    final idx = active.next.clamp(0, sessions.length - 1);
    final s = sessions[idx];
    final complete = active.done.length >= sessions.length;
    final day = dayKey(ref.watch(currentDateProvider));

    return StickyNote(
      color: Color.lerp(const Color(0xFFFFF4C2), plan.color, 0.12)!,
      angle: 0.008,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Illustration(painter: plan.painter(female: female), color: plan.color, size: 76, done: complete, period: const Duration(seconds: 4)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(plan.nameIn(lang), style: context.text.titleLarge?.copyWith(color: NoteInk.onPaper)),
                    Text(l10n.fmt('sessionOf', {'n': active.done.length, 't': sessions.length}),
                        style: context.text.labelLarge?.copyWith(color: NoteInk.mutedOnPaper)),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.get('changePlan'),
                icon: const Doodle(Icons.swap_horiz_rounded, color: NoteInk.mutedOnPaper),
                onPressed: () => showPlanPicker(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 6),
          // session dots
          Wrap(
            spacing: 3,
            runSpacing: 3,
            children: List.generate(sessions.length, (i) {
              final d = active.done.contains(i);
              return AnimatedContainer(
                duration: AppMotion.perhaps(context, AppMotion.medium),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: d ? plan.color : Colors.transparent,
                  border: Border.all(color: i == idx && !complete ? plan.color : const Color(0x553B3320), width: i == idx ? 2 : 1),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          if (complete)
            Row(children: [
              InkStamp(center: '✓', color: p.accent, size: 56),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.get('planComplete'), style: context.text.titleLarge?.copyWith(color: NoteInk.onPaper))),
            ])
          else ...[
            Text('${l10n.get('todaySession')}: ${s.title} · ${s.minutes} ${l10n.get('minShort')}',
                style: context.text.titleMedium?.copyWith(color: NoteInk.onPaper)),
            const SizedBox(height: 4),
            for (final step in s.steps)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: TextStyle(color: plan.color, fontSize: 16)),
                    Expanded(child: Text(step, style: context.text.bodyMedium?.copyWith(color: NoteInk.onPaper))),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TapScale(
                onTap: () {
                  final finished = ref
                      .read(fitnessProvider.notifier)
                      .completeSession(idx, sessions.length, day, plan.sportId, s.minutes);
                  syncDayFitness(ref, day);
                  HapticFeedback.mediumImpact();
                  Celebration.burst(context, count: finished ? 100 : 40);
                },
                child: Transform.rotate(
                  angle: -0.04,
                  child: SketchBorder(
                    color: plan.color,
                    width: 2.2,
                    seed: 99,
                    fill: plan.color.withValues(alpha: 0.15),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text('✓ ${l10n.get('sessionDone')}',
                        style: context.text.titleMedium?.copyWith(color: plan.color)),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> showPlanPicker(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final lang = ref.read(localeProvider).languageCode;
  final female = ref.read(userRoleProvider) == UserRole.adultFemale;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) {
      final p = context.palette;
      final doc = ref.read(fitnessProvider);
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
          // Lazy: plan illustrations are custom painters; only visible
          // plans build (flutter_performance), header is item 0.
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            itemCount: trainingPlans.length + 1,
            itemBuilder: (context, index) {
              if (index == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text('📋 ${l10n.get('trainingPlans')}', style: context.text.headlineSmall),
                );
              }
              final i = index - 1;
              return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: () {
                    final plan = trainingPlans[i];
                    final current = doc.plan?.planId == plan.id;
                    final finished = doc.finishedPlans.contains(plan.id);
                    return SketchBorder(
                      color: current ? plan.color : p.border,
                      width: current ? 2.2 : 1.3,
                      seed: i + 40,
                      fill: current ? plan.color.withValues(alpha: 0.08) : p.card,
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          Illustration(painter: plan.painter(female: female), color: plan.color, size: 72, done: current),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${plan.emoji} ${plan.nameIn(lang)}', style: context.text.titleMedium),
                                Text(plan.descIn(lang), style: context.text.bodySmall?.copyWith(color: p.muted)),
                                const SizedBox(height: 4),
                                Wrap(spacing: 6, children: [
                                  _Tag(plan.levelIn(lang), plan.color),
                                  _Tag(l10n.fmt('nSessions', {'n': plan.sessions(lang).length}), plan.color),
                                  if (finished) _Tag('🏅 ${l10n.get('done')}', p.accent),
                                ]),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          current
                              ? TextButton(
                                  onPressed: () {
                                    ref.read(fitnessProvider.notifier).stopPlan();
                                    Navigator.pop(context);
                                  },
                                  child: Text(l10n.get('stopPlan'), style: TextStyle(color: p.margin)),
                                )
                              : FilledButton(
                                  style: FilledButton.styleFrom(backgroundColor: plan.color, padding: const EdgeInsets.symmetric(horizontal: 12)),
                                  onPressed: () {
                                    ref.read(fitnessProvider.notifier).startPlan(plan.id);
                                    Navigator.pop(context);
                                  },
                                  child: Text(l10n.get('startPlan')),
                                ),
                        ],
                      ),
                    ).animate(delay: (50 * i).ms).fadeIn(duration: 250.ms).slideY(begin: 0.06);
                  }(),
                );
            },
          ),
        ),
      );
    },
  );
}

class _Tag extends StatelessWidget {
  final String text;
  final Color color;
  const _Tag(this.text, this.color);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.sm)),
        child: Text(text, style: context.text.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700)),
      );
}
