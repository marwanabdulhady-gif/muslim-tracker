import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_tokens.dart';

/// A faint tiled eight-point star (Khatam) pattern used behind hero areas.
/// With [animate] the tiles drift very slowly to give the header some life.
class IslamicPattern extends StatefulWidget {
  final Color color;
  final double opacity;
  final double tile;
  final bool animate;

  const IslamicPattern({
    super.key,
    this.color = Colors.white,
    this.opacity = 0.08,
    this.tile = 56,
    this.animate = true,
  });

  @override
  State<IslamicPattern> createState() => _IslamicPatternState();
}

class _IslamicPatternState extends State<IslamicPattern> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 40),
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = AppMotion.reduced(context);
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) => CustomPaint(
            painter: _StarPainter(
              color: widget.color.withValues(alpha: widget.opacity),
              tile: widget.tile,
              shift: reduceMotion ? 0 : _c.value,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _StarPainter extends CustomPainter {
  final Color color;
  final double tile;
  final double shift;

  _StarPainter({required this.color, required this.tile, required this.shift});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;

    final offset = shift * tile;
    final r = tile * 0.36;
    final star = _starPath(r);
    final dot = Paint()..color = color;

    for (double y = -tile; y < size.height + tile; y += tile) {
      for (double x = -tile; x < size.width + tile; x += tile) {
        final c = Offset(x + offset, y + offset * 0.5);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.drawPath(star, paint);
        canvas.drawCircle(Offset.zero, r * 0.28, paint);
        canvas.restore();
        // connecting diamond between stars
        canvas.drawCircle(c + Offset(tile / 2, tile / 2), 1.6, dot);
      }
    }
  }

  Path _starPath(double r) {
    // Two overlapping squares rotated 45° form an 8-point star.
    final path = Path();
    for (final rot in [0.0, math.pi / 4]) {
      for (var i = 0; i < 4; i++) {
        final a = rot + i * math.pi / 2;
        final p = Offset(math.cos(a) * r, math.sin(a) * r);
        if (i == 0) {
          path.moveTo(p.dx, p.dy);
        } else {
          path.lineTo(p.dx, p.dy);
        }
      }
      path.close();
    }
    return path;
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.shift != shift || old.color != color;
}
