import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// A small way in, on a page: one drawing and a few words.
class DoorPill extends StatelessWidget {
  final IlloPainterFn painter;
  final Color color;
  final String label;
  final int seed;
  final VoidCallback onTap;
  const DoorPill({super.key, required this.painter, required this.color, required this.label, required this.onTap, this.seed = 23});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      child: TapScale(
        onTap: onTap,
        child: SketchBorder(
          color: color.withValues(alpha: 0.6),
          seed: seed,
          fill: Color.alphaBlend(color.withValues(alpha: 0.08), p.card),
          padding: const EdgeInsetsDirectional.fromSTEB(8, 5, 16, 5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Illustration(painter: painter, color: color, size: 42, period: const Duration(seconds: 5)),
            const SizedBox(width: 10),
            Flexible(child: Text(label, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.25))),
          ]),
        ),
      ),
    );
  }
}
