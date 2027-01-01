import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'base.dart';

/// The fifteen old houses of the atlas, drawn by hand in the notebook's
/// brown ink: warm flat watercolour with a darker wash for what the sun
/// misses, and a double pencil line around it. Each painter works in a
/// 100×100 box, like every illustration here.

// The ink the pencil draws with, and the paper the water sits on.
const _ink = Color(0xFF33261E);

/// Warm watercolour washes, one family per continent, so the atlas hangs
/// together as one sketchbook.
const _clay = Color(0xFFD9A76C), _sand = Color(0xFFEBD3A8), _lime = Color(0xFFB9C79A);
const _stone = Color(0xFFD9C8AC), _teal = Color(0xFF4E8F7C), _terra = Color(0xFFC96F4A);
const _blue = Color(0xFF5B7FA6), _white = Color(0xFFFDF8EC), _red = Color(0xFFB8564B);
const _gold = Color(0xFFD9A441), _wood = Color(0xFF8E633C), _leaf = Color(0xFF7C9A5C);

Color _shade(Color c, [double by = 0.22]) => Color.lerp(c, _ink, by)!;
Color _lit(Color c, [double by = 0.35]) => Color.lerp(c, _white, by)!;

/// One wall standing to [top], seen from the front, with its paint and its
/// pencil line.
void _wall(Canvas canvas, Rect at, Color c, {double line = 0.9, Color? paint}) {
  canvas
    ..drawRect(at, fillP(paint ?? c))
    ..drawRect(at, strokeP(_shade(c), line));
}

/// A flat roof piece with its outline.
void _roof(Canvas canvas, List<Offset> points, Color c) {
  final path = Path()..addPolygon(points, true);
  canvas
    ..drawPath(path, fillP(c))
    ..drawPath(path, strokeP(_shade(c), 0.9));
}

/// A little window: frame, cloth and the sky inside it.
void _window(Canvas canvas, Offset at, double w, double h, Color cloth, {bool arch = false, Color? pane}) {
  final box = Rect.fromCenter(center: at, width: w, height: h);
  final path = arch
      ? (Path()
        ..moveTo(box.left, box.bottom)
        ..lineTo(box.left, box.top + h / 2)
        ..arcToPoint(Offset(box.right, box.top + h / 2), radius: Radius.circular(w / 2))
        ..lineTo(box.right, box.bottom)
        ..close())
      : Path()..addRect(box);
  canvas
    ..drawPath(path, fillP(pane ?? _lit(_teal, 0.55)))
    ..drawPath(path, strokeP(_shade(cloth), 0.7));
  // the frame across
  canvas
    ..drawLine(at + Offset(-w / 2, 0), at + Offset(w / 2, 0), strokeP(_shade(cloth), 0.6))
    ..drawLine(at + Offset(0, -h / 2), at + Offset(0, h / 2), strokeP(_shade(cloth), 0.6));
}

/// A door with its wooden fill and knob.
void _door(Canvas canvas, Offset at, double w, double h, Color c, {bool arch = false, Color? fill}) {
  final box = Rect.fromCenter(center: at + Offset(0, -h / 2), width: w, height: h);
  final path = arch
      ? (Path()
        ..moveTo(box.left, box.bottom)
        ..lineTo(box.left, box.top + w / 2)
        ..arcToPoint(Offset(box.right, box.top + w / 2), radius: Radius.circular(w / 2))
        ..lineTo(box.right, box.bottom)
        ..close())
      : Path()..addRect(box);
  canvas
    ..drawPath(path, fillP(fill ?? c))
    ..drawPath(path, strokeP(_shade(c), 0.8));
  canvas.drawCircle(at + Offset(-w / 5, 0), 1.2, fillP(_shade(c)));
}

/// One of the fifteen houses, by its atlas id.
IlloPainterFn atlasHouse(String id) => switch (id) {
      'eg' => _egypt,
      'sa' => _saudi,
      'sy' => _syria,
      'ma' => _morocco,
      'iq' => _iraq,
      'ye' => _yemen,
      'ps' => _palestine,
      'sd' => _sudan,
      'tn' => _tunisia,
      'jp' => _japan,
      'kr' => _korea,
      'tr' => _turkey,
      'it' => _italy,
      'ind' => _india,
      'mx' => _mexico,
      _ => _egypt,
    };

/// Egypt: mud brick under a flat reed roof, a wind catcher standing over it,
/// palms behind.
void _egypt(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(26, 44, 74, 84), _clay);
  _roof(canvas, const [Offset(22, 44), Offset(78, 44), Offset(74, 38), Offset(26, 38)], _leaf);
  _roof(canvas, const [Offset(18, 38), Offset(48, 38), Offset(48, 22), Offset(18, 22)], _shade(_clay, 0.12));
  _roof(canvas, const [Offset(18, 22), Offset(48, 22), Offset(46, 16), Offset(20, 16)], _shade(_clay, 0.2));
  _window(canvas, const Offset(35, 56), 11, 13, _teal);
  _window(canvas, const Offset(63, 56), 11, 13, _teal);
  _door(canvas, const Offset(50, 84), 12, 20, _wood, arch: true);
  _roof(canvas, const [Offset(84, 60), Offset(92, 60), Offset(92, 84), Offset(84, 84)], _sand);
  for (final (x, h) in const [(87.0, 26.0), (95.0, 18.0)]) {
    canvas.drawLine(Offset(x, 84), Offset(x, 84 - h), strokeP(_shade(_leaf), 1.4));
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + (i - 2) * 0.55;
      canvas.drawLine(Offset(x, 84 - h), Offset(x + math.cos(a) * 8, 84 - h + math.sin(a) * 6), strokeP(_leaf, 1.1));
    }
  }
}

/// Saudi Arabia: the Najdi tower with crenellated parapets and little
/// triangles moulded in its walls.
void _saudi(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(30, 34, 70, 84), _sand);
  _wall(canvas, const Rect.fromLTRB(34, 20, 66, 34), _shade(_sand, 0.06));
  for (var i = 0; i < 6; i++) {
    final x = 32.0 + i * 7;
    _roof(canvas, [Offset(x, 16), Offset(x + 3, 20), Offset(x + 6, 16)], _shade(_sand, 0.1));
  }
  for (var y = 0.0; y < 46; y += 8) {
    for (final side in const [-1.0, 1.0]) {
      final at = Offset(50 + side * (y.isEven ? 14 : 17), 30 + y);
      canvas.drawPath(Path()..addPolygon([at + const Offset(-2.4, 2.6), at + const Offset(2.4, 2.6), at], true), fillP(_shade(_clay, 0.3)));
    }
  }
  _window(canvas, const Offset(50, 48), 12, 14, _teal, arch: true);
  _door(canvas, const Offset(50, 84), 11, 17, _wood);
}

/// Syria: black-and-white ablaq bands under a red-tiled roof, jasmine by the
/// door.
void _syria(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(26, 46, 74, 84), _stone);
  for (var y = 0.0; y < 38; y += 5) {
    canvas.drawRect(Rect.fromLTRB(26, 46 + y, 74, 50 + y), fillP(y % 10 < 5 ? _shade(_stone, 0.62) : _white));
  }
  _roof(canvas, const [Offset(22, 46), Offset(78, 46), Offset(50, 32)], _red);
  _window(canvas, const Offset(38, 62), 10, 12, _teal, arch: true);
  _window(canvas, const Offset(62, 62), 10, 12, _teal, arch: true);
  _door(canvas, const Offset(50, 84), 12, 18, _wood, arch: true);
  for (final x in const [42.0, 58.0]) {
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(x, 66 - i * 5), 2.2, fillP(_white));
      canvas.drawCircle(Offset(x, 66 - i * 5), 2.2, strokeP(_shade(_leaf), 0.5));
    }
  }
}

/// Morocco: the riad's green-tiled lantern and a horseshoe door with its
/// zellij border.
void _morocco(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(28, 42, 72, 84), _terra);
  _roof(canvas, const [Offset(24, 42), Offset(76, 42), Offset(72, 36), Offset(28, 36)], _shade(_terra, 0.2));
  _roof(canvas, const [Offset(40, 36), Offset(60, 36), Offset(60, 24), Offset(40, 24)], _teal);
  _roof(canvas, const [Offset(40, 24), Offset(60, 24), Offset(50, 14)], _shade(_teal, 0.18));
  _door(canvas, const Offset(50, 84), 14, 22, _wood, arch: true);
  // the tile border the door sits in
  final border = Path()
    ..moveTo(41, 60)
    ..lineTo(41, 84)
    ..moveTo(59, 60)
    ..lineTo(59, 84)
    ..moveTo(41, 60)
    ..arcToPoint(const Offset(59, 60), radius: const Radius.circular(9), largeArc: true);
  canvas.drawPath(border, strokeP(_teal, 2.2));
  _window(canvas, const Offset(35, 52), 9, 11, _teal, arch: true);
  _window(canvas, const Offset(65, 52), 9, 11, _teal, arch: true);
  for (var i = 0; i < 4; i++) {
    canvas.drawCircle(Offset(34 + i * 10.6, 89), 2.1, fillP(i.isEven ? _blue : _gold));
  }
}

/// Iraq: warm brick and the wooden shanasheel bowing out upstairs.
void _iraq(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(26, 48, 74, 84), _clay);
  for (var y = 0.0; y < 34; y += 4) {
    canvas.drawRect(Rect.fromLTRB(26, 48 + y, 74, 51 + y), fillP(_shade(_clay, 0.1).withValues(alpha: 0.5)));
  }
  _wall(canvas, const Rect.fromLTRB(34, 22, 66, 48), _shade(_clay, 0.08));
  // the shanasheel, bowing out on both sides
  for (final side in const [-1.0, 1.0]) {
    final at = Offset(50 + side * 13, 34);
    _wall(canvas, Rect.fromLTWH(at.dx - (side > 0 ? 0 : 7), at.dy - 9, 7, 12), _wood);
    _roof(canvas, [Offset(at.dx - 3, at.dy - 10), Offset(at.dx + 3, at.dy - 10), Offset(at.dx, at.dy - 14)], _shade(_wood, 0.2));
    _window(canvas, at + Offset(0, 2), 6, 8, _blue);
  }
  _window(canvas, const Offset(50, 62), 12, 13, _teal, arch: true);
  _door(canvas, const Offset(50, 84), 11, 16, _wood);
}

/// Yemen: the tower of Sana'a with its white gypsum bands and glowing
/// qamariya windows.
void _yemen(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(34, 14, 66, 84), _clay);
  _roof(canvas, const [Offset(31, 14), Offset(69, 14), Offset(66, 8), Offset(34, 8)], _white);
  for (var i = 0; i < 7; i++) {
    canvas.drawRect(Rect.fromLTRB(34, 17.0 + i * 9.6, 66, 20.5 + i * 9.6), fillP(_white));
  }
  for (final y in const [30.0, 44.0, 58.0]) {
    _window(canvas, Offset(43, y), 6, 7, _blue, arch: true);
    _window(canvas, Offset(57, y), 6, 7, _blue, arch: true);
  }
  _window(canvas, const Offset(50, 71), 9, 9, _gold, arch: true);
  _door(canvas, const Offset(50, 84), 10, 13, _wood, arch: true);
}

/// Palestine: golden stone vaults, an arch, and the olive by the wall.
void _palestine(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(26, 46, 74, 84), _stone);
  for (var i = 0; i < 3; i++) {
    final at = Offset(50, 46 + i * 8);
    canvas.drawPath(Path()..addArc(Rect.fromCircle(center: at, radius: 20), math.pi, math.pi), strokeP(_shade(_stone, 0.35), 1.6));
  }
  _roof(canvas, const [Offset(22, 46), Offset(78, 46), Offset(74, 40), Offset(26, 40)], _shade(_stone, 0.14));
  _window(canvas, const Offset(37, 62), 10, 12, _teal, arch: true);
  _window(canvas, const Offset(63, 62), 10, 12, _teal, arch: true);
  _door(canvas, const Offset(50, 84), 12, 19, _wood, arch: true);
  // the old olive
  canvas.drawLine(const Offset(85, 84), const Offset(84, 66), strokeP(_shade(_wood, 0.1), 2.2));
  for (final (dx, dy) in const [(-7.0, -6.0), (0.0, -9.0), (7.0, -5.0)]) {
    canvas.drawCircle(Offset(84 + dx, 63 + dy), 5.5, fillP(_leaf));
    canvas.drawCircle(Offset(84 + dx, 63 + dy), 5.5, strokeP(_shade(_leaf), 0.6));
  }
}

/// Sudan: the clay wall moulded with white geometry under the rakuba's
/// palm-thatch porch.
void _sudan(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(28, 46, 72, 84), _clay);
  for (var y = 0.0; y < 30; y += 7) {
    for (var x = 0.0; x < 38; x += 7) {
      final at = Offset(32 + x, 51 + y);
      canvas.drawPath(Path()..addPolygon([at + const Offset(0, -3), at + const Offset(3, 0), at + const Offset(0, 3), at + const Offset(-3, 0)], true), fillP(_white));
    }
  }
  // the rakuba's palm roof on its posts
  for (final x in const [14.0, 86.0]) {
    canvas.drawLine(Offset(x, 84), Offset(x, 40), strokeP(_wood, 2));
  }
  _roof(canvas, const [Offset(10, 40), Offset(90, 40), Offset(86, 30), Offset(14, 30)], _leaf);
  _window(canvas, const Offset(50, 62), 11, 12, _teal, arch: true);
  _door(canvas, const Offset(50, 84), 12, 18, _wood);
}

/// Tunisia: white curves and the blue door of Sidi Bou Said.
void _tunisia(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(28, 44, 72, 84), _white);
  _roof(canvas, const [Offset(24, 44), Offset(76, 44), Offset(70, 36), Offset(30, 36)], _shade(_white, 0.1));
  final door = Path()
    ..moveTo(42, 84)
    ..lineTo(42, 62)
    ..arcToPoint(const Offset(58, 62), radius: const Radius.circular(8), largeArc: true)
    ..lineTo(58, 84)
    ..close();
  canvas
    ..drawPath(door, fillP(_blue))
    ..drawPath(door, strokeP(_shade(_blue), 0.8));
  for (var i = 0; i < 4; i++) {
    canvas.drawLine(Offset(45 + i * 3, 84), Offset(45 + i * 3, 64), strokeP(_shade(_blue, 0.4), 0.6));
  }
  _window(canvas, const Offset(37, 56), 9, 10, _blue, arch: true);
  _window(canvas, const Offset(63, 56), 9, 10, _blue, arch: true);
  for (final x in const [30.0, 70.0]) {
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(x + (i.isEven ? 3 : -3), 62 - i * 6), 2.4, fillP(const Color(0xFFB26FA0)));
      canvas.drawCircle(Offset(x + (i.isEven ? 3 : -3), 62 - i * 6), 2.4, strokeP(_shade(const Color(0xFFB26FA0)), 0.4));
    }
  }
}

/// Japan: the machiya's tiled roof on its warm frame, the paper shoji
/// glowing.
void _japan(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(26, 48, 74, 84), _shade(_wood, 0.1));
  _roof(canvas, const [Offset(20, 48), Offset(80, 48), Offset(64, 34), Offset(36, 34)], _shade(_blue, 0.55));
  for (var i = 0; i < 6; i++) {
    canvas.drawLine(Offset(24.0 + i * 8, 48), Offset(33.0 + i * 8, 40), strokeP(_shade(_blue, 0.65), 0.9));
  }
  _window(canvas, const Offset(37, 64), 11, 14, _white, pane: const Color(0xFFFFE9B8));
  _window(canvas, const Offset(63, 64), 11, 14, _white, pane: const Color(0xFFFFE9B8));
  _door(canvas, const Offset(50, 84), 10, 16, _shade(_wood, 0.25));
  canvas.drawCircle(const Offset(50, 90), 3, fillP(_leaf));
  canvas.drawCircle(const Offset(50, 90), 3, strokeP(_shade(_leaf), 0.6));
}

/// Korea: the hanok's curved tiled roof and its warm pine frame.
void _korea(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(26, 50, 74, 84), _shade(_wood, 0.05));
  final roof = Path()
    ..moveTo(18, 50)
    ..quadraticBezierTo(30, 30, 50, 32)
    ..quadraticBezierTo(70, 30, 82, 50)
    ..lineTo(74, 50)
    ..quadraticBezierTo(66, 38, 50, 38)
    ..quadraticBezierTo(34, 38, 26, 50)
    ..close();
  canvas
    ..drawPath(roof, fillP(_shade(_blue, 0.5)))
    ..drawPath(roof, strokeP(_shade(_blue, 0.7), 0.9));
  for (final x in const [32.0, 50.0, 68.0]) {
    canvas.drawLine(Offset(x, 84), Offset(x, 50), strokeP(_shade(_wood, 0.3), 1.6));
  }
  _window(canvas, const Offset(41, 64), 9, 12, _white, pane: const Color(0xFFFFE4C4));
  _window(canvas, const Offset(59, 64), 9, 12, _white, pane: const Color(0xFFFFE4C4));
  _door(canvas, const Offset(50, 84), 9, 14, _shade(_wood, 0.3));
  for (final x in const [20.0, 34.0, 48.0]) {
    canvas.drawCircle(Offset(x, 90), 2.6, fillP(_terra));
    canvas.drawCircle(Offset(x, 90), 2.6, strokeP(_shade(_terra), 0.5));
  }
}

/// Turkey: the konak's cumba bay window and Iznik blue under a red roof.
void _turkey(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(28, 46, 72, 84), _shade(_wood, 0.02));
  _wall(canvas, const Rect.fromLTRB(26, 62, 74, 84), _stone);
  _roof(canvas, const [Offset(22, 46), Offset(78, 46), Offset(50, 30)], _red);
  // the cumba bowing out
  final cumba = Path()
    ..moveTo(38, 46)
    ..cubicTo(34, 56, 34, 66, 38, 62)
    ..lineTo(62, 62)
    ..cubicTo(66, 66, 66, 56, 62, 46)
    ..close();
  canvas
    ..drawPath(cumba, fillP(_lit(_wood, 0.5)))
    ..drawPath(cumba, strokeP(_shade(_wood), 0.8));
  _window(canvas, const Offset(44, 54), 8, 9, _blue, arch: true);
  _window(canvas, const Offset(56, 54), 8, 9, _blue, arch: true);
  _door(canvas, const Offset(50, 84), 11, 16, _wood, arch: true);
  for (var i = 0; i < 5; i++) {
    canvas.drawCircle(Offset(31 + i * 9.5, 76), 2.6, fillP(i.isEven ? _blue : _white));
    canvas.drawCircle(Offset(31 + i * 9.5, 76), 2.6, strokeP(_shade(_blue), 0.5));
  }
}

/// Italy: sandstone walls, terracotta roof and the vine over the door.
void _italy(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(26, 46, 74, 84), _stone);
  _roof(canvas, const [Offset(20, 46), Offset(80, 46), Offset(50, 32)], _terra);
  for (var i = 0; i < 6; i++) {
    canvas.drawLine(Offset(23.0 + i * 9, 46), Offset(32.0 + i * 9, 38.4), strokeP(_shade(_terra), 0.8));
  }
  _window(canvas, const Offset(36, 60), 10, 12, _leaf);
  _window(canvas, const Offset(64, 60), 10, 12, _leaf);
  _door(canvas, const Offset(50, 84), 11, 17, _wood, arch: true);
  for (final x in const [40.0, 60.0]) {
    canvas.drawLine(Offset(x, 84), Offset(x, 74), strokeP(_leaf, 1.2));
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(x + (i.isEven ? 3.4 : -3.4), 72 - i * 3), 2.4, fillP(_leaf));
    }
  }
}

/// India: the golden haveli with its cusped arches and the little chhatri
/// dome.
void _india(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(26, 44, 74, 84), _gold);
  _roof(canvas, const [Offset(22, 44), Offset(78, 44), Offset(74, 38), Offset(26, 38)], _shade(_gold, 0.25));
  // the chhatri
  canvas.drawArc(const Rect.fromLTRB(40, 14, 60, 30), math.pi, math.pi, false, strokeP(_shade(_gold, 0.3), 1));
  canvas.drawPath(
      Path()
        ..moveTo(40, 30)
        ..arcToPoint(const Offset(60, 30), radius: const Radius.circular(10))
        ..close(),
      fillP(_shade(_gold, 0.18)));
  canvas.drawLine(const Offset(50, 14), const Offset(50, 10), strokeP(_shade(_gold, 0.3), 1));
  // cusped arches
  for (final x in const [37.0, 63.0]) {
    final arch = Path()
      ..moveTo(x - 6, 70)
      ..lineTo(x - 6, 60)
      ..quadraticBezierTo(x, 70, x + 6, 60)
      ..lineTo(x + 6, 70)
      ..close();
    canvas
      ..drawPath(arch, fillP(_lit(_gold, 0.6)))
      ..drawPath(arch, strokeP(_shade(_gold, 0.4), 0.7));
  }
  _door(canvas, const Offset(50, 84), 12, 19, _wood, arch: true);
  for (var i = 0; i < 5; i++) {
    canvas.drawCircle(Offset(30 + i * 10, 50), 1.6, fillP(_shade(_gold, 0.45)));
  }
}

/// Mexico: terracotta walls in Talavera blue, the marigolds and a cactus.
void _mexico(Canvas canvas, Size size, double t, double done, IlloColors c) {
  _wall(canvas, const Rect.fromLTRB(28, 46, 72, 84), _terra);
  _roof(canvas, const [Offset(24, 46), Offset(76, 46), Offset(70, 38), Offset(30, 38)], _shade(_terra, 0.3));
  for (var i = 0; i < 4; i++) {
    _window(canvas, Offset(36 + i * 9.4, 58), 6, 7, i.isEven ? _blue : _gold);
  }
  _door(canvas, const Offset(50, 84), 12, 18, _wood, arch: true);
  for (var i = 0; i < 6; i++) {
    canvas.drawRect(Rect.fromLTRB(31, 68 + (i.isEven ? 0 : 6), 35.5, 72 + (i.isEven ? 0 : 6)), fillP(i.isEven ? _blue : _white));
    canvas.drawRect(Rect.fromLTRB(64.5, 68 + (i.isEven ? 0 : 6), 69, 72 + (i.isEven ? 0 : 6)), fillP(i.isEven ? _white : _gold));
  }
  // cactus and marigolds
  _roof(canvas, const [Offset(82, 90), Offset(88, 90), Offset(88, 66), Offset(82, 66)], _leaf);
  for (final x in const [22.0, 78.0]) {
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(x + (i - 1) * 3.4, 86 - (i.isOdd ? 3.0 : 0)), 2.6, fillP(const Color(0xFFE8A03C)));
    }
  }
}
