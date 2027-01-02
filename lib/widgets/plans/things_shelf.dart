import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/library.dart';
import '../../data/docs/plans.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../garden/plan_plants.dart';
import '../knowledge/lib_objects.dart';
import '../knowledge/library_widgets.dart' show showAddLibrarySheet;
import '../room/notebook.dart';
import '../ui/motion.dart';
import 'what_for.dart';

/// A heading in the pen's hand.
class PenHead extends StatelessWidget {
  final String text;
  const PenHead(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Semantics(header: true, child: Text(text, style: penStyle(context, 22)));
}

/// A shelf with [things] standing on it, and a way to add another.
class ThingsShelf extends StatelessWidget {
  final List<LibItem> things;
  final double high;
  final ValueChanged<LibItem>? onTap;
  final VoidCallback? onAdd;
  final String? addLabel;
  const ThingsShelf(this.things, {this.high = 90, this.onTap, this.onAdd, this.addLabel, super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: high + 22,
        child: Stack(children: [
          Positioned(left: 0, right: 0, bottom: 0, height: 12, child: CustomPaint(painter: CrayonDrawing((c, s) => drawBoard(c, Offset.zero & s)))),
          Positioned.fill(
            bottom: 9,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    for (final b in things)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(end: 9),
                        child: Semantics(
                          container: true,
                          button: onTap != null,
                          label: b.title,
                          excludeSemantics: true,
                          child: TapScale(onTap: onTap == null ? null : () => onTap!(b), child: LibObject(b, height: b.type == LibType.book || b.type == LibType.course ? high : high * 0.66)),
                        ),
                      ),
                  ]),
                ),
              ),
              if (onAdd != null)
                Semantics(
                  container: true,
                  button: true,
                  label: addLabel,
                  child: TapScale(
                    onTap: onAdd,
                    child: SizedBox(
                      width: 46,
                      height: 56,
                      child: CustomPaint(
                        painter: CrayonDrawing((c, s) {
                          final o = s.center(Offset.zero), ink = strokeInk(context.coachInk);
                          c
                            ..drawLine(o - const Offset(9, 0), o + const Offset(9, 0), ink)
                            ..drawLine(o - const Offset(0, 9), o + const Offset(0, 9), ink);
                        }, context.coachInk),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]),
      );
}

Paint strokeInk(Color color) => Paint()
  ..color = color
  ..style = PaintingStyle.stroke
  ..strokeWidth = 2.6
  ..strokeCap = StrokeCap.round;

/// «حاجتها»: what in معرفتي is for this plan, on a shelf of its own.
class PlanThings extends ConsumerWidget {
  final Plan plan;
  const PlanThings(this.plan, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), mine = 'plan:${plan.id}';
    final things = [for (final b in ref.watch(libraryProvider)) if (b.forWhat == mine) b];
    if (things.isEmpty && plan.inDrawer) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PenHead(l10n.get('ppThings')),
      if (things.isEmpty) Text(l10n.get('ppThingsNone'), style: context.text.bodyMedium?.copyWith(color: context.pencil)),
      const SizedBox(height: 2),
      ThingsShelf(things, high: things.isEmpty ? 52 : 90, onTap: (b) => showWhatFor(context, ref, b), onAdd: plan.inDrawer ? null : () => _add(context, ref, mine), addLabel: l10n.get('ppThingsAdd', her: ref.watch(speaksToHerProvider))),
    ]);
  }

  Future<void> _add(BuildContext context, WidgetRef ref, String mine) => showSlip<void>(context, (sheet) {
        final l10n = AppLocalizations.of(sheet);
        final others = [for (final b in ref.read(libraryProvider)) if (b.forWhat != mine && !b.finished) b];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get('ppThingsPick'), style: penStyle(sheet, 25)),
          if (others.isEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(l10n.get('ppThingsEmpty', her: ref.read(speaksToHerProvider)), style: sheet.text.bodyMedium?.copyWith(color: sheet.pencil))),
          const SizedBox(height: 16),
          Wrap(spacing: 16, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.end, children: [
            for (final b in others)
              Semantics(
                container: true,
                button: true,
                label: b.title,
                excludeSemantics: true,
                child: TapScale(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    PaperSounds.play(PaperSound.check);
                    ref.read(libraryProvider.notifier).edit(b.copyWith(forWhat: mine));
                    Navigator.of(sheet).pop();
                  },
                  child: LibObject(b, height: b.type == LibType.book || b.type == LibType.course ? 104 : 72),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: InkWord(l10n.get('ppThingsNew'), color: sheet.coachInk, patch: const Color(0xFF6BAA8A), onTap: () {
              Navigator.of(sheet).pop();
              showAddLibrarySheet(context, ref, forWhat: mine);
            }),
          ),
        ]);
      });
}

