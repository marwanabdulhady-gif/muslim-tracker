import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ui/paper_motion.dart';
import 'decor.dart';
import 'sketch.dart';

/// Leather cover band with stitching along the top of every page.
class CoverStrip extends StatelessWidget {
  const CoverStrip({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      height: MediaQuery.paddingOf(context).top + 30,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: p.heroGradient),
        boxShadow: [BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(0, 3))],
      ),
      child: CustomPaint(painter: _StitchPainter(Colors.white.withValues(alpha: 0.45))),
    );
  }
}

class _StitchPainter extends CustomPainter {
  final Color color;
  _StitchPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Sketch.pen(color, width: 1.3);
    final y = size.height - 8;
    for (double x = 6; x < size.width; x += 12) {
      canvas.drawLine(Offset(x, y), Offset(x + 6, y), paint);
    }
  }

  @override
  bool shouldRepaint(_StitchPainter old) => old.color != color;
}

/// The ribbon hanging from the cover, sliding in as the page opens.
class PageRibbon extends StatelessWidget {
  final Color? color;
  const PageRibbon({super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return RibbonBookmark(color: color ?? context.palette.margin, height: 96)
        .animate()
        .slideY(begin: -1, end: 0, duration: 600.ms, curve: Curves.easeOutBack);
  }
}

/// The top of a journal page: cover band, ribbon, and a handwritten title.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// The coach and the hour outside, under the cover.
  final Widget? scene;
  const PageHeader({super.key, required this.title, this.subtitle, this.scene});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const CoverStrip(),
            if (scene != null) scene!,
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 16, AppSpace.page + 40, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWrite(child: Text(title, style: context.text.displaySmall?.copyWith(color: p.ink))),
                  Squiggle(color: p.margin, width: 120),
                  if (subtitle != null) Text(subtitle!, style: context.text.titleMedium?.copyWith(color: p.muted)),
                ],
              ),
            ),
          ],
        ),
        const PositionedDirectional(top: 0, end: 26, child: PageRibbon()),
      ],
    );
  }
}
