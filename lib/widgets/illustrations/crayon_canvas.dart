import 'dart:math' as math;
import 'dart:ui' show ClipOp, PictureRecorder;

import 'package:flutter/material.dart';

/// Stands in for the real canvas under an illustration and draws everything
/// by hand: fills are coloured in with a crayon, lines are wobbly ink.
///
/// [hand] picks one of a few slightly different hands, so a looping
/// illustration shimmers like a flip book.
class CrayonCanvas implements Canvas {
  final Canvas _c;
  final Color paper, ink;
  final int hand;
  int _n = 0; // shapes drawn so far, so each has its own wobble

  CrayonCanvas(this._c, {required this.paper, required this.ink, required this.hand});

  /// The same hand on light paper, for a drawing that brings its own.
  CrayonCanvas onLightPaper() => CrayonCanvas(_c, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF22304A), hand: hand);

  /// The canvas itself, for what isn't drawn with a crayon.
  Canvas get plain => _c;

  /// The same hand on another canvas.
  CrayonCanvas on(Canvas other) => CrayonCanvas(other, paper: paper, ink: ink, hand: hand);

  double get _phase => hand * 2.1 + (_n * 1.7) % 6;

  // ---------------------------------------------------------------- shapes

  @override
  void drawPath(Path path, Paint paint) {
    _n++;
    if (paint.shader != null) return; // glows are light, not ink
    if (paint.color.a < 0.02) return;
    paint.style == PaintingStyle.fill ? _colourIn(path, paint.color) : _stroke(path, paint);
  }

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) => drawPath(
      Path()
        ..moveTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy),
      paint);

  @override
  void drawCircle(Offset c, double radius, Paint paint) => drawPath(Path()..addOval(Rect.fromCircle(center: c, radius: radius)), paint);

  @override
  void drawOval(Rect rect, Paint paint) => drawPath(Path()..addOval(rect), paint);

  @override
  void drawRect(Rect rect, Paint paint) => drawPath(Path()..addRect(rect), paint);

  @override
  void drawRRect(RRect rrect, Paint paint) => drawPath(Path()..addRRect(rrect), paint);

  @override
  void drawArc(Rect rect, double startAngle, double sweepAngle, bool useCenter, Paint paint) {
    final path = Path();
    if (useCenter) path.moveTo(rect.center.dx, rect.center.dy);
    path.arcTo(rect, startAngle, sweepAngle, !useCenter);
    if (useCenter) path.close();
    drawPath(path, paint);
  }

  // --------------------------------------------------------------- the hand

  void _colourIn(Path path, Color color) {
    final box = path.getBounds();
    if (box.isEmpty) return;
    final wobbly = _wobble(path, math.min(0.9, box.shortestSide * 0.05));
    if (_isPaper(color) || box.shortestSide < 7) {
      _c.drawPath(wobbly, Paint()..color = color);
      return;
    }
    // A light layer first, then the crayon back and forth over it.
    _c.drawPath(wobbly, Paint()..color = Color.lerp(paper, color, 0.42)!.withValues(alpha: color.a));
    _c.save();
    _c.clipPath(wobbly);
    _c.drawPath(
      _scribble(box),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.3
        ..strokeJoin = StrokeJoin.round,
    );
    _c.restore();
    if (color.a > 0.6) _ribbon(path, Color.lerp(color, ink, 0.55)!, 1.5);
  }

  void _stroke(Path path, Paint paint) {
    final w = paint.strokeWidth;
    if (w < 5) {
      _ribbon(path, paint.color, math.max(w * 1.05, 1.3));
      return;
    }
    // Limbs and sleeves: a broad crayon stroke gone over a few times.
    final wobbly = _wobble(path, 0.6);
    Paint pen(Color c, double width) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = paint.strokeCap
      ..strokeJoin = StrokeJoin.round;
    _c.drawPath(wobbly, pen(Color.lerp(paint.color, ink, 0.5)!, w));
    _c.drawPath(wobbly, pen(Color.lerp(paper, paint.color, 0.5)!.withValues(alpha: paint.color.a), w - 2.2));
    final passes = (w / 3.2).round().clamp(2, 5);
    for (var i = 0; i < passes; i++) {
      final off = ((i + 0.5) / passes - 0.5) * (w - 3);
      _c.drawPath(_wobble(path, 0.5, shift: off, phase: i * 1.9), pen(paint.color, 1.5));
    }
  }

  bool _isPaper(Color c) => (c.r - paper.r).abs() + (c.g - paper.g).abs() + (c.b - paper.b).abs() < 0.12;

  Offset _drift(double d, double phase, double amp) =>
      Offset(math.sin(d * 0.11 + phase) + 0.5 * math.sin(d * 0.31 + phase * 2),
          math.sin(d * 0.13 + phase * 1.6) + 0.5 * math.sin(d * 0.27 + phase)) *
      amp *
      0.7;

  /// [path] followed by an unsteady hand, optionally [shift]ed to one side.
  Path _wobble(Path path, double amp, {double shift = 0, double phase = 0}) {
    final out = Path()..fillType = path.fillType;
    for (final m in path.computeMetrics()) {
      final n = math.max(2, (m.length / 3.5).ceil());
      final pts = <Offset>[];
      for (var i = 0; i <= n; i++) {
        final t = m.getTangentForOffset(m.length * i / n);
        if (t == null) continue;
        // closed shapes must meet where they began
        final d = m.isClosed && i == n ? 0.0 : m.length * i / n;
        pts.add(t.position + _drift(d, _phase + phase, amp) + Offset(-t.vector.dy, t.vector.dx) * shift);
      }
      if (pts.length > 1) out.addPolygon(pts, m.isClosed);
    }
    return out;
  }

  /// Ink that lands heavy and lifts light, running a little past the start of
  /// closed shapes.
  void _ribbon(Path path, Color color, double width) {
    final paint = Paint()..color = color;
    final phase = _phase + 0.8;
    for (final m in path.computeMetrics()) {
      final total = m.length + (m.isClosed ? math.min(5, m.length * 0.06) : 0);
      final n = math.max(2, (total / 2.6).ceil());
      final a = <Offset>[], b = <Offset>[];
      for (var i = 0; i <= n; i++) {
        final d = total * i / n, u = i / n;
        final t = m.getTangentForOffset(d > m.length ? d - m.length : d);
        if (t == null) continue;
        final lift = 1 - 0.5 * math.pow(math.max(0, (u - 0.7) / 0.3), 1.5);
        final w = width * (1.08 + 0.16 * math.sin(d * 0.17 + phase)) * lift / 2;
        final p = t.position + _drift(d, phase, math.min(0.55, m.length * 0.02));
        final nrm = Offset(-t.vector.dy, t.vector.dx) * w;
        a.add(p - nrm);
        b.add(p + nrm);
      }
      if (a.isEmpty) continue;
      _c.drawPath(
        Path()
          ..addPolygon([...a, ...b.reversed], true)
          ..addOval(Rect.fromCircle(center: Offset.lerp(a.first, b.first, 0.5)!, radius: width / 2))
          ..addOval(Rect.fromCircle(center: Offset.lerp(a.last, b.last, 0.5)!, radius: width * 0.28)),
        paint,
      );
    }
  }

  /// One zigzag over [box]; the caller clips it to the shape.
  Path _scribble(Rect box) {
    const gap = 3.1;
    final out = Path();
    final h = box.height, slope = h * 0.75;
    var up = false;
    var i = 0;
    for (var x = box.left - slope - 2 + hand * 0.7; x < box.right + gap; x += gap) {
      i++;
      final j = math.sin(i * 2.3 + _phase) * 0.7;
      final low = Offset(x + j, box.bottom + 1), high = Offset(x + slope + j, box.top - 1);
      final first = up ? high : low, second = up ? low : high;
      i == 1 ? out.moveTo(first.dx, first.dy) : out.lineTo(first.dx, first.dy);
      out.lineTo(second.dx, second.dy);
      up = !up;
    }
    return out;
  }

  // ------------------------------------------------------------ passed on

  @override
  void save() => _c.save();
  @override
  void saveLayer(Rect? bounds, Paint paint) => _c.saveLayer(bounds, paint);
  @override
  void restore() => _c.restore();
  @override
  void translate(double dx, double dy) => _c.translate(dx, dy);
  @override
  void rotate(double radians) => _c.rotate(radians);
  @override
  void scale(double sx, [double? sy]) => _c.scale(sx, sy ?? sx);
  @override
  void clipPath(Path path, {bool doAntiAlias = true}) => _c.clipPath(path, doAntiAlias: doAntiAlias);
  @override
  void clipRect(Rect rect, {ClipOp clipOp = ClipOp.intersect, bool doAntiAlias = true}) =>
      _c.clipRect(rect, clipOp: clipOp, doAntiAlias: doAntiAlias);

  /// Illustrations only use the calls above; add a new one here if needed.
  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnsupportedError('CrayonCanvas: ${invocation.memberName}');
}

/// The same drawings before they are coloured in: a pencil's line on the
/// page's own paper, for what is still to come.
class PencilCanvas extends CrayonCanvas {
  PencilCanvas(super.c, {this.lead = const Color(0xFF6A655E), this.sheet = const Color(0xFFFFFBF0)}) : super(paper: sheet, ink: lead, hand: 0);
  final Color lead, sheet;
  static final nowhere = Canvas(PictureRecorder());

  /// Light and shadow have no place in it.
  @override
  Canvas get plain => nowhere;

  @override
  void drawPath(Path path, Paint paint) {
    _n++;
    if (paint.shader != null || paint.color.a < 0.5) return;
    final box = path.getBounds(), dark = paint.color.computeLuminance() < 0.24;
    if (paint.style == PaintingStyle.fill) {
      if (box.isEmpty) return;
      _c.drawPath(path, Paint()..color = sheet);
      if (dark && box.shortestSide > 4) {
        _c
          ..save()
          ..clipPath(path);
        for (var x = box.left - box.height; x < box.right; x += 2.4) {
          _c.drawLine(Offset(x, box.bottom), Offset(x + box.height, box.top), Paint()
            ..color = lead.withValues(alpha: 0.42)
            ..strokeWidth = 0.8);
        }
        _c.restore();
      }
      return _ribbon(path, lead, box.shortestSide < 6 ? 0.8 : 1.1);
    }
    if (paint.strokeWidth < 3) return _ribbon(path, lead.withValues(alpha: paint.strokeWidth < 1.4 ? 0.7 : 1), 0.9);
    Paint pen(Color c, double w) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = paint.strokeCap;
    _c
      ..drawPath(path, pen(lead, paint.strokeWidth))
      ..drawPath(path, pen(sheet, paint.strokeWidth - 1.8));
  }
}
