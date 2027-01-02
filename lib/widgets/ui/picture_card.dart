import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../journal/sketch.dart';
import 'motion.dart';
import 'paper_button.dart';

/// Cards two by two, each pair as tall as the taller one.
class PicturePairs extends StatelessWidget {
  final List<Widget> cards;
  const PicturePairs(this.cards, {super.key});

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < cards.length; i += 2)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Expanded(child: cards[i]),
                const SizedBox(width: 12),
                Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox()),
              ]),
            ),
          ),
      ]);
}

/// One coloured card: a drawing, its name, and a tick once it's done.
class PictureCard extends StatelessWidget {
  final (IlloPainterFn, Color) look;
  final int seed;
  final String label;
  final String? line, button;
  final bool on, due;
  final double size;
  final VoidCallback? onTap;
  const PictureCard({super.key, required this.look, required this.label, this.on = false, required this.onTap, this.seed = 0, this.line, this.button, this.due = false, this.size = 96});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (painter, color) = look;
    final card = SketchBorder(
      color: on || due ? color : color.withValues(alpha: 0.45),
      width: on || due ? 2.4 : 1.6,
      seed: label.length + seed,
      fill: color.withValues(alpha: on ? 0.32 : 0.14),
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      child: Stack(children: [
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Illustration(painter: painter, color: color, size: size, done: on, still: 0.3),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.25)),
            if (line != null) const SizedBox(height: 4),
            if (line != null) Text(line!, textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.35)),
            if (button != null) ...[const SizedBox(height: 8), ExcludeSemantics(child: PaperButton(label: button!, color: Color.lerp(color, const Color(0xFF1F2A44), 0.3), filled: due, onTap: onTap ?? () {}))],
          ]),
        ),
        if (on) PositionedDirectional(top: 0, end: 2, child: SketchCheckbox(checked: true, color: color, boxColor: color, size: 26)),
      ]),
    );
    return Semantics(
      button: onTap != null,
      checked: on,
      label: [label, if (line != null) line!].join('، '),
      excludeSemantics: true,
      onTap: onTap,
      child: onTap == null ? card : TapScale(onTap: onTap!, child: card),
    );
  }
}
