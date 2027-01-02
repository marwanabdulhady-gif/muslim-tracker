import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/garden.dart';
import '../../logic/small_step.dart';
import '../../logic/ambience.dart';
import '../../providers/companion_provider.dart';
import '../../providers/garden_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../screens/garden_screen.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../illustrations/calm_icons.dart' show beadsPainter, kindCallPainter;
import '../illustrations/garden_plants.dart';
import '../illustrations/habit_icons.dart' show mushafPainter, prayingPainter;
import '../illustrations/pack_icons.dart' show walkPainter;
import '../journal/sketch.dart';
import '../room/country_outside.dart';
import '../sky/page_scene.dart' show RoomStill;
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import 'farm_card.dart';
import 'plan_plants.dart';

const gardenColor = Color(0xFF4C8250);

(IlloPainterFn, Color) stepLook(StepKind k, bool her) => switch (k) {
      StepKind.fajr => (prayingPainter(her: her), const Color(0xFF6C7BC4)),
      StepKind.quran => (mushafPainter, const Color(0xFF3F8F6B)),
      StepKind.azkar => (beadsPainter, const Color(0xFF4F9C95)),
      StepKind.move => (walkPainter, const Color(0xFFD9822F)),
      StepKind.family => (kindCallPainter, const Color(0xFFD95F6F)),
    };

/// The land by the house, as wide as it's given: the same that is outside the
/// window, or as much of it as [crop].
class GardenView extends ConsumerWidget {
  static const land = Rect.fromLTWH(-32, 408, 322, 276);
  final Rect crop;
  const GardenView({super.key, this.crop = land});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), farm = ref.watch(farmProvider);
    if (farm == null) return const SizedBox.shrink();
    return Semantics(
      image: true,
      label: '${gardenCount(l10n, ref.watch(gardenProvider))} ${l10n.get('gardenHint')}',
      child: AspectRatio(
        aspectRatio: crop.width / crop.height,
        child: LayoutBuilder(
          builder: (context, box) => RoomStill(
            size: crop.size,
            scale: (box.maxWidth / crop.width * MediaQuery.devicePixelRatioOf(context) * 1.2).clamp(1.0, 4.0),
            painter: FarmStill(farm, crop, night: ref.watch(ambienceProvider).light.stars, rtl: Directionality.of(context) == TextDirection.rtl),
          ),
        ),
      ),
    );
  }
}

/// How many beds have something growing. Never out of how many: the garden
/// isn't a mark.
String gardenCount(AppLocalizations l10n, List<GardenPlotData> plots) {
  final n = plots.where((p) => p.grown).length;
  return l10n.fmt(switch (n) { 0 => 'gardenNone', 1 => 'gardenOne', 2 => 'gardenTwo', <= 10 => 'gardenFew', _ => 'gardenMany' }, {'n': '$n'});
}

/// The garden among other things on a page: a tap opens it.
class GardenCard extends ConsumerWidget {
  const GardenCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    return TapScale(
      onTap: () => GardenScreen.open(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.get('gardenTitle'), textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: p.ink)),
        const SizedBox(height: 6),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 24), child: GardenView()),
        const SizedBox(height: 4),
        Text(l10n.get('gardenHint'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.muted)),
      ]),
    );
  }
}

/// The open day's plant, growing as the day is written. A tap opens the garden.
class DayPlant extends StatelessWidget {
  final double growth, size;
  const DayPlant({super.key, required this.growth, this.size = 124});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      button: true,
      label: '${l10n.get(PlantStage.of(growth).line)}. ${l10n.get('gardenOpen')}',
      excludeSemantics: true,
      child: TapScale(
        onTap: () => GardenScreen.open(context),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: growth),
          duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, g, _) => Illustration(painter: dayPlantPainter(g), color: gardenColor, size: size, period: const Duration(seconds: 5)),
        ),
      ),
    );
  }
}

/// The small step, in one line: begin one, see how far it is, or plant its tree.
class StepStrip extends ConsumerWidget {
  /// What to do once its tree is in; by default the garden opens on it.
  final ValueChanged<StepKind>? onPlanted;
  const StepStrip({super.key, this.onPlanted});

  void _plant(BuildContext context, WidgetRef ref) {
    final steps = ref.read(smallStepsProvider), was = steps.now;
    if (was == null) return;
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.check);
    plantStep(ref);
    onPlanted == null ? GardenScreen.open(context, planted: was.kind) : onPlanted!(was.kind);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    final her = ref.watch(speaksToHerProvider), step = ref.watch(smallStepsProvider).now, done = ref.watch(stepDoneProvider);
    final ready = step != null && done >= step.goal, waits = step != null && !ready && step.kind.waitsInRest && ref.watch(restingProvider);
    final (painter, color) = step == null ? (gardenTreePainter(GardenTree.olive), gardenColor) : stepLook(step.kind, her);
    final title = step == null ? l10n.get('stepBegin', her: her) : l10n.get('step_${step.kind.name}');
    final line = step == null
        ? l10n.get('stepBeginLine')
        : ready
            ? l10n.get('stepReady', her: her)
            : waits
                ? l10n.get('stepWaits')
                : null;
    return Semantics(
      button: true,
      label: '$title. ${line ?? l10n.fmt('stepOf', {'n': '$done', 'g': '${step!.goal}'})}',
      excludeSemantics: true,
      child: TapScale(
        onTap: () => ready ? _plant(context, ref) : GardenScreen.open(context),
        child: SketchBorder(
          color: ready ? color : color.withValues(alpha: 0.55),
          width: ready ? 2.4 : 1.6,
          seed: 47,
          fill: Color.alphaBlend(color.withValues(alpha: ready ? 0.2 : 0.09), p.card),
          padding: const EdgeInsetsDirectional.fromSTEB(10, 7, 12, 7),
          child: Row(children: [
            // under way, it grows in a pot as a plan does
            if (step == null) Illustration(painter: painter, color: color, size: 46, period: const Duration(seconds: 5)) else Pot(clay: Color.lerp(color, const Color(0xFFFFF3D9), 0.12)!, growth: math.max(0.08, done / step.goal), size: const Size(46, 54), wide: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.25)),
                const SizedBox(height: 3),
                if (line != null) Text(line, style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.3)) else StepDots(done: done, goal: step!.goal, color: color),
              ]),
            ),
            if (ready) ...[
              const SizedBox(width: 8),
              PaperButton(label: l10n.get('stepPlant', her: her), color: gardenColor, filled: true, onTap: () => _plant(context, ref)),
            ],
          ]),
        ),
      ),
    );
  }
}

/// A leaf for each day of the step; those done are green.
class StepDots extends StatelessWidget {
  final int done, goal;
  final Color color;
  final double size;
  const StepDots({super.key, required this.done, required this.goal, required this.color, this.size = 17});

  @override
  Widget build(BuildContext context) => Wrap(spacing: 4, runSpacing: 3, children: [
        for (var i = 0; i < goal; i++) CustomPaint(size: Size(size, size), painter: _LeafDot(i < done, color, context.palette.muted, i)),
      ]);
}

class _LeafDot extends CustomPainter {
  final bool on;
  final Color color, line;
  final int seed;
  const _LeafDot(this.on, this.color, this.line, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, tilt = seed.isEven ? 0.0 : 0.06 * w;
    final leaf = Path()
      ..moveTo(w * 0.12, w * 0.9 - tilt)
      ..quadraticBezierTo(w * 0.02, w * 0.2, w * 0.9, w * 0.1 + tilt)
      ..quadraticBezierTo(w * 0.95, w * 0.95, w * 0.12, w * 0.9 - tilt);
    if (on) canvas.drawPath(leaf, fillP(color));
    canvas.drawPath(leaf, strokeP(on ? Color.lerp(color, Colors.black, 0.25)! : line.withValues(alpha: 0.55), 1.4));
    if (on) canvas.drawLine(Offset(w * 0.2, w * 0.82), Offset(w * 0.68, w * 0.32), strokeP(Colors.white.withValues(alpha: 0.7), 1.2));
  }

  @override
  bool shouldRepaint(_LeafDot old) => old.on != on || old.color != color || old.line != line;
}
