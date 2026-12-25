import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

/// A glass with an animated wave whose level follows [level] (0..1).
class WaterGlass extends StatefulWidget {
  final double level;
  final Color color;
  final double width;
  final double height;

  const WaterGlass({
    super.key,
    required this.level,
    this.color = CategoryColors.water,
    this.width = 76,
    this.height = 104,
  });

  @override
  State<WaterGlass> createState() => _WaterGlassState();
}

class _WaterGlassState extends State<WaterGlass> with SingleTickerProviderStateMixin {
  late final AnimationController _wave = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..repeat();

  @override
  void dispose() {
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.level.clamp(0.0, 1.0)),
      duration: AppMotion.slow,
      curve: AppMotion.emphasized,
      builder: (context, level, _) => AnimatedBuilder(
        animation: _wave,
        // The water surface ripples forever, which is lovely and is also
        // continuous movement with no way to stop it. Held still when the
        // system has been asked for less motion.
        builder: (context, _) => CustomPaint(
          size: Size(widget.width, widget.height),
          painter: _GlassPainter(level, AppMotion.reduced(context) ? 0.0 : _wave.value, widget.color),
        ),
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  final double level;
  final double phase;
  final Color color;

  _GlassPainter(this.level, this.phase, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Tapered glass outline
    final glass = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w * 0.86, h)
      ..lineTo(w * 0.14, h)
      ..close();

    canvas.save();
    canvas.clipPath(glass);
    canvas.drawPath(glass, Paint()..color = color.withValues(alpha: 0.08));

    if (level > 0) {
      final top = h * (1 - level);
      for (var layer = 0; layer < 2; layer++) {
        final amp = 4.0 - layer * 1.5;
        final shift = phase * 2 * math.pi + layer * math.pi;
        final path = Path()..moveTo(0, h);
        for (double x = 0; x <= w; x += 2) {
          path.lineTo(x, top + math.sin(x / w * 2 * math.pi + shift) * amp);
        }
        path
          ..lineTo(w, h)
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: layer == 0 ? 0.55 : 0.85),
                Color.lerp(color, Colors.blue.shade900, 0.35)!.withValues(alpha: layer == 0 ? 0.6 : 0.95),
              ],
            ).createShader(Offset.zero & size),
        );
      }
      // bubbles
      final bubble = Paint()..color = Colors.white.withValues(alpha: 0.5);
      for (var i = 0; i < 4; i++) {
        final bx = w * (0.25 + i * 0.17);
        final by = h - ((phase + i * 0.27) % 1) * (h - top);
        if (by > top + 6) canvas.drawCircle(Offset(bx, by), 1.5 + i % 2, bubble);
      }
    }
    canvas.restore();

    canvas.drawPath(
      glass,
      Paint()
        ..color = color.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeJoin = StrokeJoin.round,
    );
    // shine
    canvas.drawLine(
      Offset(w * 0.2, h * 0.12),
      Offset(w * 0.26, h * 0.7),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_GlassPainter old) => old.level != level || old.phase != phase;
}
