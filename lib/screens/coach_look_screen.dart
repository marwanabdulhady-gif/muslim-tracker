import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../logic/coach_look.dart';
import '../providers/companion_provider.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/motion.dart';

/// Dressing the coach: what it wears here, it wears everywhere in the app.
class CoachLookScreen extends ConsumerWidget {
  const CoachLookScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CoachLookScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final her = ref.watch(speaksToHerProvider);
    final look = ref.watch(coachLookProvider);
    final clothes = coachClothes(her), heads = coachHeads(her);

    void wear(CoachLook next) {
      HapticFeedback.selectionClick();
      PaperSounds.play(PaperSound.check);
      ref.read(coachLookProvider.notifier).set(next);
    }

    Widget part(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(title, style: context.text.titleMedium?.copyWith(color: p.ink)), const SizedBox(height: 4), child],
          ),
        );

    Widget colours(String what, List<Color> from, int chosen, ValueChanged<int> onPick) => Row(
          children: [
            for (var i = 0; i < from.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == chosen,
                  label: '$what ${i + 1}',
                  child: TapScale(
                    onTap: () => onPick(i),
                    child: SizedBox(height: 44, child: CustomPaint(painter: _Dab(from[i], i == chosen ? p.pen : p.border, i == chosen, i))),
                  ),
                ),
              ),
          ],
        );

    final bare = !her && look.head == 2;
    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(48, 12, 28, 0),
                child: Column(children: [
                  Text(l10n.get('lookTitle', her: her), style: context.text.displaySmall?.copyWith(color: p.ink, fontSize: 32)),
                  CoachPicture(CoachScene.hello, size: MediaQuery.sizeOf(context).height < 700 ? 150 : 200),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(48, 0, 28, 12),
                  children: [
                    part(l10n.get('lookClothes', her: her),
                        colours(l10n.get('lookClothes', her: her), clothes, look.clothes, (i) => wear(look.copyWith(clothes: i)))),
                    part(
                      l10n.get('lookHead', her: her),
                      Row(
                        children: [
                          for (var i = 0; i < CoachLook.heads; i++) ...[
                            if (i > 0) const SizedBox(width: 12),
                            Expanded(
                              child: Semantics(
                                button: true,
                                selected: i == look.head,
                                label: l10n.get('lookHead$i', her: her),
                                child: TapScale(
                                  onTap: () => wear(look.copyWith(head: i)),
                                  child: SketchBorder(
                                    color: i == look.head ? p.pen : p.border,
                                    width: i == look.head ? 2.4 : 1.2,
                                    seed: 30 + i,
                                    fill: i == look.head ? p.highlighter : p.card,
                                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                                    child: Column(children: [
                                      ExcludeSemantics(
                                        child: Illustration(
                                          painter: coachPainter(her ? FigureStyle.woman : FigureStyle.man, CoachMood.calm,
                                              const Color(0x00000000), look.copyWith(head: i)),
                                          color: p.pen,
                                          size: 76,
                                        ),
                                      ),
                                      ExcludeSemantics(
                                        child: Text(l10n.get('lookHead$i', her: her),
                                            textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.ink)),
                                      ),
                                    ]),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (!bare)
                      part(l10n.get('lookHeadColor', her: her),
                          colours(l10n.get('lookHeadColor', her: her), heads, look.headColor, (i) => wear(look.copyWith(headColor: i)))),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                        child: CheckRow(
                          label: l10n.get('lookGlasses'),
                          color: p.pen,
                          checked: look.glasses,
                          onTap: () => wear(look.copyWith(glasses: !look.glasses)),
                        ),
                      ),
                      if (!her)
                        Expanded(
                          child: CheckRow(
                            label: l10n.get('lookBeard'),
                            color: p.pen,
                            checked: look.beard,
                            onTap: () => wear(look.copyWith(beard: !look.beard)),
                          ),
                        ),
                    ]),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(48, 8, 28, 20),
                child: InkButton(label: l10n.get('lookDone'), onPressed: () => Navigator.of(context).maybePop()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A dab of colour, ringed by the pen when chosen.
class _Dab extends CustomPainter {
  final Color color, ring;
  final bool chosen;
  final int seed;
  const _Dab(this.color, this.ring, this.chosen, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.36;
    canvas.drawCircle(c, r, Paint()..color = color);
    canvas.drawPath(Sketch.circle(c, chosen ? r + 3 : r, seed + 5), Sketch.pen(ring, width: chosen ? 2.6 : 1.1));
  }

  @override
  bool shouldRepaint(_Dab old) => old.color != color || old.ring != ring || old.chosen != chosen;
}
