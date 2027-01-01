import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../journal/ink_text.dart';
import 'crayon.dart';
import 'motion.dart';

/// The app's button: a word written on a patch of crayon. [filled] is the one
/// to tap first, coloured in; the others are only tinted.
class PaperButton extends StatelessWidget {
  final String label;
  final Color? color;
  final bool filled;
  final VoidCallback onTap;
  const PaperButton({super.key, required this.label, required this.onTap, this.color, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.palette.pen;
    return Semantics(
      button: true,
      child: TapScale(
        onTap: onTap,
        child: CustomPaint(
          painter: SwashPainter(filled ? c : c.withValues(alpha: context.isDark ? 0.26 : 0.17), seed: label.length + 60, rtl: Directionality.of(context) == TextDirection.rtl),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: InkText(
              label,
              style: context.text.titleSmall?.copyWith(color: filled ? (c.computeLuminance() > 0.45 ? const Color(0xFF22304A) : Colors.white) : c, fontWeight: FontWeight.w800, height: 1.25),
            ),
          ),
        ),
      ),
    );
  }
}
