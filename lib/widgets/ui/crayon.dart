import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';

/// A patch coloured in by hand, a few strokes back and forth: what sits behind
/// a word that can be tapped. No outline and no corners.
class SwashPainter extends CustomPainter {
  final Color color;
  final int seed;

  /// How far it is coloured, from where reading begins.
  final double done;
  final bool rtl;
  const SwashPainter(this.color, {this.seed = 1, this.done = 1, this.rtl = true});

  @override
  void paint(Canvas canvas, Size size) {
    if (done <= 0 || size.isEmpty) return;
    final rnd = math.Random(seed), rows = math.max(3, (size.height / 11).round()), thick = size.height / rows * 1.5;
    canvas.save();
    if (!rtl) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    // in one layer, so strokes over each other don't get darker
    canvas.saveLayer((Offset.zero & size).inflate(6), Paint()..color = Colors.black.withValues(alpha: color.a));
    final pen = Paint()
      ..color = color.withValues(alpha: 1)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = thick;
    for (var i = 0; i < rows; i++) {
      final y = thick / 2 + (size.height - thick) * i / (rows - 1), end = i == 0 || i == rows - 1;
      final right = size.width - thick / 2 - (end ? 5 : 0) - rnd.nextDouble() * 5, left = thick / 2 + (end ? 6 : 0) + rnd.nextDouble() * 5;
      final to = right + (left - right) * done;
      canvas.drawPath(
          Path()
            ..moveTo(right, y + rnd.nextDouble() * 1.6)
            ..quadraticBezierTo((right + to) / 2, y - 1.5 + rnd.nextDouble() * 3, to, y - rnd.nextDouble() * 1.6),
          pen);
    }
    // the wax of the crayon catching the light
    final wax = Paint()
      ..color = Colors.white.withValues(alpha: 0.13)
      ..strokeWidth = 1.3
      ..strokeCap = StrokeCap.round;
    for (var x = 10 + rnd.nextDouble() * 6; x < size.width * done - 6; x += 7 + rnd.nextDouble() * 5) {
      final from = size.width - x;
      canvas.drawLine(Offset(from, size.height * 0.2), Offset(from - 5, size.height * 0.8), wax);
    }
    canvas
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(SwashPainter old) => old.color != color || old.done != done || old.seed != seed || old.rtl != rtl;
}

/// How far along something is: a pencil line, coloured over with a crayon.
/// With no [value] it goes back and forth.
class CrayonBar extends StatefulWidget {
  final double? value;
  final Color color;
  final double height;
  const CrayonBar({super.key, required this.value, required this.color, this.height = 12});

  @override
  State<CrayonBar> createState() => _CrayonBarState();
}

class _CrayonBarState extends State<CrayonBar> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(CrayonBar old) {
    super.didUpdateWidget(old);
    _run();
  }

  void _run() {
    final go = widget.value == null && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (go == _c.isAnimating) return;
    go ? _c.repeat(reverse: true) : _c.stop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette, rtl = Directionality.of(context) == TextDirection.rtl, value = widget.value?.clamp(0.0, 1.0);
    return Semantics(
      value: value == null ? null : '${(value * 100).round()}%',
      child: SizedBox(
        height: widget.height,
        width: double.infinity,
        child: value == null
            ? AnimatedBuilder(animation: _c, builder: (context, _) => CustomPaint(painter: _BarPainter(_c.value * 0.7, _c.value * 0.7 + 0.3, widget.color, p.border, rtl)))
            : TweenAnimationBuilder<double>(
                tween: Tween(end: value),
                duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : const Duration(milliseconds: 600),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => CustomPaint(painter: _BarPainter(0, v, widget.color, p.border, rtl)),
              ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final double from, to;
  final Color color, pencil;
  final bool rtl;
  const _BarPainter(this.from, this.to, this.color, this.pencil, this.rtl);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    if (rtl) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    final y = s.height * 0.86, line = Path()..moveTo(1, y);
    for (var x = 14.0; x < s.width; x += 14) {
      line.lineTo(x, y + math.sin(x * 0.11) * 0.9);
    }
    canvas.drawPath(
        line,
        Paint()
          ..color = pencil
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round);
    if (to - from > 0.004) {
      final a = s.width * from + 3, b = math.max(a + 3, s.width * to - 3), zig = Path()..moveTo(a, s.height * 0.72);
      var up = true;
      for (var x = a; x < b; x += 3.4) {
        zig.lineTo(math.min(b, x + (up ? 4 : 1)), up ? s.height * (0.16 + 0.06 * math.sin(x)) : s.height * (0.76 + 0.05 * math.cos(x)));
        up = !up;
      }
      canvas.drawPath(
          zig,
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BarPainter old) => old.to != to || old.from != from || old.color != color || old.pencil != pencil;
}

/// A button's shape, cut out by hand: soft corners, no two sides alike.
class HandCut extends OutlinedBorder {
  const HandCut({super.side});

  Path _cut(Rect r) {
    final k = math.min(r.height / 2, 22.0), l = r.left, t = r.top, w = r.right, b = r.bottom, m = r.center;
    return Path()
      ..moveTo(l + k, t + 1.5)
      ..quadraticBezierTo(m.dx, t - 1, w - k * 1.1, t + 0.5)
      ..cubicTo(w - k * 0.3, t + 0.5, w, t + k * 0.4, w - 0.5, m.dy - 1)
      ..cubicTo(w + 0.5, b - k * 0.3, w - k * 0.4, b, w - k * 1.2, b - 0.5)
      ..quadraticBezierTo(m.dx, b + 1.5, l + k * 1.1, b - 1)
      ..cubicTo(l + k * 0.3, b - 0.5, l - 0.5, b - k * 0.35, l + 0.5, m.dy + 1)
      ..cubicTo(l, t + k * 0.35, l + k * 0.3, t + 2, l + k, t + 1.5)
      ..close();
  }

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => _cut(rect.deflate(side.width));

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) => _cut(rect);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style != BorderStyle.none) canvas.drawPath(_cut(rect.deflate(side.width / 2)), side.toPaint());
  }

  @override
  HandCut copyWith({BorderSide? side}) => HandCut(side: side ?? this.side);

  @override
  ShapeBorder scale(double t) => HandCut(side: side.scale(t));
}
