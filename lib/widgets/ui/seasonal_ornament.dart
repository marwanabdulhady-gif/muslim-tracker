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
    this.isArafah = false,
    this.tashreeqDay = false,
    this.intensity = 0.5,
    this.oddNight = false,
  });

  final SeasonalOrnament ornament;
  final Color glow;
  final Color? accent;
  final bool isArafah;
  final bool tashreeqDay;

  /// 0..1 — e.g. how much of today's plan is done (lights up lanterns).
  final double progress;

  /// 0..1 — day-of-season ramp (more stars / brighter glow as the month deepens).
  final double intensity;

  /// Odd night of the last ten — extra glow around the motif.
  final bool oddNight;

  @override
  void paint(Canvas canvas, Size size) {
    if (ornament == SeasonalOrnament.none) return;
    final gold = accent ?? const Color(0xFFE9B949);
    final center = Offset(size.width * 0.82, size.height * 0.48);
    final r = (size.shortestSide * 0.24).clamp(10.0, 28.0);

    // Soft glow behind the motif — grows with the season (and on odd nights).
    final glowBoost = oddNight ? 1.35 : 1.0;
    final glowAlpha = ((0.55 + intensity * 0.45) * glowBoost).clamp(0.0, 1.0).toDouble();
    final glowSigma = (10 + intensity * 10 + (oddNight ? 4.0 : 0.0)).toDouble();
    final glowPaint = Paint()
      ..color = glow.withValues(alpha: glowAlpha)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, glowSigma);
    canvas.drawCircle(center, r * (1.4 + intensity * 0.6), glowPaint);

    // More stars as the season deepens.
    final extraStars = (intensity * 6).round() + (oddNight ? 2 : 0);

    switch (ornament) {
      case SeasonalOrnament.none:
        break;

      case SeasonalOrnament.crescentStars:
        _crescent(canvas, center, r, gold);
        _stars(canvas, size, gold, count: 7 + extraStars);
        break;

      case SeasonalOrnament.lanterns:
        _lanternRow(canvas, size, gold, lit: (progress + intensity * 0.25).clamp(0.0, 1.0).toDouble());
        _stars(canvas, size, gold, count: 5 + extraStars);
        break;

      case SeasonalOrnament.eidFitr:
        _crescent(canvas, center, r, gold);
        _geometricBorder(canvas, size, gold);
        break;

      case SeasonalOrnament.dhulHijjah:
        _geometricBorder(canvas, size, gold);
        if (isArafah) {
          // Arafah mark — a small glowing diamond.
          final p = Paint()..color = gold;
          final path = Path()
            ..moveTo(center.dx, center.dy - r * 0.55)
            ..lineTo(center.dx + r * 0.45, center.dy)
            ..lineTo(center.dx, center.dy + r * 0.55)
            ..lineTo(center.dx - r * 0.45, center.dy)
            ..close();
          canvas.drawPath(path, p);
        }
        break;

      case SeasonalOrnament.eidAdha:
        _geometricBorder(canvas, size, gold);
        if (tashreeqDay) {
          // Tashreeq ticks: three small vertical strokes (11–13 Dhul-Hijjah).
          final paint = Paint()
            ..color = gold
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round;
          for (var i = 0; i < 3; i++) {
            final x = center.dx - r * 0.55 + i * r * 0.55;
            canvas.drawLine(
              Offset(x, center.dy - r * 0.35),
              Offset(x, center.dy + r * 0.35),
              paint,
            );
          }
        }
        break;

      case SeasonalOrnament.muharram:
        // New Hijri year: crescent + a small four-point spark.
        _crescent(canvas, center, r, gold);
        _stars(canvas, size, gold, count: 4);
        break;

      case SeasonalOrnament.israMiraj:
        // Night sky: stars + a thin ascending arc (the mi‘raj path).
        _stars(canvas, size, gold, count: 9);
        final arc = Paint()
          ..color = gold.withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round;
        final path = Path()
          ..moveTo(center.dx - r * 1.1, center.dy + r * 0.5)
          ..quadraticBezierTo(center.dx, center.dy - r * 1.2, center.dx + r * 1.1, center.dy + r * 0.5);
        canvas.drawPath(path, arc);
        break;
    }
  }

  /// Crisp crescent carved with PathOperation.difference — avoids BlendMode.clear
  /// punching a black hole through the background without a saveLayer.
  void _crescent(Canvas canvas, Offset c, double r, Color gold) {
    final outer = Path()..addOval(Rect.fromCircle(center: c, radius: r));
    final inner = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(c.dx + r * 0.42, c.dy - r * 0.14),
          radius: r * 0.86,
        ),
      );
    final crescent = Path.combine(PathOperation.difference, outer, inner);
    final paint = Paint()..color = gold;
    canvas.drawPath(crescent, paint);
    // Tiny star beside the crescent.
    canvas.drawCircle(Offset(c.dx + r * 1.05, c.dy - r * 0.45), r * 0.13, paint);
  }

  void _stars(Canvas canvas, Size size, Color gold, {required int count}) {
    final paint = Paint()..color = gold.withValues(alpha: 0.8);
    final rng = _DeterministicStars();
    for (var i = 0; i < count; i++) {
      final x = size.width * (0.06 + 0.88 * rng.next());
      final y = size.height * (0.14 + 0.62 * rng.next());
      final s = 1.2 + 2.0 * rng.next();
      canvas.drawCircle(Offset(x, y), s, paint);
    }
  }

  void _lanternRow(Canvas canvas, Size size, Color gold, {required double lit}) {
    final stroke = Paint()
      ..color = gold.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    final fill = Paint()..color = gold.withValues(alpha: 0.72);
    const n = 5;
    final gap = size.width / (n + 1);
    final clampedLit = lit.clamp(0.0, 1.0);
    for (var i = 0; i < n; i++) {
      final x = gap * (i + 1);
      final top = size.height * 0.18;
      final bodyH = (size.height * 0.36).clamp(10.0, 26.0);
      final bodyW = (bodyH * 0.56).clamp(7.0, 15.0);
      // Cord
      canvas.drawLine(Offset(x, 0), Offset(x, top), stroke);
      // Lantern body
      final rect = Rect.fromCenter(
        center: Offset(x, top + bodyH / 2),
        width: bodyW,
        height: bodyH,
      );
      final path = Path()
        ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(bodyW * 0.38)));
      final isLit = (i + 1) / n <= clampedLit;
      if (isLit) {
        canvas.drawPath(
          path,
          Paint()
            ..color = gold.withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawPath(path, fill);
      } else {
        canvas.drawPath(path, stroke);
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
        ..lineTo(x + step / 2, size.height * 0.80)
        ..lineTo(x + step, size.height * 0.92);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(SeasonalOrnamentPainter old) =>
      old.ornament != ornament ||
      old.glow != glow ||
      old.progress != progress ||
      old.accent != accent ||
      old.isArafah != isArafah ||
      old.tashreeqDay != tashreeqDay ||
      old.intensity != intensity ||
      old.oddNight != oddNight;
}

/// Tiny deterministic star placement so repaints don't shimmer.
class _DeterministicStars {
  var _i = 0;
  double next() {
    _i++;
    return ((_i * 2654435769) % 1000) / 1000;
  }
}

/// Convenience: a positioned, repaint-isolated ornament overlay for a hero header.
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
            child: RepaintBoundary(
              child: CustomPaint(
                painter: SeasonalOrnamentPainter(
                  ornament: decor.ornament,
                  glow: decor.glow,
                  accent: decor.accent,
                  progress: progress,
                  isArafah: decor.isArafah,
                  tashreeqDay: decor.tashreeqDay,
                  intensity: decor.intensity,
                  oddNight: decor.oddNight,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Compact 10-night star tracker for the last ten nights of Ramadan (21–30).
/// Odd nights (21, 23, 25, 27, 29) render slightly larger to highlight them.
class TenNightsStars extends StatelessWidget {
  const TenNightsStars({super.key, required this.currentNight, required this.accent});

  /// Current night number (21–30), or 0 when pinned without a calendar day.
  final int currentNight;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var night = 21; night <= 30; night++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1.5),
            child: Icon(
              night <= currentNight ? Icons.star_rounded : Icons.star_outline_rounded,
              size: night.isOdd ? 16 : 12,
              color: night <= currentNight
                  ? accent
                  : accent.withValues(alpha: night.isOdd ? 0.55 : 0.35),
              semanticLabel: '$night',
            ),
          ),
      ],
    );
  }
}
