import 'package:flutter/material.dart';

import '../../theme/seasonal_palettes.dart';

/// Draws the seasonal ornament behind a hero / banner — all vector, no assets.
/// Read [SeasonalDecor.of(context)] for which one to draw.
class SeasonalOrnamentPainter extends CustomPainter {
  SeasonalOrnamentPainter({
    required this.ornament,
    required this.glow,
    required this.progress,
    this.accent,
  });

  final SeasonalOrnament ornament;
  final Color glow;
  final Color? accent;

  /// 0..1 — e.g. how many prayers are lit, or khatm progress (fills a moon).
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (ornament == SeasonalOrnament.none) return;
    final gold = accent ?? const Color(0xFFE9B949);
    final center = Offset(size.width * 0.82, size.height * 0.28);
    final r = size.shortestSide * 0.16;

    // Soft glow behind the motif.
    final glowPaint = Paint()
      ..color = glow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.drawCircle(center, r * 1.8, glowPaint);

    switch (ornament) {
      case SeasonalOrnament.none:
        break;

      case SeasonalOrnament.crescentStars:
        _crescent(canvas, center, r, gold);
        _stars(canvas, size, gold, count: 7);
        break;

      case SeasonalOrnament.lanterns:
        _lanternRow(canvas, size, gold, lit: progress);
        _stars(canvas, size, gold, count: 5);
        break;

      case SeasonalOrnament.eidFitr:
        _crescent(canvas, center, r, gold);
        _geometricBorder(canvas, size, gold);
        break;

      case SeasonalOrnament.dhulHijjah:
        _geometricBorder(canvas, size, gold);
        if (progress >= 0.9) {
          // Arafah mark — a small filled diamond.
          final p = Paint()..color = gold;
          final c = center;
          final path = Path()
            ..moveTo(c.dx, c.dy - r * 0.5)
            ..lineTo(c.dx + r * 0.4, c.dy)
            ..lineTo(c.dx, c.dy + r * 0.5)
            ..lineTo(c.dx - r * 0.4, c.dy)
            ..close();
          canvas.drawPath(path, p);
        }
        break;

      case SeasonalOrnament.eidAdha:
        _geometricBorder(canvas, size, gold);
        // Tashreeq ticks: three small vertical strokes.
        final paint = Paint()
          ..color = gold
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 3; i++) {
          final x = center.dx - r * 0.6 + i * r * 0.6;
          canvas.drawLine(
            Offset(x, center.dy - r * 0.35),
            Offset(x, center.dy + r * 0.35),
            paint,
          );
        }
        break;
    }
  }

  void _crescent(Canvas canvas, Offset c, double r, Color gold) {
    final paint = Paint()..color = gold;
    canvas.save();
    final bound = Rect.fromCircle(center: c, radius: r * 1.3);
    canvas.clipRect(bound);
    canvas.drawCircle(c, r, paint);
    // Punch the bite out with a clear circle (works on any background).
    canvas.drawCircle(
      Offset(c.dx + r * 0.42, c.dy - r * 0.15),
      r * 0.88,
      Paint()..blendMode = BlendMode.clear,
    );
    canvas.restore();
    // Tiny star beside the crescent.
    canvas.drawCircle(Offset(c.dx + r * 1.1, c.dy - r * 0.5), r * 0.12, paint);
  }

  void _stars(Canvas canvas, Size size, Color gold, {required int count}) {
    final paint = Paint()..color = gold.withValues(alpha: 0.85);
    final rng = _DeterministicStars(count);
    for (var i = 0; i < count; i++) {
      final x = size.width * rng.next();
      final y = size.height * 0.1 + size.height * 0.35 * rng.next();
      final s = 1.5 + 2.5 * rng.next();
      canvas.drawCircle(Offset(x, y), s, paint);
    }
  }

  void _lanternRow(Canvas canvas, Size size, Color gold, {required double lit}) {
    final paint = Paint()
      ..color = gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final fill = Paint()..color = gold.withValues(alpha: 0.35);
    const n = 5;
    final gap = size.width / (n + 1);
    for (var i = 0; i < n; i++) {
      final x = gap * (i + 1);
      final top = size.height * 0.08;
      final bodyH = size.height * 0.22;
      final bodyW = size.width * 0.055;
      // Cord
      canvas.drawLine(Offset(x, 0), Offset(x, top), paint);
      // Lantern body (rounded diamond)
      final rect = Rect.fromCenter(
        center: Offset(x, top + bodyH / 2),
        width: bodyW,
        height: bodyH,
      );
      final path = Path()
        ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(bodyW * 0.35)));
      final isLit = (i + 1) / n <= lit;
      canvas.drawPath(path, isLit ? fill : paint);
      if (isLit) {
        canvas.drawPath(
          path,
          Paint()
            ..color = gold.withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
        );
      }
    }
  }

  void _geometricBorder(Canvas canvas, Size size, Color gold) {
    final paint = Paint()
      ..color = gold.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const step = 18.0;
    for (var x = 0.0; x < size.width; x += step) {
      final path = Path()
        ..moveTo(x, size.height * 0.92)
        ..lineTo(x + step / 2, size.height * 0.88)
        ..lineTo(x + step, size.height * 0.92);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(SeasonalOrnamentPainter old) =>
      old.ornament != ornament ||
      old.glow != glow ||
      old.progress != progress ||
      old.accent != accent;
}

/// Tiny deterministic star placement so repaints don't shimmer.
class _DeterministicStars {
  _DeterministicStars(this.n);
  final int n;
  var _i = 0;
  double next() {
    _i++;
    // Cheap hash → 0..1
    final x = (_i * 2654435769) % 1000;
    return (x / 1000);
  }
}

/// Convenience: a positioned ornament for a hero header.
class SeasonalOrnamentLayer extends StatelessWidget {
  const SeasonalOrnamentLayer({super.key, required this.child, this.progress = 0});

  final Widget child;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final decor = Theme.of(context).extension<SeasonalDecor>();
    if (decor == null || !decor.isSeasonal) return child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: SeasonalOrnamentPainter(
                ornament: decor.ornament,
                glow: decor.glow,
                progress: progress,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
