import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_palette.dart';
import 'crayon_canvas.dart';
import 'flipbook.dart';

/// Colors handed to every illustration painter.
class IlloColors {
  final Color ink; // silhouettes / outlines
  final Color accent; // the section's color
  final Color paper; // background holes, highlights
  final Color soft; // light tint of accent
  final bool kid;
  const IlloColors({required this.ink, required this.accent, required this.paper, required this.soft, this.kid = false});

  factory IlloColors.of(BuildContext context, Color accent) {
    final p = context.palette;
    return IlloColors(
      ink: p.isKid ? Color.lerp(p.ink, accent, 0.35)! : p.ink,
      accent: accent,
      paper: p.card,
      soft: accent.withValues(alpha: context.isDark ? 0.25 : 0.16),
      kid: p.isKid,
    );
  }
}

/// Draws one frame of an illustration. [t] loops 0→1, [done] is the
/// celebration amount 0→1 (eased) when the section is completed.
typedef IlloPainterFn = void Function(Canvas canvas, Size size, double t, double done, IlloColors c);

/// A looping, self-animating vector illustration.
///
/// Painters work in a 100×100 box; the widget scales it to [size].
class Illustration extends StatefulWidget {
  final IlloPainterFn painter;
  final Color color;
  final double size;
  final Duration period;
  final bool done;

  /// Moves at every beat of the flip book, for people.
  final bool smooth;

  /// The moment of the loop shown when animations are off.
  final double still;

  const Illustration({
    super.key,
    required this.painter,
    required this.color,
    this.size = 84,
    this.period = const Duration(seconds: 4),
    this.done = false,
    this.smooth = false,
    this.still = 0,
  });

  @override
  State<Illustration> createState() => _IllustrationState();
}

class _IllustrationState extends State<Illustration> with SingleTickerProviderStateMixin, FlipbookState {
  late final AnimationController _done = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
    value: widget.done ? 1 : 0,
  );
  late final _moves = Listenable.merge([page, _done]);

  @override
  void didUpdateWidget(covariant Illustration old) {
    super.didUpdateWidget(old);
    if (widget.done != old.done) {
      widget.done ? _done.forward(from: 0) : _done.reverse();
    }
  }

  @override
  bool get smooth => widget.smooth;

  /// In a small circle a beat moves nothing by as much as a pixel's width.
  @override
  int get stride => smooth && widget.size < 60 ? 2 : 1;

  /// Drawn like a flip book: about ten pictures a second.
  int get _frames => math.max(1, (widget.period.inMicroseconds / (smooth ? Flipbook.beat : Flipbook.page).inMicroseconds).round());

  @override
  void dispose() {
    _done.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final colors = IlloColors.of(context, widget.color);
    return RepaintBoundary(
      child: FlipPaint(
        page: _moves,
        size: Size.square(widget.size),
        painter: () => _IlloPainter(
          widget.painter,
          reduce ? (widget.still * _frames).floor() : page.value % _frames,
          _frames,
          smooth ? 6 : 2,
          Curves.easeOutBack.transform(_done.value).clamp(0.0, 1.2),
          colors,
        ),
      ),
    );
  }
}

class _IlloPainter extends CustomPainter {
  final IlloPainterFn fn;
  final int frame, frames, hold; // frames until the hand changes
  final double done;
  final IlloColors c;
  _IlloPainter(this.fn, this.frame, this.frames, this.hold, this.done, this.c);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    fn(CrayonCanvas(canvas, paper: c.paper, ink: c.ink, hand: (frame ~/ hold) % 3), const Size(100, 100), frame / frames, done, c);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IlloPainter old) => old.frame != frame || old.fn != fn || old.done != done || old.c.accent != c.accent || old.c.ink != c.ink;
}

// ------------------------------------------------------------------ helpers

Paint fillP(Color c) => Paint()..color = c;

Paint strokeP(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// 0→1→0 over one loop.
double pingPong(double t) => 1 - (2 * t - 1).abs();

/// Smooth wave in [-1, 1].
double wave(double t, [double cycles = 1, double phase = 0]) => math.sin((t * cycles + phase) * 2 * math.pi);

double ease(double x) => Curves.easeInOut.transform(x.clamp(0.0, 1.0));

/// Soft radial glow used for "done" celebrations.
void glow(Canvas canvas, Offset c, double r, Color color, double amount) {
  if (amount <= 0) return;
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..shader = RadialGradient(colors: [
        color.withValues(alpha: 0.45 * amount.clamp(0.0, 1.0)),
        color.withValues(alpha: 0),
      ]).createShader(Rect.fromCircle(center: c, radius: r)),
  );
}

/// Small four-point sparkle.
void sparkle(Canvas canvas, Offset c, double r, Color color) {
  if (r <= 0) return;
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r);
  canvas.drawPath(path, fillP(color));
}

/// Sparkles bursting outward when done.
void doneSparkles(Canvas canvas, double done, Color color, {Offset center = const Offset(50, 50), double radius = 44}) {
  if (done <= 0.05) return;
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3 + 0.3;
    final d = radius * (0.7 + 0.3 * done);
    sparkle(canvas, center + Offset(math.cos(a) * d, math.sin(a) * d), 4.5 * done.clamp(0.0, 1.0), color);
  }
}
