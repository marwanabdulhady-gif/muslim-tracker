import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Last-resort ink for a hand-drawn icon when neither the caller, the ambient
/// [IconTheme] nor the palette offers one. This is a *generic* pen colour for
/// any surface, deliberately not [NoteInk.onPaper] — an icon drawn on the page
/// and an icon written on a paper note are not the same thing, and borrowing
/// the note's ink for both is how the app ended up with eight different darks.
const doodleFallbackInk = Color(0xFF2B2B2B);

/// The journal pen shared by [Doodle] icons and hand-drawn emoji glyphs.
/// Extracted from doodle_icons.dart (2026-12-25 perf/decomposition round)
/// so neither file has to carry the other; drawing code is unchanged.
/// Draws in a 24×24 box, like Material icons.
class DoodlePen {
  final Canvas canvas;
  final Color color;
  final math.Random rnd;
  final double stroke;
  DoodlePen(this.canvas, this.color, this.rnd, this.stroke);

  Paint get _line => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint get _fill => Paint()..color = color;

  double _j([double a = 0.35]) => (rnd.nextDouble() - 0.5) * 2 * a;

  /// A slightly wobbly polyline through [pts].
  void line(List<Offset> pts, {bool close = false}) {
    final p = Path()..moveTo(pts.first.dx + _j(), pts.first.dy + _j());
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mid = Offset.lerp(a, b, 0.5)! + Offset(_j(0.45), _j(0.45));
      p.quadraticBezierTo(mid.dx, mid.dy, b.dx + _j(), b.dy + _j());
    }
    if (close) p.close();
    canvas.drawPath(p, _line);
  }

  /// A hand-drawn loop that overshoots a little.
  void circle(Offset c, double r, {bool fill = false, double from = -1.4, double sweep = 6.6}) {
    final p = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final a = from + sweep * i / steps;
      final rr = r * (1 + 0.04 * math.sin(a * 3)) + _j(0.15);
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    if (fill) canvas.drawPath(p, _fill);
    canvas.drawPath(p, _line);
  }

  void path(Path p, {bool fill = false}) {
    if (fill) canvas.drawPath(p, _fill);
    canvas.drawPath(p, _line);
  }

  /// Pencil shading lines inside a shape (for "filled" icons).
  void hatch(Path clip, {double gap = 2.6}) {
    canvas.save();
    canvas.clipPath(clip);
    final p = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = stroke * 0.7
      ..strokeCap = StrokeCap.round;
    for (double x = -24; x < 48; x += gap) {
      canvas.drawLine(Offset(x, 26), Offset(x + 24, 2), p);
    }
    canvas.restore();
  }

  void dot(Offset c, double r) => canvas.drawCircle(c, r, _fill);
}

/// Shared 24x24 shape paths used by both icon and emoji glyphs.
Path doodleDropPath() => Path()
  ..moveTo(12, 3)
  ..cubicTo(15.5, 8, 18.5, 11.5, 18.5, 15)
  ..cubicTo(18.5, 18.8, 15.5, 21, 12, 21)
  ..cubicTo(8.5, 21, 5.5, 18.8, 5.5, 15)
  ..cubicTo(5.5, 11.5, 8.5, 8, 12, 3)
  ..close();

Path doodleStarPath() {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final r = i.isEven ? 9.5 : 4.2;
    final pt = Offset(12 + math.cos(a) * r, 12.6 + math.sin(a) * r);
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}
