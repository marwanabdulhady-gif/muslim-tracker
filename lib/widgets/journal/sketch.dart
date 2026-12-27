import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';

/// Helpers that make shapes look drawn by hand with a pen.
class Sketch {
  /// A line from [a] to [b] with a slight natural wobble.
  static void wobblyLine(Path path, Offset a, Offset b, math.Random rnd,
      {double amp = 1.2, bool moveTo = true}) {
    final len = (b - a).distance;
    final steps = math.max(2, (len / 14).round());
    final normal = Offset(-(b.dy - a.dy), b.dx - a.dx) / (len == 0 ? 1 : len);
    if (moveTo) path.moveTo(a.dx, a.dy);
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final edge = math.sin(t * math.pi); // no wobble at the ends
      final off = normal * ((rnd.nextDouble() - 0.5) * 2 * amp * edge);
      final p = Offset.lerp(a, b, t)! + off;
      path.lineTo(p.dx, p.dy);
    }
  }

  /// A hand-drawn rectangle: one closed pen stroke with soft corners and
  /// sides that bow a little. [amp] is how far the sides may bow.
  static Path rect(Rect r, int seed, {double amp = 1.2}) {
    final rnd = math.Random(seed);
    final c = math.min(9.0, r.shortestSide * 0.26);
    double bow() => (rnd.nextDouble() - 0.5) * 2 * amp;
    double corner() => c * (0.8 + rnd.nextDouble() * 0.4);
    final tl = corner(), tr = corner(), br = corner(), bl = corner();
    final mid = r.center;
    return Path()
      ..moveTo(r.left + tl, r.top)
      ..quadraticBezierTo(mid.dx, r.top + bow(), r.right - tr, r.top)
      ..quadraticBezierTo(r.right, r.top, r.right, r.top + tr)
      ..quadraticBezierTo(r.right + bow(), mid.dy, r.right, r.bottom - br)
      ..quadraticBezierTo(r.right, r.bottom, r.right - br, r.bottom)
      ..quadraticBezierTo(mid.dx, r.bottom + bow(), r.left + bl, r.bottom)
      ..quadraticBezierTo(r.left, r.bottom, r.left, r.bottom - bl)
      ..quadraticBezierTo(r.left + bow(), mid.dy, r.left, r.top + tl)
      ..quadraticBezierTo(r.left, r.top, r.left + tl, r.top)
      ..close();
  }

  /// A slightly irregular circle, open a little at the end like a quick pen loop.
  static Path circle(Offset c, double r, int seed, {double overshoot = 0.12}) {
    final rnd = math.Random(seed);
    final path = Path();
    final start = -math.pi / 2 + (rnd.nextDouble() - 0.5) * 0.4;
    const steps = 48;
    final total = math.pi * 2 * (1 + overshoot);
    final phase = rnd.nextDouble() * math.pi;
    for (var i = 0; i <= steps; i++) {
      final a = start + total * i / steps;
      final rr = r * (1 + 0.035 * math.sin(a * 3 + phase)) + (i / steps) * 1.5;
      final p = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  /// Returns the first [t] fraction of [path] (for "drawing" animations).
  static Path partial(Path path, double t) {
    if (t >= 1) return path;
    final out = Path();
    final metrics = path.computeMetrics().toList();
    final total = metrics.fold<double>(0, (s, m) => s + m.length);
    var remain = total * t.clamp(0.0, 1.0);
    for (final m in metrics) {
      if (remain <= 0) break;
      final len = math.min(remain, m.length);
      out.addPath(m.extractPath(0, len), Offset.zero);
      remain -= len;
    }
    return out;
  }

  /// Draws [path] in ink that lands heavy, thins out and lifts at the end.
  /// Returns where the nib is after the first [t] of it.
  static Offset? ink(Canvas canvas, Path path, Color color, {double width = 2, double t = 1}) {
    final metrics = path.computeMetrics().toList();
    var left = metrics.fold<double>(0, (s, m) => s + m.length) * t.clamp(0.0, 1.0);
    final paint = Paint()..color = color;
    Offset? tip;
    for (final m in metrics) {
      if (left <= 0) break;
      final len = math.min(left, m.length);
      left -= len;
      final n = math.max(2, (len / 2.5).ceil());
      final a = <Offset>[], b = <Offset>[];
      double w(double d) {
        final u = d / m.length;
        final lift = 1 - 0.55 * math.pow(math.max(0, (u - 0.6) / 0.4), 1.5);
        return width * (1.12 - 0.2 * math.min(1, u * 6)) * lift * (1 + 0.1 * math.sin(d * 0.23));
      }

      for (var i = 0; i <= n; i++) {
        final d = len * i / n;
        final p = m.getTangentForOffset(d);
        if (p == null) continue;
        final nrm = Offset(-p.vector.dy, p.vector.dx) * (w(d) / 2);
        a.add(p.position - nrm);
        b.add(p.position + nrm);
        tip = p.position;
      }
      if (a.isEmpty) continue;
      final start = m.getTangentForOffset(0)!.position;
      canvas.drawPath(
        Path()
          ..addPolygon([...a, ...b.reversed], true)
          ..addOval(Rect.fromCircle(center: start, radius: w(0) / 2))
          ..addOval(Rect.fromCircle(center: tip!, radius: w(len) / 2)),
        paint,
      );
    }
    return tip;
  }

  /// The notebook's gold pen, with its nib at [tip].
  static void goldPen(Canvas canvas, Offset tip, Color gold, Color ink, {double scale = 1}) {
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(0.5);
    canvas.scale(scale);
    canvas.drawPath(
      Path()
        ..moveTo(0, 0)
        ..lineTo(-3.4, -9)
        ..lineTo(3.4, -9)
        ..close(),
      Paint()..color = ink,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTRB(-3.4, -36, 3.4, -9), const Radius.circular(2.4)),
      Paint()..color = gold,
    );
    canvas.restore();
  }

  static Paint pen(Color c, {double width = 2}) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
}

/// Under this, notes aren't loose slips: they're written on the page itself.
class OnPage extends InheritedWidget {
  const OnPage({super.key, required super.child});

  static bool of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<OnPage>() != null;

  @override
  bool updateShouldNotify(OnPage old) => false;
}

/// Hand-drawn outline around [child] (boxes, buttons, frames).
class SketchBorder extends StatelessWidget {
  final Widget child;
  final Color color;
  final double width;
  final int seed;
  final Color? fill;
  final EdgeInsetsGeometry padding;

  const SketchBorder({
    super.key,
    required this.child,
    required this.color,
    this.width = 1.6,
    this.seed = 1,
    this.fill,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    // on the open notebook it's a light pencil line on the page itself
    final onPage = OnPage.of(context);
    return CustomPaint(
      painter: onPage ? _SketchRectPainter(color.withValues(alpha: color.a * 0.45), width, seed, fill == null || fill == context.palette.card ? null : fill) : _SketchRectPainter(color, width, seed, fill),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _SketchRectPainter extends CustomPainter {
  final Color color;
  final double width;
  final int seed;
  final Color? fill;
  _SketchRectPainter(this.color, this.width, this.seed, this.fill);

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(2);
    if (fill != null) {
      canvas.drawPath(Sketch.rect(r, seed, amp: 0.8), Paint()..color = fill!);
    }
    canvas.drawPath(Sketch.rect(r, seed), Sketch.pen(color, width: width));
  }

  @override
  bool shouldRepaint(_SketchRectPainter old) => old.color != color || old.fill != fill || old.seed != seed;
}

/// A hand-drawn checkbox whose tick is drawn stroke by stroke when checked.
class SketchCheckbox extends StatelessWidget {
  final bool checked;
  final Color color;
  final Color boxColor;
  final double size;
  final int seed;
  final bool cross; // bullet-journal ✕ instead of ✓

  const SketchCheckbox({
    super.key,
    required this.checked,
    required this.color,
    required this.boxColor,
    this.size = 26,
    this.seed = 3,
    this.cross = false,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: checked ? 1 : 0),
      duration: checked ? const Duration(milliseconds: 520) : AppMotion.fast,
      curve: Curves.easeInOut,
      builder: (context, t, _) => CustomPaint(
        size: Size.square(size),
        painter: _CheckPainter(t, color, boxColor, seed, cross, checked ? context.palette.accent : null, context.palette.ink),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  final double t;
  final Color color, box;
  final int seed;
  final bool cross;
  final Color? gold; // set while a hand is writing the mark
  final Color ink;
  _CheckPainter(this.t, this.color, this.box, this.seed, this.cross, this.gold, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    canvas.drawPath(Sketch.rect(Rect.fromLTWH(3, 4, s - 7, s - 7), seed, amp: 0.7), Sketch.pen(box, width: 1.6));
    if (t <= 0) return;
    final rnd = math.Random(seed + 11);
    final tick = Path();
    if (cross) {
      Sketch.wobblyLine(tick, Offset(s * 0.2, s * 0.22), Offset(s * 0.82, s * 0.8), rnd, amp: 0.8);
      Sketch.wobblyLine(tick, Offset(s * 0.8, s * 0.2), Offset(s * 0.22, s * 0.82), rnd, amp: 0.8);
    } else {
      Sketch.wobblyLine(tick, Offset(s * 0.12, s * 0.5), Offset(s * 0.42, s * 0.8), rnd, amp: 0.6);
      Sketch.wobblyLine(tick, Offset(s * 0.42, s * 0.8), Offset(s * 1.0, s * 0.0), rnd, amp: 0.9, moveTo: false);
    }
    final tip = Sketch.ink(canvas, tick, color, width: s * 0.13, t: t);
    if (gold != null && t < 1 && tip != null) Sketch.goldPen(canvas, tip, gold!, ink);
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.t != t || old.color != color || old.box != box;
}

/// Progress drawn as a pen loop around [child]; animates when [progress] changes.
class SketchRing extends StatelessWidget {
  final double progress;
  final double size;
  final Color color;
  final Color track;
  final double stroke;
  final Widget? child;
  final int seed;

  const SketchRing({
    super.key,
    required this.progress,
    required this.color,
    required this.track,
    this.size = 46,
    this.stroke = 3,
    this.child,
    this.seed = 5,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: progress.clamp(0.0, 1.0)),
      duration: AppMotion.ring,
      curve: AppMotion.emphasized,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(v, color, track, stroke, seed),
          child: Center(child: child),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double v;
  final Color color, track;
  final double stroke;
  final int seed;
  _RingPainter(this.v, this.color, this.track, this.stroke, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - stroke;
    // dashed pencil track
    final trackPath = Sketch.circle(c, r, seed + 1, overshoot: 0);
    for (final m in trackPath.computeMetrics()) {
      for (double d = 0; d < m.length; d += 6) {
        canvas.drawPath(m.extractPath(d, d + 3), Sketch.pen(track, width: stroke * 0.55));
      }
    }
    if (v > 0) {
      final path = Sketch.circle(c, r, seed, overshoot: 0.08);
      canvas.drawPath(Sketch.partial(path, v / 1.08 * (v >= 1 ? 1.08 : 1)), Sketch.pen(color, width: stroke));
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v || old.color != color;
}

/// Wavy hand-drawn underline that draws itself in.
class Squiggle extends StatelessWidget {
  final Color color;
  final double width;
  final double height;
  final int seed;

  const Squiggle({super.key, required this.color, this.width = 80, this.height = 8, this.seed = 2});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, t, _) => CustomPaint(
        size: Size(width, height),
        painter: _SquigglePainter(t, color, seed),
      ),
    );
  }
}

class _SquigglePainter extends CustomPainter {
  final double t;
  final Color color;
  final int seed;
  _SquigglePainter(this.t, this.color, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    final path = Path()..moveTo(0, size.height / 2);
    final waves = (size.width / 14).round();
    for (var i = 0; i < waves; i++) {
      final x0 = size.width * i / waves;
      final x1 = size.width * (i + 0.5) / waves;
      final x2 = size.width * (i + 1) / waves;
      final up = i.isEven ? 0.0 : size.height;
      path.quadraticBezierTo(x1, up + (rnd.nextDouble() - 0.5), x2, size.height / 2);
      if (x0 < 0) break;
    }
    canvas.drawPath(Sketch.partial(path, t), Sketch.pen(color, width: 2.2));
  }

  @override
  bool shouldRepaint(_SquigglePainter old) => old.t != t || old.color != color;
}

/// Translucent highlighter stroke behind text.
class Highlight extends StatelessWidget {
  final Widget child;
  final Color color;
  final bool on;
  const Highlight({super.key, required this.child, required this.color, this.on = true});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: on ? 1 : 0),
      duration: AppMotion.slow,
      curve: AppMotion.emphasized,
      builder: (context, t, c) => CustomPaint(
        painter: _HighlightPainter(t, color, Directionality.of(context) == TextDirection.rtl),
        child: c,
      ),
      child: child,
    );
  }
}

class _HighlightPainter extends CustomPainter {
  final double t;
  final Color color;
  final bool rtl;
  _HighlightPainter(this.t, this.color, this.rtl);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final w = size.width * t;
    final top = size.height * 0.45;
    final rect = rtl
        ? Rect.fromLTRB(size.width - w - 3, top, size.width + 3, size.height * 0.95)
        : Rect.fromLTRB(-3, top, w + 3, size.height * 0.95);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_HighlightPainter old) => old.t != t || old.color != color;
}

/// Pen-drawn strike-through that animates across text when [on].
class StrikeThrough extends StatelessWidget {
  final Widget child;
  final Color color;
  final bool on;
  const StrikeThrough({super.key, required this.child, required this.color, required this.on});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: on ? 1 : 0),
      duration: AppMotion.medium,
      builder: (context, t, c) => CustomPaint(
        foregroundPainter: _StrikePainter(t, color, Directionality.of(context) == TextDirection.rtl),
        child: c,
      ),
      child: child,
    );
  }
}

class _StrikePainter extends CustomPainter {
  final double t;
  final Color color;
  final bool rtl;
  _StrikePainter(this.t, this.color, this.rtl);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0) return;
    final y = size.height * 0.55;
    final rnd = math.Random(9);
    final path = Path();
    final a = Offset(rtl ? size.width : 0, y + 1);
    final b = Offset(rtl ? 0 : size.width, y - 1);
    Sketch.wobblyLine(path, a, b, rnd, amp: 1.0);
    Sketch.ink(canvas, path, color, width: 2.1, t: t);
  }

  @override
  bool shouldRepaint(_StrikePainter old) => old.t != t;
}

