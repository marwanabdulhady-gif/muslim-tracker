import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// What a line was drawn with.
enum InkTool { pen, crayon }

/// One line drawn by hand. Points are measured against the paper's width, which
/// is [Strokes.across], so a drawing can be shown at any size.
class InkStroke {
  final InkTool tool;
  final Color color;
  final double width;
  final List<Offset> points;
  const InkStroke(this.tool, this.color, this.width, this.points);

  bool near(Offset at, double reach) {
    final far = reach + width / 2;
    if (points.length == 1) return (points.first - at).distance <= far;
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], ab = points[i] - a, l = ab.distanceSquared;
      final u = l == 0 ? 0.0 : (((at.dx - a.dx) * ab.dx + (at.dy - a.dy) * ab.dy) / l).clamp(0.0, 1.0);
      if ((a + ab * u - at).distance <= far) return true;
    }
    return false;
  }
}

/// Lines on paper, kept as short text: one line of it for each stroke, a head
/// with the tool, the colour and the width, then the steps from point to point.
abstract final class Strokes {
  static const across = 1000.0;

  static String write(List<InkStroke> strokes) => [
        for (final s in strokes)
          if (s.points.isNotEmpty) '${s.tool.index},${s.color.toARGB32().toRadixString(36)},${s.width.round()} ${_steps(s.points)}'
      ].join('\n');

  /// Lines that can't be read are left out; the rest of the drawing stays.
  static List<InkStroke> read(String text) => [
        for (final line in text.split('\n'))
          if (_line(line) case final stroke?) stroke
      ];

  /// How far down the paper it goes, in the same measure.
  static double depth(List<InkStroke> strokes) => strokes.fold(0, (d, s) => s.points.fold(d, (d, p) => math.max(d, p.dy + s.width / 2)));

  static String _steps(List<Offset> points) {
    final out = StringBuffer();
    void put(int v) {
      var n = v < 0 ? -2 * v - 1 : 2 * v;
      while (n >= 0x20) {
        out.writeCharCode((0x20 | (n & 0x1f)) + 63);
        n >>= 5;
      }
      out.writeCharCode(n + 63);
    }

    var x = 0, y = 0;
    for (final p in points) {
      final nx = p.dx.round(), ny = p.dy.round();
      put(nx - x);
      put(ny - y);
      (x, y) = (nx, ny);
    }
    return out.toString();
  }

  static InkStroke? _line(String line) {
    final cut = line.indexOf(' ');
    if (cut < 0) return null;
    final head = line.substring(0, cut).split(',');
    if (head.length != 3) return null;
    final tool = int.tryParse(head[0]), color = int.tryParse(head[1], radix: 36), width = int.tryParse(head[2]);
    if (tool == null || tool < 0 || tool >= InkTool.values.length || color == null || width == null) return null;
    final numbers = <int>[];
    var n = 0, shift = 0;
    for (final unit in line.substring(cut + 1).codeUnits) {
      final v = unit - 63;
      if (v < 0 || v > 63 || shift > 25) return null;
      n |= (v & 0x1f) << shift;
      if (v >= 0x20) {
        shift += 5;
        continue;
      }
      numbers.add(n.isOdd ? -(n >> 1) - 1 : n >> 1);
      n = shift = 0;
    }
    if (numbers.length < 2) return null;
    var at = Offset.zero;
    return InkStroke(InkTool.values[tool], Color(color), width.toDouble(), [
      for (var i = 0; i + 1 < numbers.length; i += 2) at += Offset(numbers[i].toDouble(), numbers[i + 1].toDouble()),
    ]);
  }
}

/// Draws [strokes] on paper [width] wide.
void paintInk(Canvas canvas, List<InkStroke> strokes, double width) {
  final k = width / Strokes.across;
  canvas.save();
  canvas.scale(k);
  for (final s in strokes) {
    _paint(canvas, s);
  }
  canvas.restore();
}

void _paint(Canvas canvas, InkStroke s) {
  final p = s.points;
  if (p.isEmpty) return;
  if (p.length == 1) {
    canvas.drawCircle(p.first, s.width * 0.55, Paint()..color = s.color);
    return;
  }
  final pen = Paint()
    ..color = s.color
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;
  if (s.tool == InkTool.pen) {
    // a quick hand leaves a thinner line
    var w = s.width, from = p.first;
    for (var i = 1; i < p.length; i++) {
      final fast = ((p[i] - p[i - 1]).distance / 40).clamp(0.0, 1.0);
      w += (s.width * (1.15 - 0.6 * fast) - w) * 0.35;
      final to = i == p.length - 1 ? p[i] : (p[i] + p[i + 1]) / 2;
      canvas.drawPath(
          Path()
            ..moveTo(from.dx, from.dy)
            ..quadraticBezierTo(p[i].dx, p[i].dy, to.dx, to.dy),
          pen..strokeWidth = w);
      from = to;
    }
    return;
  }
  Path line(double off) {
    final path = Path()..moveTo(p.first.dx, p.first.dy + off);
    for (var i = 1; i < p.length - 1; i++) {
      final mid = (p[i] + p[i + 1]) / 2;
      path.quadraticBezierTo(p[i].dx + off, p[i].dy + off, mid.dx, mid.dy + off);
    }
    return path..lineTo(p.last.dx, p.last.dy + off);
  }

  // wax: solid in the middle, with the paper showing through in streaks
  canvas.drawPath(line(0), pen..strokeWidth = s.width);
  final streak = Color.lerp(s.color, const Color(0xFFFFFBF0), 0.4)!.withValues(alpha: 0.55);
  for (final off in [-s.width * 0.26, s.width * 0.2]) {
    canvas.drawPath(
        line(off),
        pen
          ..color = streak
          ..strokeWidth = s.width * 0.08);
  }
}
