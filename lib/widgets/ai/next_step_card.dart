import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/insights.dart' show CoachAction;
import '../../data/adhkar.dart';
import '../../screens/adhkar_screen.dart';
import '../../screens/hifz_screen.dart';
import '../../screens/night_screen.dart';
import '../../screens/together_screen.dart';
import '../../logic/coach_tone.dart';
import '../../logic/next_step.dart';
import '../../logic/offline_coach.dart';
import '../../logic/swap.dart';
import '../../logic/together.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/next_step_provider.dart';
import '../../providers/woop_provider.dart';
import '../../services/notification_service.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../dashboard/light_day_view.dart' show showLightDaySheet;
import '../rest/rest_corner.dart';
import '../ui/paper_button.dart';
import '../ui/undo.dart';
import '../companion/companion_card.dart' show openToday, scrollHere;
import '../companion/coach_moment.dart';
import '../illustrations/coach_scenes.dart';
import 'ai_widgets.dart';
import 'held_back_sheet.dart';
import '../journal/ink_text.dart';

/// The suggestion as a sentence, firmer when the same thing keeps being left.
String stepText(AppLocalizations l10n, NextStep step, {bool her = false, CoachTone tone = CoachTone.tender, String name = ''}) {
  if (nudgeFor(step.id, tone) case final nudge? when !step.args.containsKey('p')) {
    final line = inOneLine(nudge, l10n.locale.languageCode, her: her, name: name);
    return step.args['h'] == null ? line : '${step.args['h']} $line';
  }
  final args = {...step.args};
  if (args['p'] case final String prayer) args['p'] = l10n.get(prayer);
  return l10n.fmt(step.key, args, her: her);
}

/// Does what the suggestion offers, right from the note.
Future<void> runStep(BuildContext context, WidgetRef ref, NextStep step, {CoachAction? instead}) async {
  final action = instead ?? step.action;
  if (action == null) return;
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final snooze = ref.read(stepSnoozeProvider.notifier);
  snooze.lastAnswered = DateTime.now();

  void record(void Function(DailyEntryNotifier day, bool done) write) {
    if (!DateUtils.isSameDay(ref.read(currentDateProvider), DateTime.now())) {
      ref.read(currentDateProvider.notifier).state = DateTime.now();
    }
    final day = ref.read(dailyEntryProvider.notifier);
    write(day, true);
    PaperSounds.play(PaperSound.check);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: InkText(l10n.get('nsRecorded')),
        duration: const Duration(seconds: 3),
        persist: false, // a bar with a button stays until it's closed otherwise
        action: SnackBarAction(
          label: l10n.get('undo'),
          onPressed: () {
            if (day.mounted) write(day, false);
          },
        ),
      ));
  }

  switch (action.type) {
    case StepAction.addWater:
      if (!DateUtils.isSameDay(ref.read(currentDateProvider), DateTime.now())) {
        ref.read(currentDateProvider.notifier).state = DateTime.now();
      }
      final cups = ref.read(dailyEntryProvider).waterIntake;
      record((day, done) => day.updateWaterIntake(done ? cups + 1 : cups));
    case StepAction.morningAzkar:
      record((day, done) => day.updateAzkar('morning', done));
    case StepAction.eveningAzkar:
      record((day, done) => day.updateAzkar('evening', done));
    case StepAction.sleepAzkar:
      record((day, done) => day.updateAzkar('sleep', done));
    case StepAction.readAzkar:
      await AdhkarScreen.open(context, AdhkarTime.values.byName(action.value));
    case StepAction.together:
      openToday(ref);
      await TogetherScreen.open(context, ref, Deed.values.byName(action.value));
    case StepAction.hifz:
      await HifzScreen.open(context);
    case StepAction.night:
      await NightScreen.open(context);
    case StepAction.lightDay:
      await showLightDaySheet(context);
    case StepAction.swapDone:
      final swap = ref.read(swapProvider.notifier), today = DateTime.now();
      swap.mark(today, true);
      PaperSounds.play(PaperSound.check);
      offerUndo(messenger, l10n, l10n.get('nsRecorded'), () {
        if (swap.mounted) swap.mark(today, false);
      });
    case StepAction.restStart:
      startRest(context, ref);
    case StepAction.restEnd:
      endRest(context, ref);
    case StepAction.doHabit:
      record((day, done) => day.updateRoleTask(action.value, done));
    case StepAction.finishTask:
      record((day, done) => day.updateMainTaskCompleted(done));
    default:
      final message = await applyCoachAction(context, ref, action);
      if (message == null) return; // opened a page; the step stays until it's done
      snooze.snooze(step, DateTime.now());
      messenger.showSnackBar(SnackBar(content: InkText(message)));
  }
}

final _scheduledFor = <String>{}; // one notification per day per app run

/// The day's one notification from the coach, for later today.
void scheduleCoachNote(WidgetRef ref, AppLocalizations l10n) {
  if (!_scheduledFor.add(dayKey(DateTime.now()))) return;
  final note = offlineNudge(currentCoachData(ref, l10n));
  final at = note.when(DateTime.now());
  if (at != null) NotificationService.setAiNudge(at, note.title, note.body);
}

/// One note with the most useful next step, on top of the ones after it.
/// Answering it slides the next one up.
class NextStepCard extends ConsumerStatefulWidget {
  /// On the day's line, which has its own margins.
  final bool inLine;
  const NextStepCard({super.key, this.inLine = false});

  @override
  ConsumerState<NextStepCard> createState() => _NextStepCardState();
}

class _NextStepCardState extends ConsumerState<NextStepCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) scheduleCoachNote(ref, AppLocalizations.of(context));
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final steps = ref.watch(nextStepsProvider);
    final her = ref.watch(speaksToHerProvider);
    ref.listen(pinnedStepProvider, (_, id) {
      if (id != null) scrollHere(context);
    });
    final step = steps.firstOrNull;
    final plan = ref.watch(woopProvider);
    const ink = Color(0xFF2E2614);
    const soft = Color(0xFF6B5C33);

    return Padding(
      padding: widget.inLine ? EdgeInsets.zero : const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 18, AppSpace.page + 10, 0),
      child: Stack(
        children: [
          if (steps.length > 1)
            Positioned.fill(
              child: Transform.rotate(
                angle: 0.028,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: p.cardAlt,
                    boxShadow: [BoxShadow(color: p.shadow, blurRadius: 5, offset: const Offset(0, 2))],
                  ),
                ),
              ),
            ),
          AnimatedSize(
            duration: AppMotion.medium,
            curve: AppMotion.emphasized,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 420),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                children: [
                  for (final old in previous) Positioned(top: 0, left: 0, right: 0, child: old),
                  if (current != null) current,
                ],
              ),
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, 0.12), end: Offset.zero).animate(a),
                  child: RotationTransition(turns: Tween(begin: -0.012, end: 0.0).animate(a), child: child),
                ),
              ),
              child: StickyNote(
                key: ValueKey(step == null ? 'rest' : '${step.id}${step.args}'),
                color: const Color(0xFFE9F0DF),
                angle: 0,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: LayoutBuilder(
                  builder: (context, box) => Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (step == null) CoachPicture(CoachScene.rest, size: (box.maxWidth * 0.36).clamp(56, 104)) else CoachAvatar(size: 50, mood: moodForStep(step.id, ref.watch(coachToneProvider(step.id)))),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.get(step == null ? 'nsRestTitle' : (step.isInsight ? 'insTitle' : 'nsTitle')),
                              style: context.text.titleSmall?.copyWith(color: soft),
                            ),
                            const SizedBox(height: 2),
                            InkText(
                              step == null ? l10n.get('nsRest', her: her) : '${step.emoji} ${stepText(l10n, step, her: her, tone: ref.watch(coachToneProvider(step.id)), name: ref.watch(companionPrefsProvider).name)}',
                              style: context.text.bodyLarge?.copyWith(color: ink, height: 1.45),
                            ),
                            if (plan.isReady) ...[
                              const SizedBox(height: 6),
                              Text(plan.ifThen(l10n.locale.languageCode), style: context.text.titleSmall?.copyWith(color: soft, height: 1.35)),
                            ],
                            if (step != null) ...[
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 12,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  // one button; anything else is a quiet link
                                  if (step.lead ?? step.action case final main?)
                                    PaperButton(
                                      label: l10n.get(main.label),
                                      color: const Color(0xFF3F6350),
                                      filled: true,
                                      onTap: () => runStep(context, ref, step, instead: main),
                                    ),
                                  if (step.lead != null && step.action != null)
                                    TextButton(
                                      style: TextButton.styleFrom(foregroundColor: const Color(0xFF3F6350)),
                                      onPressed: () => runStep(context, ref, step),
                                      child: Text(l10n.get(step.action!.label)),
                                    ),
                                  TextButton(
                                    style: TextButton.styleFrom(foregroundColor: soft),
                                    onPressed: () {
                                      PaperSounds.play(PaperSound.crinkle);
                                      ref.read(stepSnoozeProvider.notifier).snooze(step, DateTime.now());
                                    },
                                    child: Text(l10n.get(step.action == null ? 'nsOk' : 'nsLater')),
                                  ),
                                  // left for days: ask what got in the way
                                  if (ref.watch(userRoleProvider) != UserRole.child && ref.watch(coachToneProvider(step.id)) != CoachTone.tender)
                                    TextButton(
                                      style: TextButton.styleFrom(foregroundColor: soft),
                                      onPressed: () => showHeldBack(context, ref),
                                      child: Text(l10n.get('heldTitle')),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
