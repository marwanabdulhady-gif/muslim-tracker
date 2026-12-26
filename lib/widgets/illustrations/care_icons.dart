import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'base.dart';
import 'habit_icons.dart' show flowerMark, heartMark, leafMark;
import 'pack_icons.dart' show onLight, placed, plate;

// Her care corner: one dear object for each small thing.

const _wood = Color(0xFF9C6B3C), _gold = Color(0xFFF2B84B), _rose = Color(0xFFE58A9B), _cream = Color(0xFFFFF6E6);
const _skin = Color(0xFFE8B48C), _water = Color(0xFF9FD3E3), _leaf = Color(0xFF8DB580);

RRect _box(double l, double t, double r, double b, double round) => RRect.fromRectAndRadius(Rect.fromLTRB(l, t, r, b), Radius.circular(round));

void _rr(Canvas canvas, RRect r, Color fill, Color ink, [double w = 2.2]) {
  canvas.drawRRect(r, fillP(fill));
  canvas.drawRRect(r, strokeP(ink, w));
}

void _shape(Canvas canvas, Path path, Color fill, Color ink, [double w = 2.2]) {
  canvas.drawPath(path, fillP(fill));
  canvas.drawPath(path, strokeP(ink, w));
}

void _ball(Canvas canvas, Offset at, double r, Color fill, Color ink, [double w = 1.8]) {
  canvas.drawCircle(at, r, fillP(fill));
  canvas.drawCircle(at, r, strokeP(ink, w));
}

/// Morning: the sun coming up behind a tube of sun cream.
void sunCreamPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  final at = Offset(63, 35 - 1.5 * wave(t, 1));
  for (var i = 0; i < 10; i++) {
    final a = Offset.fromDirection(i * math.pi / 5 + 0.12 * wave(t, 1));
    canvas.drawLine(at + a * 20, at + a * (25 + 2 * wave(t, 2, i / 2)), strokeP(_gold, 3.4));
  }
  _ball(canvas, at, 15.5, const Color(0xFFFFD25E), c.ink, 2.2);
  placed(canvas, const Offset(41, 58), -0.14, () {
    _shape(
        canvas,
        Path()
          ..moveTo(-17, -29)
          ..lineTo(17, -29)
          ..lineTo(12, 19)
          ..lineTo(-12, 19)
          ..close(),
        const Color(0xFFFF9D6C),
        c.ink,
        2.4);
    canvas.drawLine(const Offset(-17, -25), const Offset(17, -25), strokeP(Colors.white, 2.2));
    _ball(canvas, const Offset(0, -6), 9, _cream, c.ink, 1.6);
    canvas.drawCircle(const Offset(0, -6), 4.4, fillP(_gold));
    _rr(canvas, _box(-10, 19, 10, 31, 3), Colors.white, c.ink);
  });
  _shape(
      canvas,
      Path()
        ..moveTo(60, 88)
        ..quadraticBezierTo(60, 80, 69, 80)
        ..quadraticBezierTo(72, 71, 77, 74)
        ..quadraticBezierTo(76, 79, 82, 82)
        ..quadraticBezierTo(86, 88, 78, 89)
        ..close(),
      Colors.white,
      c.ink,
      2);
  doneSparkles(canvas, done, c.accent);
}

/// Night: a small bottle of oil under the moon, and a drop about to fall.
void nightOilPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  canvas.drawCircle(const Offset(50, 52), 45, fillP(const Color(0xFF46558C)));
  final moon = Path.combine(
      PathOperation.difference, Path()..addOval(Rect.fromCircle(center: const Offset(72, 31), radius: 13)), Path()..addOval(Rect.fromCircle(center: const Offset(78, 27), radius: 11)));
  _shape(canvas, moon, const Color(0xFFFFE08A), c.ink, 1.8);
  for (final (i, at) in const [Offset(22, 36), Offset(33, 20), Offset(83, 57), Offset(18, 62)].indexed) {
    sparkle(canvas, at, 3.6 + 1.6 * wave(t, 1, i / 4), const Color(0xFFFFF0B8));
  }
  final bottle = _box(31, 52, 63, 88, 8);
  canvas.drawRRect(bottle, fillP(const Color(0xFFFBE3C0)));
  canvas.save();
  canvas.clipPath(Path()..addRRect(bottle));
  canvas.drawRect(Rect.fromLTRB(28, 63 + wave(t, 1), 66, 92), fillP(const Color(0xFFEFA94A)));
  canvas.restore();
  canvas.drawRRect(bottle, strokeP(c.ink, 2.4));
  _rr(canvas, _box(36, 68, 58, 81, 2.5), _cream, c.ink, 1.5);
  heartMark(canvas, const Offset(47, 74.5), 3.4, _rose);
  _rr(canvas, _box(38, 45, 56, 53, 2), const Color(0xFFE8C9D8), c.ink, 2);
  _rr(canvas, _box(41, 25, 53, 45, 6), _rose, c.ink, 2);
  canvas.drawLine(const Offset(45, 30), const Offset(45, 39), strokeP(Colors.white.withValues(alpha: 0.7), 2));
  final k = t, drop = Offset(80, 70 + 13 * k * k);
  _shape(
      canvas,
      Path()
        ..moveTo(drop.dx, drop.dy - 8)
        ..quadraticBezierTo(drop.dx + 6.5, drop.dy + 1, drop.dx, drop.dy + 4)
        ..quadraticBezierTo(drop.dx - 6.5, drop.dy + 1, drop.dx, drop.dy - 8),
      const Color(0xFFF4BE62),
      c.ink,
      1.5);
  doneSparkles(canvas, done, const Color(0xFFFFE08A));
}

/// A small treat: a warm bath, full of foam.
void bathPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  for (var i = 0; i < 4; i++) {
    final k = (t + i / 4) % 1;
    final at = Offset(26 + i * 15 + 3 * wave(k, 1), 44 - 30 * k), r = 2.5 + 3 * ((i * 7) % 3) / 2;
    canvas.drawCircle(at, r, fillP(Colors.white.withValues(alpha: 0.8 * math.sin(k * math.pi))));
    canvas.drawCircle(at, r, strokeP(_water.withValues(alpha: math.sin(k * math.pi)), 1.6));
  }
  canvas.drawPath(
      Path()
        ..moveTo(83, 58)
        ..lineTo(83, 34)
        ..quadraticBezierTo(83, 26, 75, 27)
        ..quadraticBezierTo(70, 28, 70, 34),
      strokeP(const Color(0xFFD59B3A), 4.4));
  for (final x in const [30.0, 70.0]) {
    _ball(canvas, Offset(x, 87), 4.2, _gold, c.ink);
  }
  _shape(
      canvas,
      Path()
        ..moveTo(12, 57)
        ..lineTo(88, 57)
        ..quadraticBezierTo(86, 86, 66, 86)
        ..lineTo(34, 86)
        ..quadraticBezierTo(14, 86, 12, 57)
        ..close(),
      c.accent,
      c.ink,
      2.6);
  canvas.drawPath(
      Path()
        ..moveTo(21, 66)
        ..quadraticBezierTo(24, 78, 34, 79),
      strokeP(Colors.white.withValues(alpha: 0.7), 3));
  for (final (i, (x, r)) in const [(20.0, 6.5), (31.0, 9.0), (44.0, 7.5), (55.0, 9.5), (67.0, 7.0)].indexed) {
    _ball(canvas, Offset(x, 52 + wave(t, 1, i / 5)), r, Colors.white, const Color(0xFF8CBFD0), 1.6);
  }
  _rr(canvas, _box(9, 54, 91, 61, 3.5), _cream, c.ink);
  flowerMark(canvas, const Offset(60, 73), 6.5, _cream, c.ink);
  doneSparkles(canvas, done, c.accent);
}

/// A little rest: an armchair with a cushion and a throw, and tea beside it.
void armchairPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  final dark = Color.lerp(c.accent, c.ink, 0.12)!;
  for (final x in const [22.0, 62.0]) {
    canvas.drawLine(Offset(x, 82), Offset(x, 90), strokeP(_wood, 4.6));
  }
  _rr(canvas, _box(18, 22, 66, 74, 14), c.accent, c.ink, 2.4);
  _rr(canvas, _box(22, 58, 62, 76, 6), Color.lerp(c.accent, Colors.white, 0.3)!, c.ink);
  placed(canvas, Offset(42, 47 + 0.8 * wave(t, 1)), 0.14, () {
    _rr(canvas, _box(-12, -11, 12, 11, 4), _cream, c.ink, 2);
    heartMark(canvas, const Offset(0, 0), 5, _rose);
  });
  _rr(canvas, _box(11, 48, 24, 84, 6), dark, c.ink, 2.4);
  _rr(canvas, _box(60, 48, 73, 84, 6), dark, c.ink, 2.4);
  _rr(canvas, _box(22, 74, 62, 84, 3), dark, c.ink, 2.2);
  _shape(
      canvas,
      Path()
        ..moveTo(58, 45)
        ..lineTo(75, 45)
        ..lineTo(76, 70)
        ..lineTo(59, 70)
        ..close(),
      const Color(0xFFF3C6A5),
      c.ink,
      1.8);
  canvas.drawLine(const Offset(60, 61), const Offset(75, 61), strokeP(Colors.white, 2.6));
  // the small table
  canvas.drawLine(const Offset(86, 72), const Offset(86, 90), strokeP(_wood, 3.6));
  canvas.drawLine(const Offset(77, 72), const Offset(95, 72), strokeP(_wood, 4));
  _rr(canvas, _box(81, 60, 91, 70, 3), Colors.white, c.ink, 1.8);
  canvas.drawPath(
      Path()
        ..moveTo(86, 55)
        ..quadraticBezierTo(83 + 2 * wave(t, 1), 50, 86, 45)
        ..quadraticBezierTo(89 + 2 * wave(t, 1), 41, 86, 37),
      strokeP(c.ink.withValues(alpha: 0.4), 2));
  doneSparkles(canvas, done, c.accent);
}

/// Hands and nails: a hand with a bracelet, and a flower landing on it.
void handCarePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  placed(canvas, const Offset(48, 60), 0.05 * wave(t, 1), () {
    // the thumb, then the fingers, each with its nail
    for (final (x, y, angle, w, l) in const [(-14.0, 10.0, -0.95, 9.5, 25.0), (-10.5, -8.0, -0.2, 9.0, 27.0), (-3.0, -11.0, -0.05, 9.4, 31.0), (5.0, -10.0, 0.08, 9.0, 28.0), (12.0, -6.0, 0.26, 8.0, 21.0)]) {
      placed(canvas, Offset(x, y), angle, () {
        _rr(canvas, _box(-w / 2, -l, w / 2, 8, w / 2), _skin, c.ink, 2);
        canvas.drawRRect(_box(-w * 0.27, -l + 2, w * 0.27, -l + 9, 2.4), fillP(const Color(0xFFFFE3DC)));
        canvas.drawRRect(_box(-w * 0.27, -l + 2, w * 0.27, -l + 9, 2.4), strokeP(c.ink.withValues(alpha: 0.5), 0.9));
      });
    }
    final palm = Path()
      ..moveTo(-15, -5)
      ..quadraticBezierTo(0, -12, 16, -3)
      ..quadraticBezierTo(18, 12, 10, 21)
      ..lineTo(10, 34)
      ..lineTo(-9, 34)
      ..lineTo(-10, 21)
      ..quadraticBezierTo(-18, 12, -15, -5)
      ..close();
    canvas.drawPath(palm, fillP(_skin));
    canvas.drawPath(
        Path()
          ..moveTo(16.2, -3)
          ..quadraticBezierTo(18, 12, 10, 21)
          ..lineTo(10, 27)
          ..moveTo(-9.5, 27)
          ..lineTo(-10, 21)
          ..quadraticBezierTo(-14, 17, -15.5, 11),
        strokeP(c.ink, 2));
    _rr(canvas, _box(-15, 25, 15, 38, 4), c.accent, c.ink);
    for (final x in const [-8.0, 0.0, 8.0]) {
      canvas.drawCircle(Offset(x, 31.5), 2, fillP(_cream));
    }
  });
  flowerMark(canvas, Offset(78, 34 + 2 * wave(t, 1)), 8.5, Colors.white, c.ink);
  flowerMark(canvas, Offset(83, 60 + 1.5 * wave(t, 1, 0.4)), 5, c.accent, c.ink);
  leafMark(canvas, const Offset(73, 47), 0.7, 10, c.ink);
  doneSparkles(canvas, done, c.accent);
}

/// Feet: resting in a basin of warm water, with petals on it.
void footBathPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  for (final side in const [-1.0, 1.0]) {
    placed(canvas, Offset(50 + side * 14, 44), side * (0.1 + 0.05 * wave(t, 1)), () {
      final sole = Path()
        ..moveTo(-9, -8)
        ..cubicTo(-12, 6, -6, 12, -7, 26)
        ..lineTo(7, 26)
        ..cubicTo(8, 12, 11, 4, 9, -8)
        ..quadraticBezierTo(0, -14, -9, -8)
        ..close();
      _shape(canvas, sole, _skin, c.ink, 2);
      for (var i = 0; i < 5; i++) {
        final r = 4.6 - i * 0.55;
        _ball(canvas, Offset(-side * (7.6 - i * 4), -14.0 + i * i * 0.45), r, _skin, c.ink, 1.6);
      }
    });
  }
  final rim = Rect.fromCenter(center: const Offset(50, 63), width: 76, height: 17);
  final front = Path()
    ..moveTo(12, 63)
    ..quadraticBezierTo(50, 80, 88, 63)
    ..quadraticBezierTo(86, 92, 66, 92)
    ..lineTo(34, 92)
    ..quadraticBezierTo(14, 92, 12, 63)
    ..close();
  canvas.save();
  canvas.clipRect(const Rect.fromLTRB(0, 63, 100, 100));
  canvas.drawOval(rim, fillP(_water));
  canvas.restore();
  for (final (i, x) in const [27.0, 50.0, 72.0].indexed) {
    canvas.drawOval(Rect.fromCenter(center: Offset(x + wave(t, 1, i / 3), 67.5), width: 8, height: 4), fillP(_rose));
  }
  _shape(canvas, front, c.accent, c.ink, 2.6);
  canvas.drawPath(
      Path()
        ..moveTo(21, 74)
        ..quadraticBezierTo(50, 87, 79, 74),
      strokeP(Colors.white.withValues(alpha: 0.75), 2.6));
  for (final (i, at) in const [Offset(17, 47), Offset(85, 44), Offset(80, 28)].indexed) {
    final r = 3.6 + 1.2 * wave(t, 1, i / 3);
    _ball(canvas, at, r, Colors.white, const Color(0xFF7FB2D6), 1.5);
  }
  doneSparkles(canvas, done, c.accent);
}

/// Hair: a wooden brush going down, and a ribbon.
void hairCarePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  // a bottle of oil with a leaf
  _rr(canvas, _box(61, 46, 85, 86, 6), const Color(0xFFA9C99B), c.ink, 2.4);
  _rr(canvas, _box(67, 34, 79, 46, 3), _cream, c.ink, 2);
  _rr(canvas, _box(64, 57, 82, 75, 3), _cream, c.ink, 1.5);
  leafMark(canvas, const Offset(68, 70), -0.7, 13, c.ink);
  placed(canvas, Offset(37, 50 + 3 * wave(t, 1)), -0.32 + 0.06 * wave(t, 1), () {
    _rr(canvas, _box(-5, 12, 5, 42, 5), _wood, c.ink, 2.2);
    for (var i = 0; i < 6; i++) {
      final y = -26.0 + i * 7.4;
      canvas.drawLine(Offset(12, y), Offset(20, y), strokeP(c.ink, 1.9));
      canvas.drawCircle(Offset(20.5, y), 1.5, fillP(c.ink));
    }
    canvas.drawOval(const Rect.fromLTRB(-15, -36, 15, 18), fillP(const Color(0xFFC58A52)));
    canvas.drawOval(const Rect.fromLTRB(-15, -36, 15, 18), strokeP(c.ink, 2.4));
    canvas.drawOval(const Rect.fromLTRB(-10, -30, 10, 12), fillP(const Color(0xFFE2B07C)));
    flowerMark(canvas, const Offset(0, -9), 8, _rose, c.ink);
  });
  for (final (i, at) in const [Offset(72, 22), Offset(18, 24)].indexed) {
    sparkle(canvas, at, 5 + 2 * wave(t, 1, i / 2), _gold);
  }
  doneSparkles(canvas, done, c.accent);
}

/// Face: a bowl of green clay, its brush stirring, and slices of cucumber.
void faceMaskPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  placed(canvas, Offset(60 + 3 * wave(t, 1), 47), 0.5 + 0.08 * wave(t, 1), () {
    _rr(canvas, _box(-3.4, -36, 3.4, -8, 3), _rose, c.ink, 2);
    _rr(canvas, _box(-5, -12, 5, -5, 1.5), _gold, c.ink, 1.8);
    _shape(
        canvas,
        Path()
          ..moveTo(-5, -5)
          ..lineTo(5, -5)
          ..quadraticBezierTo(8, 6, 0, 13)
          ..quadraticBezierTo(-8, 6, -5, -5)
          ..close(),
        _cream,
        c.ink,
        1.8);
  });
  _shape(
      canvas,
      Path()
        ..moveTo(18, 57)
        ..quadraticBezierTo(26, 45, 38, 50)
        ..quadraticBezierTo(47, 42, 57, 50)
        ..quadraticBezierTo(70, 45, 76, 57)
        ..close(),
      _leaf,
      c.ink,
      2);
  _shape(
      canvas,
      Path()
        ..moveTo(14, 56)
        ..lineTo(80, 56)
        ..quadraticBezierTo(78, 84, 58, 87)
        ..lineTo(36, 87)
        ..quadraticBezierTo(16, 84, 14, 56)
        ..close(),
      _cream,
      c.ink,
      2.6);
  for (final x in const [30.0, 47.0, 64.0]) {
    heartMark(canvas, Offset(x, 70), 4.2, c.accent);
  }
  for (final (at, r) in const [(Offset(77, 81), 11.5), (Offset(27, 32), 9.5)]) {
    _ball(canvas, at, r, const Color(0xFF6E9B6A), c.ink, 2);
    canvas.drawCircle(at, r * 0.76, fillP(const Color(0xFFDDEFC4)));
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(at + Offset.fromDirection(i * 2 * math.pi / 5 + 0.3 * wave(t, 1), r * 0.4), 1.3, fillP(const Color(0xFF86AE6E)));
    }
  }
  doneSparkles(canvas, done, c.accent);
}

/// Herself: a hand mirror with a heart in it.
void mirrorPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  placed(canvas, const Offset(50, 48), 0.16 + 0.05 * wave(t, 1), () {
    _rr(canvas, _box(-5, 24, 5, 47, 5), _gold, c.ink, 2.2);
    _ball(canvas, const Offset(0, -4), 30, _gold, c.ink, 2.6);
    _ball(canvas, const Offset(0, -4), 23, const Color(0xFFDDF1F6), c.ink, 1.8);
    canvas.drawArc(const Rect.fromLTRB(-18, -22, 18, 14), math.pi * 1.05, 0.7, false, strokeP(Colors.white, 4));
    heartMark(canvas, const Offset(0, -2), 11 + 1.4 * wave(t, 2), c.accent, c.ink);
    for (var i = 0; i < 8; i++) {
      canvas.drawCircle(const Offset(0, -4) + Offset.fromDirection(i * math.pi / 4 + 0.4, 26.4), 1.4, fillP(_cream));
    }
  });
  flowerMark(canvas, Offset(20, 78 + wave(t, 1)), 8, _rose, c.ink);
  leafMark(canvas, const Offset(27, 82), 0.3, 11, c.ink);
  doneSparkles(canvas, done, c.accent);
}

/// Children: a teddy bear waving, with a block beside it.
void teddyPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  const fur = Color(0xFFC98F5A), light = Color(0xFFF1D3AC);
  _ball(canvas, const Offset(28, 88), 8, fur, c.ink, 2);
  _ball(canvas, const Offset(58, 88), 8, fur, c.ink, 2);
  placed(canvas, const Offset(60, 63), -0.75 + 0.35 * wave(t, 2), () => _rr(canvas, _box(-2, -6, 21, 6, 6), fur, c.ink, 2));
  _ball(canvas, const Offset(43, 73), 18, fur, c.ink, 2.4);
  canvas.drawCircle(const Offset(43, 75), 11, fillP(light));
  placed(canvas, const Offset(27, 66), 2.1, () => _rr(canvas, _box(-2, -5.5, 16, 5.5, 5.5), fur, c.ink, 2));
  placed(canvas, const Offset(43, 40), 0.06 * wave(t, 1), () {
    for (final x in const [-17.0, 17.0]) {
      _ball(canvas, Offset(x, -15), 8, fur, c.ink, 2.2);
      canvas.drawCircle(Offset(x, -15), 4, fillP(light));
    }
    canvas.drawOval(const Rect.fromLTRB(-23, -20, 23, 19), fillP(fur));
    canvas.drawOval(const Rect.fromLTRB(-23, -20, 23, 19), strokeP(c.ink, 2.4));
    canvas.drawOval(const Rect.fromLTRB(-10, -1, 10, 15), fillP(light));
    canvas.drawOval(const Rect.fromLTRB(-4, 0, 4, 5.5), fillP(c.ink));
    for (final x in const [-10.0, 10.0]) {
      canvas.drawCircle(Offset(x, -5), 2.4, fillP(c.ink));
      canvas.drawCircle(Offset(x * 1.45, 3), 3.4, fillP(_rose.withValues(alpha: 0.6)));
    }
    canvas.drawArc(const Rect.fromLTRB(-5, 3, 5, 11), 0.3, math.pi - 0.6, false, strokeP(c.ink, 1.8));
  });
  _rr(canvas, _box(70, 74, 90, 94, 3), c.accent, c.ink, 2.2);
  sparkle(canvas, const Offset(80, 84), 6.5, _cream);
  doneSparkles(canvas, done, c.accent);
}

/// Work: a laptop with a plant and a cup beside it.
void deskPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  _rr(canvas, _box(22, 30, 72, 66, 5), const Color(0xFF4A5670), c.ink, 2.4);
  canvas.drawRRect(_box(26.5, 34.5, 67.5, 61.5, 2), fillP(const Color(0xFFE9F3F8)));
  for (final (i, w) in const [26.0, 18.0, 30.0].indexed) {
    final on = ((t * 4) - i).clamp(0.0, 1.0);
    canvas.drawLine(Offset(31, 41 + i * 7.5), Offset(31 + w * math.max(on, 0.35), 41 + i * 7.5), strokeP(i == 1 ? _rose : c.accent, 3.2));
  }
  _shape(
      canvas,
      Path()
        ..moveTo(19, 67)
        ..lineTo(75, 67)
        ..lineTo(81, 78)
        ..lineTo(13, 78)
        ..close(),
      const Color(0xFFD3DBE6),
      c.ink,
      2.2);
  canvas.drawLine(const Offset(39, 73), const Offset(55, 73), strokeP(c.ink.withValues(alpha: 0.45), 3));
  canvas.drawLine(const Offset(10, 82), const Offset(91, 82), strokeP(_wood, 4.6));
  for (final a in const [-2.2, -1.57, -0.95]) {
    leafMark(canvas, const Offset(83, 64), a + 0.06 * wave(t, 1), 17, c.ink);
  }
  _shape(
      canvas,
      Path()
        ..moveTo(75, 64)
        ..lineTo(91, 64)
        ..lineTo(88.5, 80)
        ..lineTo(77.5, 80)
        ..close(),
      const Color(0xFFDB8B61),
      c.ink,
      2);
  doneSparkles(canvas, done, c.accent);
}
