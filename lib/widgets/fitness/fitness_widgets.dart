import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/fitness.dart';
import '../../data/docs/synced_doc.dart';
import '../../data/sport_plans.dart';
import '../../data/training_plans.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/companion.dart' show Say;
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../illustrations/base.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/inputs.dart';
import '../room/notebook.dart';
import '../room/page_marks.dart';
import '../ui/motion.dart';
import '../ui/undo.dart';
import 'sport_panel.dart';
import 'sport_ui.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';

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

/// The sports to log, and the way to add another.
class SportChips extends ConsumerWidget {
  final Color color;
  const SportChips({super.key, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), doc = ref.watch(fitnessProvider), day = dayKey(ref.watch(currentDateProvider));
    return LayoutBuilder(builder: (context, c) {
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
        });
  }
}

/// A sport by name, with its picture.
class SportName extends StatelessWidget {
  final Sport sport;
  const SportName(this.sport, {super.key});

  @override
  Widget build(BuildContext context) => Row(children: [
        AnimatedEmoji(sport.emoji, motion: EmojiMotion.bounce, size: 34, active: true),
        const SizedBox(width: 8),
        Expanded(child: Text(sportName(sport, AppLocalizations.of(context)), style: context.text.headlineSmall)),
      ]);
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
      onTap: () => showLogMinutesSheet(context, ref, sport),
      child: GestureDetector(
        onLongPress: () {
          HapticFeedback.mediumImpact();
          showSportSheet(context, ref, sport);
        },
        child: SketchBorder(
          color: on ? color : p.border,
          width: on ? 2 : 1.2,
          seed: sport.id.hashCode % 50,
          fill: on ? color.withValues(alpha: 0.14) : null,
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            children: [
              AnimatedEmoji(sport.emoji, motion: on ? EmojiMotion.bounce : EmojiMotion.float, size: 24, active: on),
              Text(sportName(sport, l10n),
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium),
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
              SportName(sport),
              const SizedBox(height: 12),
              Center(child: NumberStepper(value: minutes, max: 600, color: c, unit: l10n.get('minutes'), onChanged: (v) => setState(() => minutes = v))),
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  for (final add in const [5, 10, 15, 30, 60])
                    TapScale(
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
  final say = speakNow(ref);
  var emoji = sportEmojis.first, usual = 30, least = 10;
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
                  style: context.text.titleMedium,
                  decoration: InputDecoration(label: InkText('✎ ${l10n.get('sportName')}')),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final e in sportEmojis)
                      TapScale(
                        onTap: () => setState(() => emoji = e),
                        child: AnimatedContainer(
                          duration: AppMotion.fast,
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: e == emoji ? p.highlighter : Colors.transparent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(e, style: const TextStyle(fontSize: 24)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final (ask, value, set) in [
                  (const Say('كام دقيقة عادةً؟', 'How many minutes, usually?'), usual, (int v) => usual = v),
                  (const Say('وفي يوم تعبان؟', 'And on a tired day?', 'وفي يوم تعبانة؟'), least, (int v) => least = v),
                ])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(children: [
                      Expanded(child: Text(say(ask), style: context.text.titleMedium)),
                      NumberStepper(value: value, min: 1, max: 240, color: CategoryColors.fitness, onChanged: (v) => setState(() => set(v))),
                    ]),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () {
                    if (name.text.trim().isEmpty) return;
                    ref.read(fitnessProvider.notifier).addSport(name.text.trim(), emoji, usual: usual, least: math.min(usual, least));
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
    final doc = ref.watch(fitnessProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final female = ref.watch(userRoleProvider) == UserRole.adultFemale;
    final plan = planById(doc.plan?.planId);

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
              const InkText('📋', style: TextStyle(fontSize: 26)),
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
    final active = doc.plan!;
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
                    Text(plan.nameIn(lang), style: context.text.titleLarge?.copyWith(color: const Color(0xFF2E2614))),
                    Text(l10n.fmt('sessionOf', {'n': active.done.length, 't': sessions.length}),
                        style: context.text.labelLarge?.copyWith(color: const Color(0xFF6A5C38))),
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.get('changePlan'),
                icon: const Doodle(Icons.swap_horiz_rounded, color: Color(0xFF6A5C38)),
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
                duration: AppMotion.medium,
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
              Expanded(child: InkText(l10n.get('planComplete'), style: context.text.titleLarge?.copyWith(color: const Color(0xFF2E2614)))),
            ])
          else ...[
            Text('${l10n.get('todaySession')}: ${s.title} · ${s.minutes} ${l10n.get('minShort')}',
                style: context.text.titleMedium?.copyWith(color: const Color(0xFF2E2614))),
            const SizedBox(height: 4),
            for (final step in s.steps)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 1),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('•  ', style: TextStyle(color: plan.color, fontSize: 16)),
                    Expanded(child: Text(step, style: context.text.bodyMedium?.copyWith(color: const Color(0xFF3B3320)))),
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
                    child: InkText('✓ ${l10n.get('sessionDone')}',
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

/// Every plan there is to choose from. [goal] puts the one that suits it first.
Future<void> showPlanPicker(BuildContext context, WidgetRef ref, {SportGoal? goal}) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => Consumer(builder: (sheet, ref, _) {
        final l10n = AppLocalizations.of(sheet), say = speakOf(ref), lang = ref.watch(localeProvider).languageCode, female = ref.watch(userRoleProvider) == UserRole.adultFemale;
        final doc = ref.watch(fitnessProvider), n = ref.read(fitnessProvider.notifier), plans = offeredPlans(doc.plan?.planId);
        if (goal != null) {
          final first = plans.indexWhere((p) => p.id == goal.first);
          plans.insert(0, plans.removeAt(first));
        }
        Widget row({required Widget picture, required String name, required String under, required Widget action, String? tag}) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                picture,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (tag != null) Handwritten(tag, color: sheet.coachInk, size: 19),
                    Text(name, style: sheet.text.titleMedium?.copyWith(color: sheet.myInk, height: 1.3)),
                    Pencilled(under),
                    action,
                  ]),
                ),
              ]),
            );
        void start(TrainingPlan plan) {
          final was = doc.plan, messenger = ScaffoldMessenger.of(context);
          n.startPlan(plan.id, from: ref.read(currentDateProvider));
          Navigator.pop(sheet);
          if (was != null) offerUndo(messenger, l10n, say(Say('بدأنا «${plan.nameIn('ar')}»', 'Started "${plan.nameIn('en')}"')), () => n.putPlan(was));
        }

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.86),
            child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 0, 18, 20), children: [
              Text(l10n.get('trainingPlans'), style: sheet.text.headlineSmall),
              const SizedBox(height: 10),
              for (final plan in plans)
                row(
                  picture: plan.guided ? MovePicture(plan.workouts.first.steps.first.what, size: 78) : Illustration(painter: plan.painter(female: female), color: plan.color, size: 78),
                  tag: goal?.first == plan.id ? say(const Say('أنسب بداية ليك', 'A good first step for you', 'أنسب بداية ليكي')) : null,
                  name: plan.nameIn(lang),
                  under: [
                    plan.descIn(lang),
                    [
                      plan.levelIn(lang),
                      if (plan.guided) say(Say('${plan.weeks} ${plan.weeks > 10 ? 'أسبوع' : 'أسابيع'}، ${plan.days.length == 2 ? 'مرتين' : '${plan.days.length} أيام'} في الأسبوع', '${plan.weeks} weeks, ${plan.days.length} days a week')) else l10n.fmt('nSessions', {'n': plan.sessions(lang).length}),
                      if (doc.finishedPlans.contains(plan.id)) say(const Say('خلصتها قبل كده', 'done before', 'خلصتيها قبل كده')),
                    ].join(' · '),
                  ].join('\n'),
                  action: doc.plan?.planId == plan.id
                      ? InkWord(l10n.get('stopPlan'), small: true, color: sheet.pencil, onTap: () {
                          final was = doc.plan!, messenger = ScaffoldMessenger.of(context);
                          n.stopPlan();
                          Navigator.pop(sheet);
                          offerUndo(messenger, l10n, say(const Say('وقّفنا الخطة', 'Plan stopped')), () => n.putPlan(was));
                        })
                      : InkWord(l10n.get('startPlan'), small: true, color: sheet.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => start(plan)),
                ),
              row(
                picture: MovePicture(salahMoves['asr']!.what, size: 78),
                name: say(const Say('ركعات الحركة', 'A move after each prayer')),
                under: say(const Say('دقيقتين بعد كل صلاة، لوحدها أو مع أي خطة', 'Two minutes after each prayer, alone or beside any plan')),
                action: InkWord(say(doc.afterPrayers ? const Say('شغّالة، نوقّفها', 'On. Turn off') : const Say('نشغّلها', 'Turn on')), small: true, on: doc.afterPrayers, color: sheet.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => n.setAfterPrayers(!doc.afterPrayers)),
              ),
              Pencilled(say(askDoctor)),
            ]),
          ),
        );
      }),
    );
