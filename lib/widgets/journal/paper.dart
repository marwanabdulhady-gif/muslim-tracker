import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_palette.dart';

enum PaperKind { ruled, dots, grid, plain }

/// Notebook paper: ruled lines (+ red margin), dot grid or squared grid,
/// with a faint fibre texture so it doesn't look flat.
class PaperBackground extends StatelessWidget {
  final PaperKind kind;
  final bool margin;
  final double spacing;
  final Color? color;
  final Widget? child;
  final double topOffset;

  const PaperBackground({
    super.key,
    this.kind = PaperKind.ruled,
    this.margin = true,
    this.spacing = 28,
    this.color,
    this.child,
    this.topOffset = 0,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return CustomPaint(
      painter: _PaperPainter(
        kind: kind,
        paper: color ?? p.paper,
        line: p.ruled,
        marginColor: margin ? p.margin : null,
        spacing: spacing,
        rtl: rtl,
        dark: context.isDark,
        topOffset: topOffset,
      ),
      child: child,
    );
  }
}

class _PaperPainter extends CustomPainter {
  final PaperKind kind;
  final Color paper, line;
  final Color? marginColor;
  final double spacing, topOffset;
  final bool rtl, dark;

  _PaperPainter({
    required this.kind,
    required this.paper,
    required this.line,
    required this.marginColor,
    required this.spacing,
    required this.rtl,
    required this.dark,
    required this.topOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = paper);

    // Fibre texture: deterministic speckles.
    final rnd = math.Random(7);
    final speck = Paint()..color = (dark ? Colors.white : Colors.brown).withValues(alpha: 0.035);
    final n = (size.width * size.height / 900).clamp(0, 2500).toInt();
    for (var i = 0; i < n; i++) {
      canvas.drawCircle(
        Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height),
        rnd.nextDouble() * 1.1,
        speck,
      );
    }

    final lp = Paint()
      ..color = line
      ..strokeWidth = 1;
    switch (kind) {
      case PaperKind.ruled:
        for (double y = topOffset + spacing; y < size.height; y += spacing) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), lp);
        }
        break;
      case PaperKind.dots:
        final dp = Paint()..color = line.withValues(alpha: 0.9);
        for (double y = spacing / 2; y < size.height; y += spacing * 0.7) {
          for (double x = spacing / 2; x < size.width; x += spacing * 0.7) {
            canvas.drawCircle(Offset(x, y), 1.1, dp);
          }
        }
        break;
      case PaperKind.grid:
        final gp = Paint()
          ..color = line.withValues(alpha: 0.55)
          ..strokeWidth = 0.7;
        final s = spacing * 0.7;
        for (double y = 0; y < size.height; y += s) {
          canvas.drawLine(Offset(0, y), Offset(size.width, y), gp);
        }
        for (double x = 0; x < size.width; x += s) {
          canvas.drawLine(Offset(x, 0), Offset(x, size.height), gp);
        }
        break;
      case PaperKind.plain:
        break;
    }

    if (marginColor != null) {
      final x = rtl ? size.width - 34 : 34.0;
      final mp = Paint()
        ..color = marginColor!.withValues(alpha: 0.8)
        ..strokeWidth = 1.2;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), mp);
      canvas.drawLine(Offset(x + (rtl ? -3 : 3), 0), Offset(x + (rtl ? -3 : 3), size.height),
          mp..color = marginColor!.withValues(alpha: 0.35));
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) =>
      old.paper != paper || old.line != line || old.kind != kind || old.rtl != rtl || old.topOffset != topOffset;
}
