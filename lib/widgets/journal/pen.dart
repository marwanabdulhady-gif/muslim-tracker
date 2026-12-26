import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A pen that remembers what it drew, so a drawing can be shown finished,
/// written stroke by stroke, or redrawn with a slightly different hand.
///
/// Coordinates are a 24×24 box, like Material icons.
class Pen {
  final double stroke;
  final math.Random _rnd;
  final List<_Mark> _marks = [];

  Pen({required int seed, required this.stroke}) : _rnd = math.Random(seed);

  double _j([double a = 0.4]) => (_rnd.nextDouble() - 0.5) * 2 * a;

  /// A slightly wobbly polyline through [pts].
  void line(List<Offset> pts, {bool close = false}) {
    final p = Path()..moveTo(pts.first.dx + _j(), pts.first.dy + _j());
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mid = Offset.lerp(a, b, 0.5)! + Offset(_j(0.5), _j(0.5));
      p.quadraticBezierTo(mid.dx, mid.dy, b.dx + _j(), b.dy + _j());
    }
    if (close) p.close();
    path(p);
  }

  /// A hand-drawn loop that overshoots a little.
  void circle(Offset c, double r, {bool fill = false, double from = -1.4, double sweep = 6.75}) {
    final p = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final a = from + sweep * i / steps;
      final rr = r * (1 + 0.04 * math.sin(a * 3)) + (i / steps - 0.5) * r * 0.08;
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    path(p, fill: fill);
  }

  void path(Path p, {bool fill = false}) {
    if (fill) _marks.add(_Fill(p, null));
    for (final s in _trace(p)) {
      _marks.add(s);
    }
  }

  /// Covers what is behind [p], such as the sun behind a cloud.
  void cover(Path p, Color color) => _marks.add(_Fill(p, color));

  void dot(Offset c, double r) => _marks.add(_Fill(Path()..addOval(Rect.fromCenter(center: c, width: r * 2.1, height: r * 1.9)), null));

  /// Pencil shading inside a shape, for "filled" icons.
  void hatch(Path shape, {double gap = 2.6}) => _marks.add(_Crayon(_scribble(shape, gap), null, stroke * 0.6, null));

  /// Colours [shape] in with a crayon, a little past the lines.
  void colour(Path shape, Color color) => _marks.add(_Crayon(_scribble(shape.shift(const Offset(0.4, 0.5)), 1.75), color, 1.5, shape));

  // ---------------------------------------------------------------- strokes

  /// Follows [p] the way a hand does: it lifts at sharp corners, drifts off
  /// the exact line and presses unevenly.
  Iterable<_Stroke> _trace(Path p) sync* {
    const step = 0.8;
    for (final m in p.computeMetrics()) {
      final fx = _rnd.nextDouble() * 6, fy = _rnd.nextDouble() * 6;
      final drift = math.min(0.34, m.length * 0.03);
      Offset at(double d) {
        final o = m.getTangentForOffset(d.clamp(0, m.length))?.position ?? Offset.zero;
        return o +
            Offset(math.sin(d * 0.42 + fx) + 0.45 * math.sin(d * 1.15 + fy), math.sin(d * 0.47 + fy) + 0.45 * math.sin(d * 1.05 + fx)) *
                drift;
      }

      final cuts = <double>[0];
      final n = math.max(2, (m.length / step).ceil());
      for (var i = 1; i < n; i++) {
        final d = m.length * i / n;
        final a = m.getTangentForOffset(math.max(0, d - step * 0.6))?.vector;
        final b = m.getTangentForOffset(math.min(m.length, d + step * 0.6))?.vector;
        if (a == null || b == null) continue;
        final turn = math.acos((a.dx * b.dx + a.dy * b.dy).clamp(-1.0, 1.0));
        if (turn > 0.95 && d - cuts.last > 1.8 && m.length - d > 1.8) cuts.add(d);
      }
      cuts.add(m.length);

      for (var c = 0; c + 1 < cuts.length; c++) {
        final from = cuts[c], to = cuts[c + 1];
        final len = to - from;
        final k = math.max(2, (len / step).ceil());
        final pts = [for (var i = 0; i <= k; i++) at(from + len * i / k)];
        if (cuts.length == 2 && m.isClosed && len > 8) {
          // one loop: run past where it began
          for (var i = 1; i <= 3; i++) {
            pts.add(at(step * i) + Offset(0.12, -0.14) * i.toDouble());
          }
        } else if (len > 4) {
          // a corner: the pen overshoots a touch before it lifts
          final e = pts.last - pts[pts.length - 2];
          if (e.distance > 0) pts.add(pts.last + e / e.distance * 0.45);
        }
        yield _Stroke(pts, _pressure(pts.length, len));
      }
    }
  }

  List<double> _pressure(int n, double len) {
    final phase = _rnd.nextDouble() * 6;
    final light = len < 3;
    return [
      for (var i = 0; i < n; i++)
        () {
          final u = i / (n - 1);
          final land = 1.12 - 0.2 * math.min(1, u * 5);
          final lift = light ? 1.0 : 1 - 0.5 * math.pow(math.max(0, (u - 0.62) / 0.38), 1.6);
          return stroke * land * lift * (1 + 0.13 * math.sin(u * 7 + phase));
        }(),
    ];
  }

  /// One back-and-forth crayon line that covers [shape].
  Path _scribble(Path shape, double gap) {
    final box = shape.getBounds();
    final angle = -0.95 + _j(0.12);
    final d = Offset(math.cos(angle), math.sin(angle)), n = Offset(-d.dy, d.dx);
    final reach = box.longestSide * 0.75;
    final out = Path();
    var first = true, flip = false;
    for (var o = -reach; o <= reach; o += gap * (0.85 + _rnd.nextDouble() * 0.3)) {
      double? a, b;
      for (var s = -reach; s <= reach; s += 0.6) {
        if (!shape.contains(box.center + n * o + d * s)) continue;
        a ??= s;
        b = s;
      }
      if (a == null || b == null) continue;
      var p = box.center + n * o + d * (a + _j(0.5)), q = box.center + n * (o + gap * 0.4) + d * (b + _j(0.5));
      if (flip) (p, q) = (q, p);
      flip = !flip;
      if (first) {
        out.moveTo(p.dx, p.dy);
        first = false;
      } else {
        out.lineTo(p.dx, p.dy);
      }
      final bow = Offset.lerp(p, q, 0.5)! + n * _j(0.35);
      out.quadraticBezierTo(bow.dx, bow.dy, q.dx, q.dy);
    }
    return out;
  }

  PenDrawing finish() => PenDrawing._(List.unmodifiable(_marks));
}

sealed class _Mark {}

class _Fill extends _Mark {
  final Path path;
  final Color? color; // null: the pen's ink
  _Fill(this.path, this.color);
}

class _Crayon extends _Mark {
  final Path line;
  final Color? color;
  final double width;
  final Path? shape; // lightly tinted under the crayon
  _Crayon(this.line, this.color, this.width, this.shape);
}

class _Stroke extends _Mark {
  final List<Offset> pts;
  final List<double> widths;
  _Stroke(this.pts, this.widths);

  late final Path whole = ribbon(pts.length);

  /// The inked shape of the first [n] points.
  Path ribbon(int n) {
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i < n; i++) {
      final a = pts[math.max(0, i - 1)], b = pts[math.min(n - 1, i + 1)];
      final v = b - a;
      final l = v.distance;
      final nrm = l == 0 ? const Offset(0, 1) : Offset(-v.dy, v.dx) / l;
      left.add(pts[i] - nrm * (widths[i] / 2));
      right.add(pts[i] + nrm * (widths[i] / 2));
    }
    return Path()
      ..addPolygon([...left, ...right.reversed], true)
      ..addOval(Rect.fromCircle(center: pts.first, radius: widths.first / 2))
      ..addOval(Rect.fromCircle(center: pts[n - 1], radius: widths[n - 1] / 2));
  }
}

/// A finished drawing. Cheap to paint again and again.
class PenDrawing {
  final List<_Mark> _marks;
  PenDrawing._(this._marks);

  late final int _points = _marks.whereType<_Stroke>().fold(0, (s, m) => s + m.pts.length);

  /// Paints the drawing. [t] is how much of it is drawn (outline first, then
  /// the colour), [colour] how much of the crayon colouring is done.
  void paint(Canvas canvas, Color ink, {double t = 1, double colour = 1}) {
    final outline = (t / 0.7).clamp(0.0, 1.0);
    final fill = ((t - 0.45) / 0.55).clamp(0.0, 1.0) * colour;
    var left = (_points * outline).round();
    final inkPaint = Paint()..color = ink;
    for (final m in _marks) {
      switch (m) {
        case _Fill(:final path, :final color):
          if (t < 0.6) continue;
          canvas.drawPath(path, Paint()..color = color ?? ink);
        case _Crayon(:final line, :final color, :final width, :final shape):
          final amount = color == null ? ((t - 0.45) / 0.55).clamp(0.0, 1.0) : fill;
          if (amount <= 0) continue;
          if (shape != null) canvas.drawPath(shape, Paint()..color = color!.withValues(alpha: 0.2 * amount));
          canvas.drawPath(
            _part(line, amount),
            Paint()
              ..color = color?.withValues(alpha: 0.72) ?? ink.withValues(alpha: ink.a * 0.85)
              ..style = PaintingStyle.stroke
              ..strokeWidth = width
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round,
          );
        case _Stroke():
          if (left <= 1) continue;
          canvas.drawPath(left >= m.pts.length ? m.whole : m.ribbon(left), inkPaint);
          left -= m.pts.length;
      }
    }
  }

  static Path _part(Path line, double t) {
    if (t >= 1) return line;
    final out = Path();
    for (final m in line.computeMetrics()) {
      out.addPath(m.extractPath(0, m.length * t), Offset.zero);
    }
    return out;
  }
}
