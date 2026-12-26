import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../journal/sketch.dart';
import 'motion.dart';
import '../journal/ink_text.dart';

/// The app's small button: a pen-drawn box, inked in when [filled].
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
        child: SketchBorder(
          color: c,
          width: 1.8,
          seed: label.length + 60,
          fill: filled ? c : c.withValues(alpha: 0.1),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: InkText(
            label,
            style: context.text.titleSmall?.copyWith(color: filled ? Colors.white : c, fontWeight: FontWeight.w800, height: 1.25),
          ),
        ),
      ),
    );
  }
}
