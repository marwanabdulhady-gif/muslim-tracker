import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/adhkar.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/light_day.dart';
import '../../logic/prayer_schedule.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../providers/seasonal_provider.dart';
import '../../screens/adhkar_screen.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../companion/coach_moment.dart';
import '../illustrations/base.dart';
import '../illustrations/coach.dart';
import '../illustrations/coach_scenes.dart';
import '../illustrations/habit_icons.dart' show glassPainter;
import '../illustrations/light_icons.dart';
import '../illustrations/scenes.dart' show moonPainter, sunrisePainter;
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import '../ui/undo.dart';
import 'prayer_widgets.dart' show setFard;

const _calm = Color(0xFF4F7F95);

/// The way into a light day, on the day's own page: whoever needs it has no
/// strength to look for it in the settings.
class LightDayDoor extends ConsumerWidget {
  const LightDayDoor({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 8, AppSpace.page, 0),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Semantics(
          button: true,
          child: TapScale(
            onTap: () => showLightDaySheet(context),
            child: SketchBorder(
              color: _calm.withValues(alpha: 0.6),
              seed: 23,
              fill: Color.alphaBlend(_calm.withValues(alpha: 0.08), p.card),
              padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 16, 5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Illustration(painter: blanketPainter, color: _calm, size: 42, period: Duration(seconds: 5)),
                const SizedBox(width: 10),
                Flexible(child: Text(l10n.get('lightDoor'), style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.25))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Says what a light day is, and asks only for how long. Never why.
Future<void> showLightDaySheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => Consumer(builder: (context, ref, _) {
        final l10n = AppLocalizations.of(context);
        final p = context.palette;
        void start(int days) {
          HapticFeedback.selectionClick();
          PaperSounds.play(PaperSound.crinkle);
          ref.read(lightDaysProvider.notifier).start(currentTime(ref), days: days);
          Navigator.of(context).pop();
        }

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const CoachPicture(CoachScene.rest, size: 170, doing: CoachMood.care),
              const SizedBox(height: 8),
              Text(l10n.get('lightTitle'), style: context.text.headlineSmall?.copyWith(color: p.ink)),
              const SizedBox(height: 6),
              Text(l10n.get('lightAskBody', her: ref.watch(speaksToHerProvider)),
                  textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.5)),
              const SizedBox(height: 16),
              Wrap(spacing: 14, runSpacing: 10, alignment: WrapAlignment.center, children: [
                PaperButton(label: l10n.get('lightToday'), color: _calm, filled: true, onTap: () => start(1)),
                PaperButton(label: l10n.get('light3'), color: _calm, onTap: () => start(3)),
              ]),
              const SizedBox(height: 10),
              Text(l10n.get('lightEnds'), style: context.text.labelMedium?.copyWith(color: p.muted)),
            ]),
          ),
        );
      }),
    );

/// The whole page on a light day: the coach resting, a lantern for each prayer
/// and two small things. No counts, and nothing else to scroll past.
class LightDayView extends ConsumerWidget {
  const LightDayView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final day = ref.watch(dailyEntryProvider), now = currentTime(ref);
    final her = ref.watch(speaksToHerProvider), resting = ref.watch(restingProvider), fasting = ref.watch(fastingProvider);
    final things = LightDays.things(fasting: fasting);
    final hour = LightDays.azkarAt(now, ref.watch(scheduleProvider));
    bool isDone(LightThing x) => switch (x) {
          LightThing.azkar => LightDays.azkarDone(day),
          LightThing.water => day.waterIntake > 0,
          LightThing.sleepAzkar => day.azkar['sleep'] == true,
        };
    final all = things.every(isDone) && (resting || fardPrayers.every((k) => day.prayerStatus[k]?.fard == true));
    final notifier = ref.read(dailyEntryProvider.notifier);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 24, 6, AppSpace.page, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: CoachPicture(CoachScene.rest, size: 210, doing: fasting ? CoachMood.sleepy : null)),
        const SizedBox(height: 4),
        Text(l10n.get('lightTitle'), textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: p.ink)),
        const SizedBox(height: 4),
        Text(l10n.get(all ? 'lightDone' : (resting ? 'lightBodyRest' : 'lightBody'), her: her),
            textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.muted, height: 1.45)),
        const SizedBox(height: 18),
        if (!resting) ...[
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, k) in fardPrayers.indexed)
              Expanded(
                child: _Tap(
                  label: l10n.get(k),
                  done: day.prayerStatus[k]?.fard == true,
                  onTap: () => setFard(context, ref, k, day.prayerStatus[k]?.fard != true),
                  child: Column(children: [
                    LayoutBuilder(
                      builder: (context, box) => Illustration(
                        painter: lanternPainter(lanternGlass[i]),
                        color: lanternGlass[i],
                        size: box.maxWidth.clamp(40, 76),
                        done: day.prayerStatus[k]?.fard == true,
                        period: Duration(milliseconds: 4200 + i * 370),
                      ),
                    ),
                    const SizedBox(height: 2),
                    FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.get(k), style: context.text.titleSmall?.copyWith(color: p.ink))),
                  ]),
                ),
              ),
          ]),
          const SizedBox(height: 22),
        ],
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final (i, x) in things.indexed) ...[
            if (i > 0) const SizedBox(width: 14),
            Expanded(
              child: switch (x) {
                LightThing.azkar => _Thing(
                    label: l10n.get('${hour}Azkar'),
                    painter: hour == 'morning' ? sunrisePainter : moonPainter,
                    color: hour == 'morning' ? const Color(0xFFE59A3C) : const Color(0xFF6C7BC4),
                    done: isDone(x),
                    seed: 61,
                    onTap: () => AdhkarScreen.open(context, AdhkarTime.values.byName(hour)),
                  ),
                LightThing.water => _Thing(
                    label: l10n.get('lightCup'),
                    painter: glassPainter,
                    color: CategoryColors.water,
                    done: isDone(x),
                    seed: 62,
                    onTap: () {
                      PaperSounds.play(PaperSound.check);
                      final cups = day.waterIntake;
                      notifier.updateWaterIntake(cups + 1);
                      offerUndo(ScaffoldMessenger.of(context), l10n, l10n.get('nsRecorded'), () {
                        if (notifier.mounted) notifier.updateWaterIntake(cups);
                      });
                    },
                  ),
                LightThing.sleepAzkar => _Thing(
                    label: l10n.get('sleepAzkar'),
                    painter: moonPainter,
                    color: const Color(0xFF6C7BC4),
                    done: isDone(x),
                    seed: 63,
                    onTap: () => AdhkarScreen.open(context, AdhkarTime.sleep),
                  ),
              },
            ),
          ],
        ]),
        const SizedBox(height: 24),
        Text(l10n.get('lightLeft${ref.watch(lightLeftProvider).clamp(1, 3)}'),
            textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.muted)),
        Center(
          child: TextButton(
            onPressed: () => ref.read(lightDaysProvider.notifier).stop(currentTime(ref)),
            child: Text(l10n.get('lightEnd'), style: context.text.titleSmall?.copyWith(color: p.pen)),
          ),
        ),
      ]),
    );
  }
}

class _Tap extends StatelessWidget {
  final String label;
  final bool done;
  final VoidCallback onTap;
  final Widget child;
  const _Tap({required this.label, required this.done, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: done,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: TapScale(onTap: onTap, child: child),
      );
}

class _Thing extends StatelessWidget {
  final String label;
  final IlloPainterFn painter;
  final Color color;
  final bool done;
  final int seed;
  final VoidCallback onTap;
  const _Thing({required this.label, required this.painter, required this.color, required this.done, required this.seed, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return _Tap(
      label: label,
      done: done,
      onTap: onTap,
      child: SketchBorder(
        color: done ? color : color.withValues(alpha: 0.55),
        width: done ? 2.4 : 1.6,
        seed: seed,
        fill: Color.alphaBlend(color.withValues(alpha: done ? 0.2 : 0.08), p.card),
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
        child: Column(children: [
          Illustration(painter: painter, color: color, size: 88, done: done, period: const Duration(seconds: 5)),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, child: InkText(done ? '✓ $label' : label, style: context.text.titleMedium?.copyWith(color: p.ink))),
        ]),
      ),
    );
  }
}
