import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../logic/garden.dart';
import '../../logic/small_step.dart';
import 'base.dart';

const _soil = Color(0xFF9A6B45), _soilDark = Color(0xFF7A5134), _leaf = Color(0xFF6FA25A), _deep = Color(0xFF4C8250), _young = Color(0xFF9CC46A);
const _trunk = Color(0xFFA9774A), _trunkDark = Color(0xFF7F5636), _date = Color(0xFFB5622E), _grass = Color(0xFFBFD39A);

/// What the night leaves of the garden's colours.
const gardenNight = Color(0xFF7C9AB8);

/// A heap of soil [w] wide, with its top on [at].
void drawBed(Canvas c, Offset at, double w) {
  c
    ..drawOval(Rect.fromCenter(center: at + Offset(0, w * 0.06), width: w, height: w * 0.3), fillP(_soil))
    ..drawOval(Rect.fromCenter(center: at, width: w * 0.62, height: w * 0.13), fillP(_soilDark));
}

Path _leafPath(Offset from, double angle, double long, double wide) {
  final d = Offset(math.cos(angle), math.sin(angle)), n = Offset(-d.dy, d.dx), tip = from + d * long, mid = from + d * long * 0.45;
  return Path()
    ..moveTo(from.dx, from.dy)
    ..quadraticBezierTo((mid + n * wide).dx, (mid + n * wide).dy, tip.dx, tip.dy)
    ..quadraticBezierTo((mid - n * wide).dx, (mid - n * wide).dy, from.dx, from.dy)
    ..close();
}

/// A palm frond: a bowed rib with its leaflets hanging from both sides.
void _frond(Canvas c, Offset from, double angle, double long, Color color, double w) {
  final d = Offset(math.cos(angle), math.sin(angle));
  final tip = from + d * long + Offset(0, long * 0.42), bend = from + d * long * 0.62 - Offset(0, long * 0.16);
  Offset at(double t) => from * ((1 - t) * (1 - t)) + bend * (2 * t * (1 - t)) + tip * (t * t);
  // one soft shape with a toothed lower edge reads better small than thin lines
  final top = <Offset>[], low = <Offset>[];
  const n = 7;
  for (var i = 0; i <= n; i++) {
    final t = i / n, p = at(t), body = math.sin(math.pi * (0.12 + t * 0.88)) * w;
    top.add(p - Offset(0, body * 0.35));
    if (i < n) {
      low
        ..add(p + Offset(0, body * 0.35))
        ..add(at(t + 0.5 / n) + Offset(d.dx * w * 0.2, body * 1.05));
    }
  }
  c
    ..drawPath(Path()..addPolygon([...top, ...low.reversed], true), fillP(color))
    ..drawPath(Path()..moveTo(from.dx, from.dy)..quadraticBezierTo(bend.dx, bend.dy, tip.dx, tip.dy), strokeP(Color.lerp(color, const Color(0xFF2F4B34), 0.35)!, w * 0.16));
}

void _palm(Canvas c, Offset at, double high, double sway, {bool dates = false}) {
  final lean = high * 0.08 + sway * high * 0.03, top = at + Offset(lean, -high), w = high * 0.115;
  c.drawPath(
      Path()
        ..moveTo(at.dx - w * 0.85, at.dy)
        ..quadraticBezierTo(at.dx - w * 0.3, at.dy - high * 0.5, top.dx - w * 0.42, top.dy)
        ..lineTo(top.dx + w * 0.42, top.dy)
        ..quadraticBezierTo(at.dx + w * 0.75, at.dy - high * 0.5, at.dx + w * 0.85, at.dy)
        ..close(),
      fillP(_trunk));
  for (var i = 1; i < 6; i++) {
    final y = at.dy - high * i / 6, x = at.dx + lean * math.pow(i / 6, 2);
    c.drawLine(Offset(x - w * 0.55, y - w * 0.2), Offset(x + w * 0.55, y + w * 0.1), strokeP(_trunkDark, high * 0.018));
  }
  final long = high * 0.62, s = sway * 0.05;
  for (final (a, far) in const [(-0.18, true), (math.pi + 0.18, true), (-1.15, true), (math.pi + 1.15, true)]) {
    _frond(c, top, a + s, long * (a.abs() > 0.5 && a.abs() < 2 ? 0.8 : 1), far ? _deep : _leaf, high * 0.13);
  }
  if (dates) {
    for (final x in const [-1.0, 1.0]) {
      final from = top + Offset(x * w * 0.5, 0), hang = from + Offset(x * high * 0.13, high * 0.17);
      c.drawLine(from, hang, strokeP(const Color(0xFFD9A441), high * 0.022));
      for (final (dx, dy) in const [(-0.035, 0.0), (0.035, 0.0), (0.0, 0.045), (-0.03, 0.08), (0.03, 0.08), (0.0, 0.12)]) {
        c.drawOval(Rect.fromCenter(center: hang + Offset(dx * high, dy * high), width: high * 0.065, height: high * 0.08), fillP(_date));
      }
    }
  }
  for (final a in const [-0.62, math.pi + 0.62, -math.pi / 2]) {
    _frond(c, top, a - s, long * (a == -math.pi / 2 ? 0.55 : 0.98), _leaf, high * 0.13);
  }
}

/// The day's plant standing on [at], [size] high when the day is whole.
/// [sway] goes between -1 and 1.
void drawDayPlant(Canvas c, Offset at, double size, double growth, {double sway = 0}) {
  final g = growth.clamp(0.0, 1.0);
  switch (PlantStage.of(g)) {
    case PlantStage.seed:
      c
        ..drawOval(Rect.fromCenter(center: at - Offset(0, size * 0.03), width: size * 0.12, height: size * 0.085), fillP(const Color(0xFFE2AC48)))
        ..drawLine(at - Offset(size * 0.02, size * 0.045), at - Offset(-size * 0.03, size * 0.03), strokeP(_soilDark, size * 0.012));
    case PlantStage.shoot || PlantStage.sprout:
      final high = size * (0.16 + g * 0.72), top = at + Offset(sway * high * 0.08, -high), pairs = g < 0.2 ? 1 : g < 0.35 ? 2 : 3;
      c.drawPath(Path()..moveTo(at.dx, at.dy)..quadraticBezierTo(at.dx - high * 0.06, at.dy - high * 0.5, top.dx, top.dy), strokeP(_deep, size * 0.035));
      for (var i = 0; i < pairs; i++) {
        final k = pairs == 1 ? 1.0 : 0.42 + 0.58 * i / (pairs - 1), from = Offset.lerp(at, top, k)!, long = size * (0.2 - i * 0.02), up = 0.35 + i * 0.22 + sway * 0.06;
        c
          ..drawPath(_leafPath(from, -up, long, size * 0.06), fillP(i.isEven ? _leaf : _young))
          ..drawPath(_leafPath(from, math.pi + up, long, size * 0.06), fillP(i.isEven ? _young : _leaf));
      }
    case PlantStage.palm || PlantStage.fruit:
      _palm(c, at, size * (0.46 + 0.22 * ((g - 0.5) / 0.5)), sway, dates: g >= 1);
  }
}

/// The tree of a finished step, standing on [at] and [size] high.
void drawGardenTree(Canvas c, Offset at, double size, GardenTree tree, {double sway = 0}) {
  if (tree == GardenTree.palm) return _palm(c, at, size * 0.72, sway, dates: true);
  if (tree == GardenTree.grape) return _vine(c, at, size);
  final (crown, light, fruit) = switch (tree) {
    GardenTree.olive => (const Color(0xFF7F9A6B), const Color(0xFFA3B98A), const Color(0xFF4E4A63)),
    GardenTree.fig => (const Color(0xFF5E9152), const Color(0xFF86B56C), const Color(0xFF7A4B78)),
    _ => (const Color(0xFF568A4C), const Color(0xFF7FB061), const Color(0xFFC9483F)),
  };
  final w = size * (tree == GardenTree.olive ? 0.13 : 0.1), mid = at - Offset(-sway * size * 0.015, size * 0.6);
  // the trunk, forked under the crown
  c.drawPath(
      Path()
        ..moveTo(at.dx - w, at.dy)
        ..quadraticBezierTo(at.dx - w * 0.3, at.dy - size * 0.2, at.dx - size * 0.13, at.dy - size * 0.5)
        ..lineTo(at.dx, at.dy - size * 0.36)
        ..lineTo(at.dx + size * 0.14, at.dy - size * 0.5)
        ..quadraticBezierTo(at.dx + w * 0.4, at.dy - size * 0.2, at.dx + w, at.dy)
        ..close(),
      fillP(_trunk));
  var shape = Path();
  for (final (x, y, r) in const [(0.0, -0.1, 0.25), (-0.22, 0.03, 0.18), (0.22, 0.03, 0.18), (-0.12, -0.17, 0.18), (0.14, -0.17, 0.18), (0.0, 0.08, 0.17)]) {
    shape = Path.combine(PathOperation.union, shape, Path()..addOval(Rect.fromCircle(center: mid + Offset(x * size, y * size), radius: r * size)));
  }
  c.drawPath(shape, fillP(crown));
  for (final (x, y) in const [(-0.17, -0.16), (0.05, -0.23), (0.21, -0.07), (-0.05, -0.02)]) {
    c.drawPath(_leafPath(mid + Offset(x * size, y * size), -0.7, size * 0.13, size * 0.045), fillP(light));
  }
  final r = size * switch (tree) { GardenTree.olive => 0.026, GardenTree.fig => 0.04, _ => 0.055 };
  for (final (x, y) in const [(-0.25, 0.04), (-0.08, 0.1), (0.12, 0.02), (0.27, 0.06), (-0.15, -0.08), (0.03, -0.12), (0.19, -0.19)]) {
    final o = mid + Offset(x * size, y * size);
    c.drawOval(Rect.fromCenter(center: o, width: r * 2, height: r * (tree == GardenTree.pomegranate ? 2 : 2.5)), fillP(fruit));
    if (tree == GardenTree.pomegranate) c.drawLine(o - Offset(0, r), o - Offset(0, r * 1.5), strokeP(const Color(0xFFE2AC48), r * 0.55));
  }
}

/// A vine over its wooden frame.
void _vine(Canvas c, Offset at, double size) {
  final l = at.dx - size * 0.34, r = at.dx + size * 0.34, top = at.dy - size * 0.66;
  for (final x in [l, r]) {
    c.drawLine(Offset(x, at.dy), Offset(x, top), strokeP(_trunk, size * 0.05));
  }
  c.drawLine(Offset(l - size * 0.08, top), Offset(r + size * 0.08, top), strokeP(_trunk, size * 0.05));
  c.drawPath(Path()..moveTo(l + size * 0.06, at.dy)..cubicTo(l + size * 0.2, at.dy - size * 0.3, l - size * 0.1, at.dy - size * 0.4, l + size * 0.12, top), strokeP(_trunkDark, size * 0.035));
  for (final x in const [-0.2, 0.04, 0.26]) {
    final from = Offset(at.dx + x * size, top + size * 0.12);
    for (final (dx, dy) in const [(-0.05, 0.0), (0.0, 0.0), (0.05, 0.0), (-0.025, 0.05), (0.025, 0.05), (0.0, 0.1)]) {
      c.drawCircle(from + Offset(dx * size, dy * size), size * 0.034, fillP(const Color(0xFF7B5A98)));
    }
  }
  for (var i = 0; i < 7; i++) {
    c.drawOval(Rect.fromCenter(center: Offset(l + (r - l) * i / 6, top + (i.isEven ? -0.03 : 0.035) * size), width: size * 0.19, height: size * 0.15), fillP(i.isEven ? _leaf : _young));
  }
}

/// Today's plant on its own, for a small picture.
IlloPainterFn dayPlantPainter(double growth) => (canvas, s, t, done, c) {
      drawBed(canvas, const Offset(48, 90), 52);
      drawDayPlant(canvas, const Offset(48, 90), 108, growth, sway: wave(t));
    };

IlloPainterFn gardenTreePainter(GardenTree tree) => (canvas, s, t, done, c) {
      drawBed(canvas, const Offset(50, 91), 50);
      drawGardenTree(canvas, const Offset(50, 91), 86, tree, sway: wave(t));
    };

/// The whole garden: a bed for each of the last four weeks' days, the newest
/// nearest, and behind them the trees that stay.
class GardenPainter extends CustomPainter {
  static const size = Size(360, 302);
  static const most = 5; // of the trees; the rest are listed under it
  static const _back = 78.0;

  final Canvas Function(Canvas) hand;
  final List<GardenPlotData> plots;
  final List<GardenTree> trees;
  final bool rtl;
  final int shown; // of the trees; the place of any fewer than [most] stays free
  const GardenPainter({required this.hand, required this.plots, required this.trees, required this.rtl, this.shown = most});

  /// Where the bed of plot [i] is, and how big things are there.
  static (Offset, double) bed(int i, int count, bool rtl) {
    final row = i ~/ 7, col = i % 7, rows = (count / 7).ceil(), near = rows < 2 ? 1.0 : row / (rows - 1);
    final scale = 0.78 + near * 0.22, x = (col - 3) * 48.0 * scale;
    return (Offset(180 + (rtl ? -x : x), _back + 46 + row * 50.0 * (0.86 + near * 0.14)), scale);
  }

  @override
  void paint(Canvas canvas, Size to) {
    canvas.save();
    canvas.scale(to.width / size.width);
    final c = hand(canvas);
    // the ground, with a low hedge at the back
    c.drawPath(
        Path()
          ..moveTo(34, _back)
          ..quadraticBezierTo(180, _back - 16, 326, _back)
          ..quadraticBezierTo(350, 176, 357, 284)
          ..quadraticBezierTo(180, 306, 3, 284)
          ..quadraticBezierTo(10, 176, 34, _back)
          ..close(),
        fillP(_grass));
    for (var i = 0; i < 12; i++) {
      final x = 42.0 + i * 25;
      c.drawOval(Rect.fromCenter(center: Offset(x, _back - 3 - 6 * math.sin(math.pi * i / 11)), width: 30, height: 17), fillP(i.isEven ? _leaf : _young));
    }
    final last = trees.length > shown ? trees.sublist(trees.length - shown) : trees;
    for (var i = 0; i < last.length; i++) {
      final x = 180 + ((i - (last.length - 1) / 2) - (most - shown) / 2) * 62 * (rtl ? -1 : 1);
      drawGardenTree(c, Offset(x, _back + 6), 78, last[i]);
    }
    for (var i = 0; i < plots.length; i++) {
      final (at, scale) = bed(i, plots.length, rtl);
      drawBed(c, at, 36 * scale);
      if (plots[i].grown) {
        drawDayPlant(c, at, 58 * scale, plots[i].growth);
      } else {
        // an empty bed: a little grass, and it waits
        for (final dx in const [-3.0, 0.0, 3.0]) {
          c.drawLine(at + Offset(dx * scale, 0), at + Offset(dx * 1.7 * scale, -5 * scale), strokeP(_young, 1.4));
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(GardenPainter old) => old.rtl != rtl || !identical(old.plots, plots) || old.trees.length != trees.length;
}
