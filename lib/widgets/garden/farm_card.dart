import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/farm.dart';
import '../../logic/small_step.dart';
import '../../providers/companion_provider.dart';
import '../../providers/garden_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../theme/app_palette.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/garden_plants.dart';
import '../illustrations/room.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import 'garden_card.dart';

/// The radio has come while the user was outside: the room colours it in when
/// it's next seen.
final radioNewProvider = StateProvider<bool>((ref) => false);

/// Plants the tree of the step under way, if it's finished, and says what came
/// to the house with it.
({StepKind kind, FarmThing? thing})? plantStep(WidgetRef ref) {
  final steps = ref.read(smallStepsProvider), farm = ref.read(farmProvider);
  if (steps.now == null || farm == null || !farm.ready) return null;
  final thing = farm.coming;
  ref.read(smallStepsProvider.notifier).put(steps.plant());
  if (thing == FarmThing.radio) ref.read(radioNewProvider.notifier).state = true;
  return (kind: steps.now!.kind, thing: thing);
}

/// How far what's next is, in one line; or the one sentence that says how the
/// house grows.
String farmSays(AppLocalizations l10n, Farm farm, {bool her = false}) {
  final step = farm.step, left = farm.goal - farm.done;
  if (step == null) return l10n.get('farmFirst', her: her);
  if (left <= 0) return l10n.get('stepReady', her: her);
  final coming = farm.coming, days = l10n.fmt(switch (left) { 1 => 'farmMoreOne', 2 => 'farmMoreTwo', <= 10 => 'farmMoreFew', _ => 'farmMoreMany' }, {'n': '$left'});
  return l10n.fmt(coming == null ? 'farmThenTree' : 'farmThen_${coming.name}', {'days': '$days${step.brings ? l10n.get('farmOf_${step.name}') : ''}'});
}

const _ink = Color(0xFF2A3350);

/// A slip of paper by the land: what comes next, and how far it is. One thing
/// at a time.
class FarmCard extends ConsumerWidget {
  final Farm farm;
  final String? came; // what has just come
  final VoidCallback onPlant;
  final VoidCallback? onOpen, onRoom;
  const FarmCard({super.key, required this.farm, required this.onPlant, this.came, this.onOpen, this.onRoom});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), step = farm.step;
    final waits = came == null && step != null && !farm.ready && step.waitsInRest && ref.watch(restingProvider);
    final says = came ?? (waits ? l10n.get('stepWaits') : farmSays(l10n, farm, her: her)), ready = came == null && farm.ready;
    final word = came != null ? (onRoom == null ? null : l10n.get('farmSee', her: her)) : ready ? l10n.get('stepPlant', her: her) : step == null ? l10n.get('stepBegin', her: her) : null;
    final next = farm.coming ?? (step == null ? farm.next : null);
    return Semantics(
      button: true,
      label: [says, if (word != null) word, if (step != null && !ready && came == null) l10n.fmt('stepOf', {'n': '${farm.done}', 'g': '${farm.goal}'})].join('. '),
      excludeSemantics: true,
      child: TapScale(
        onTap: came != null ? onRoom : (ready ? onPlant : onOpen),
        child: SketchBorder(
            color: const Color(0xFFB9A98C),
            seed: 23,
            width: 1.3,
            fill: const Color(0xFFFFFBF0),
            padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 10, 7),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (came == null && !ready) ...[
                  SizedBox.square(dimension: 38, child: CustomPaint(painter: next != null ? FarmThingPainter(next) : const _Sprig())),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(says.replaceFirst('، ', '،\n').replaceFirst(', and', ',\nand'), maxLines: 3, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: _ink, fontSize: 14.5, height: 1.25, fontWeight: FontWeight.w700)),
                    if (word != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: DecoratedBox(
                          decoration: BoxDecoration(color: ready || came != null ? gardenColor : const Color(0xFFE4EED6), borderRadius: BorderRadius.circular(9)),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(10, 3, 10, 4),
                            child: FittedBox(fit: BoxFit.scaleDown, child: Text(word, maxLines: 1, style: context.text.titleSmall?.copyWith(color: ready || came != null ? const Color(0xFFFFFBEF) : const Color(0xFF2F5A36), fontSize: 14, fontWeight: FontWeight.w700))),
                          ),
                        ),
                      )
                    else if (step != null && came == null)
                      Padding(padding: const EdgeInsets.only(top: 5), child: StepDots(done: farm.done, goal: farm.goal, color: gardenColor, size: farm.goal > 8 ? 11 : 15)),
                  ]),
                ),
              ]),
            ),
          ),
      ),
    );
  }
}

/// The step's own plant, on the slip.
class _Sprig extends CustomPainter {
  const _Sprig();
  @override
  void paint(Canvas canvas, Size size) => drawDayPlant(CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), Offset(size.width / 2, size.height - 4), size.height * 1.3, 0.3);
  @override
  bool shouldRepaint(_Sprig old) => false;
}
