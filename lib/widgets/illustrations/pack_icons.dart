import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../logic/coach_look.dart';
import 'base.dart';
import 'crayon_canvas.dart';
import 'figures.dart';
import 'habit_icons.dart' show flowerMark, heartMark, leafMark;

// The habits to pick from: one dear object each, doing its small thing.

const _wood = Color(0xFF9C6B3C), _gold = Color(0xFFE9B44C), _rose = Color(0xFFE58A9B), _cream = Color(0xFFFFF6E6), _sky = Color(0xFF7FB2D6);

/// They all sit on a light plate, so they're drawn with dark ink at night too.
(Canvas, IlloColors) _onLight(Canvas canvas, IlloColors c) => (
      canvas is CrayonCanvas ? canvas.onLightPaper() : canvas,
      IlloColors(ink: const Color(0xFF1F2A44), accent: c.accent, paper: c.paper, soft: c.soft, kid: c.kid),
    );

/// Up and back once, slow at both ends, over the part of [t] from [a] to [b].
double _during(double t, double a, double b) => t <= a || t >= b ? 0 : math.sin((t - a) / (b - a) * math.pi);

void _plate(Canvas canvas, IlloColors c) => canvas.drawCircle(const Offset(50, 52), 45, fillP(Color.lerp(c.accent, Colors.white, 0.82)!));

/// Something drawn once, at [at], turned by [angle].
void _placed(Canvas canvas, Offset at, double angle, void Function() draw) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(angle);
  draw();
  canvas.restore();
}

/// Brushing teeth: a tooth, the brush going over it, and foam.
void toothPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  _plate(canvas, c);
  final tooth = Path()
    ..moveTo(50, 32)
    ..cubicTo(36, 20, 18, 28, 21, 48)
    ..cubicTo(23, 60, 28, 64, 31, 80)
    ..cubicTo(33, 92, 41, 90, 42, 78)
    ..cubicTo(43, 66, 57, 66, 58, 78)
    ..cubicTo(59, 90, 67, 92, 69, 80)
    ..cubicTo(72, 64, 77, 60, 79, 48)
    ..cubicTo(82, 28, 64, 20, 50, 32)
    ..close();
  canvas.drawPath(tooth, fillP(Colors.white));
  canvas.drawPath(tooth, strokeP(c.ink, 2.6));
  // a small pleased face, so it's a friend and not a dentist's poster
  for (final x in const [40.0, 60.0]) {
    canvas.drawArc(Rect.fromCenter(center: Offset(x, 59), width: 7, height: 6), math.pi, math.pi, false, strokeP(c.ink, 2));
  }
  canvas.drawArc(Rect.fromCenter(center: const Offset(50, 63), width: 9, height: 7), 0.2, math.pi - 0.4, false, strokeP(c.ink, 2));
  final go = 9 * wave(t, 4);
  _placed(canvas, Offset(47 + go, 38), -0.32, () {
    final handle = RRect.fromRectAndRadius(const Rect.fromLTRB(-14, -9, 50, -2.5), const Radius.circular(3.2));
    canvas.drawRRect(handle, fillP(c.accent));
    canvas.drawRRect(handle, strokeP(c.ink, 1.8));
    final hair = RRect.fromRectAndRadius(const Rect.fromLTRB(-13, -3, 8, 5), const Radius.circular(2));
    canvas.drawRRect(hair, fillP(_cream));
    canvas.drawRRect(hair, strokeP(c.ink, 1.6));
  });
  for (final (i, at) in const [Offset(27, 38), Offset(38, 46), Offset(52, 45), Offset(66, 42), Offset(74, 34)].indexed) {
    final r = 3.4 + 1.8 * wave(t, 3, i / 5);
    canvas.drawCircle(at, r, fillP(Colors.white));
    canvas.drawCircle(at, r, strokeP(_sky, 1.4));
  }
  doneSparkles(canvas, done, c.accent);
}

/// The bed, made: the cover is pulled smooth.
void bedPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  final pull = math.max(ease(pingPong(t)), done);
  _plate(canvas, c);
  final board = RRect.fromRectAndRadius(const Rect.fromLTRB(12, 26, 24, 88), const Radius.circular(5));
  canvas.drawRRect(board, fillP(_wood));
  canvas.drawRRect(board, strokeP(c.ink, 2.2));
  canvas.drawLine(const Offset(90, 62), const Offset(90, 88), strokeP(_wood, 6));
  final mattress = RRect.fromRectAndRadius(const Rect.fromLTRB(22, 58, 92, 78), const Radius.circular(6));
  canvas.drawRRect(mattress, fillP(_cream));
  canvas.drawRRect(mattress, strokeP(c.ink, 2.2));
  final pillow = RRect.fromRectAndRadius(Rect.fromLTWH(25, 45 - 2 * pull, 25, 15 + 2 * pull), const Radius.circular(7));
  canvas.drawRRect(pillow, fillP(Colors.white));
  canvas.drawRRect(pillow, strokeP(c.ink, 2));
  heartMark(canvas, const Offset(37.5, 52), 3.4, _rose);
  final from = 68 - 22 * pull;
  final lump = 1 - pull;
  final cover = Path()
    ..moveTo(from, 56)
    ..quadraticBezierTo(from + 9, 50 - 14 * lump, from + 18, 55)
    ..quadraticBezierTo(84, 50 - 8 * lump, 94, 57)
    ..lineTo(94, 80)
    ..lineTo(from - 2, 80)
    ..close();
  canvas.drawPath(cover, fillP(c.accent));
  canvas.save();
  canvas.clipPath(cover);
  for (var x = 40.0; x < 100; x += 13) {
    canvas.drawLine(Offset(x, 44), Offset(x, 82), strokeP(Colors.white.withValues(alpha: 0.4), 2.4));
  }
  canvas.restore();
  canvas.drawPath(cover, strokeP(c.ink, 2.4));
  doneSparkles(canvas, done, c.accent);
}

/// An early night: the moon in its cap, breathing.
void earlyNightPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  canvas.drawCircle(const Offset(50, 52), 45, fillP(const Color(0xFF3F4E7C)));
  for (final (i, at) in const [Offset(24, 30), Offset(78, 38), Offset(74, 76), Offset(28, 80)].indexed) {
    canvas.drawCircle(at, 1.5 + 0.9 * wave(t, 2, i / 4).abs(), fillP(const Color(0xFFFFF0B8)));
  }
  _placed(canvas, const Offset(48, 56), -0.12 + 0.07 * wave(t, 1), () {
    final moon = Path()
      ..addArc(const Rect.fromLTRB(-25, -25, 25, 25), -math.pi * 0.36, -math.pi * 1.28)
      ..quadraticBezierTo(-10, 0, 7.8, -23.4)
      ..close();
    canvas.drawPath(moon, fillP(const Color(0xFFFFE08A)));
    canvas.drawPath(moon, strokeP(c.ink, 2.2));
    canvas.drawArc(const Rect.fromLTRB(-20, -3, -11, 4), 0.2, math.pi - 0.4, false, strokeP(c.ink, 2));
    final cap = Path()
      ..moveTo(-24, -10)
      ..quadraticBezierTo(-14, -34, 10, -27)
      ..quadraticBezierTo(26, -26, 27, -10 + 2 * wave(t, 1))
      ..quadraticBezierTo(14, -20, 3, -20)
      ..quadraticBezierTo(-10, -20, -24, -10)
      ..close();
    canvas.drawPath(cap, fillP(c.accent));
    canvas.drawPath(cap, strokeP(c.ink, 2));
    canvas.drawCircle(Offset(27, -8 + 2 * wave(t, 1)), 4, fillP(Colors.white));
    canvas.drawCircle(Offset(27, -8 + 2 * wave(t, 1)), 4, strokeP(c.ink, 1.6));
  });
  for (var i = 0; i < 3; i++) {
    final k = (t + i / 3) % 1, z = 3.5 + 4.5 * k;
    final at = Offset(62 + 16 * k, 58 - 34 * k);
    canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy)
          ..relativeLineTo(z, 0)
          ..relativeLineTo(-z, z)
          ..relativeLineTo(z, 0),
        strokeP(Colors.white.withValues(alpha: math.sin(k * math.pi)), 2.2));
  }
  doneSparkles(canvas, done, c.accent);
}

/// A walk: a shoe stepping, and the way passing under it.
void walkPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  _plate(canvas, c);
  final step = (t * 2) % 1, up = _during(step, 0, 0.6);
  _placed(canvas, Offset(50, 60 - 11 * up), -0.26 * up, () {
    final shoe = Path()
      ..moveTo(-30, -20)
      ..quadraticBezierTo(-20, -14, -8, -22)
      ..quadraticBezierTo(4, -4, 24, -2)
      ..quadraticBezierTo(36, 2, 34, 13)
      ..lineTo(-31, 13)
      ..quadraticBezierTo(-36, -4, -30, -20)
      ..close();
    canvas.drawPath(shoe, fillP(c.accent));
    canvas.drawPath(shoe, strokeP(c.ink, 2.4));
    final sole = RRect.fromRectAndRadius(const Rect.fromLTRB(-34, 11, 37, 19), const Radius.circular(4));
    canvas.drawRRect(sole, fillP(Colors.white));
    canvas.drawRRect(sole, strokeP(c.ink, 2.2));
    for (var i = 0; i < 3; i++) {
      canvas.drawLine(Offset(-6.0 + i * 6, -14 + i * 4.5), Offset(-1.0 + i * 6, -19 + i * 4.5), strokeP(Colors.white, 2.4));
    }
  });
  for (var i = 0; i < 4; i++) {
    final k = (t * 2 + i / 4) % 1, x = 72 - k * 52;
    canvas.drawLine(Offset(x, 86), Offset(x + 8, 86), strokeP(c.ink.withValues(alpha: 0.6 * math.sin(k * math.pi)), 2.6));
  }
  doneSparkles(canvas, done, c.accent);
}

/// A few minutes of stretching.
IlloPainterFn stretchPainter({required bool her}) =>
    coachPainter(her ? FigureStyle.woman : FigureStyle.man, mood: CoachMood.stretch, look: const CoachLook(), full: true);

/// Food that's good for you: an apple with a leaf, and a bite gone.
void applePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  _plate(canvas, c);
  final squeeze = 0.03 * wave(t, 2);
  canvas.save();
  canvas.translate(50, 88);
  canvas.rotate(0.05 * wave(t, 1));
  canvas.scale(1 + squeeze, 1 - squeeze);
  canvas.translate(-50, -88);
  final whole = Path()
    ..moveTo(50, 38)
    ..cubicTo(30, 26, 17, 42, 21, 60)
    ..cubicTo(24, 80, 38, 91, 50, 84)
    ..cubicTo(62, 91, 76, 80, 79, 60)
    ..cubicTo(83, 42, 70, 26, 50, 38)
    ..close();
  // two bites, a while after each other
  final bites = Path();
  if (t > 0.35) bites.addOval(Rect.fromCircle(center: const Offset(81, 50), radius: 9));
  if (t > 0.6) bites.addOval(Rect.fromCircle(center: const Offset(79, 63), radius: 8.5));
  final apple = Path.combine(PathOperation.difference, whole, bites);
  canvas.drawPath(apple, fillP(const Color(0xFFD9534F)));
  canvas.drawPath(apple, strokeP(c.ink, 2.6));
  canvas.drawArc(const Rect.fromLTRB(28, 42, 48, 66), math.pi, 1.1, false, strokeP(Colors.white.withValues(alpha: 0.75), 3));
  canvas.drawPath(
      Path()
        ..moveTo(50, 39)
        ..quadraticBezierTo(50, 28, 55, 20),
      strokeP(_wood, 3.4));
  leafMark(canvas, const Offset(53, 28), -0.35 + 0.14 * wave(t, 2), 20, c.ink);
  canvas.restore();
  doneSparkles(canvas, done, c.accent);
}

/// The medicine on time: a capsule, and a clock's hand going round to it.
void capsulePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  canvas.drawCircle(const Offset(50, 52), 41, fillP(Colors.white));
  canvas.drawCircle(const Offset(50, 52), 41, strokeP(c.ink, 2.6));
  for (var i = 0; i < 12; i++) {
    final a = Offset.fromDirection(i * math.pi / 6);
    canvas.drawLine(const Offset(50, 52) + a * 34, const Offset(50, 52) + a * 37, strokeP(c.accent, i % 3 == 0 ? 3.4 : 1.8));
  }
  canvas.drawArc(const Rect.fromLTRB(16, 18, 84, 86), -math.pi / 2, 2 * math.pi * math.max(ease(t), done), false,
      strokeP(c.accent.withValues(alpha: 0.35), 5));
  _placed(canvas, Offset(50, 52 + 1.5 * wave(t, 2)), -0.6 + 0.16 * wave(t, 2), () {
    final body = RRect.fromRectAndRadius(const Rect.fromLTRB(-24, -10, 24, 10), const Radius.circular(10));
    canvas.save();
    canvas.clipPath(Path()..addRRect(body));
    canvas.drawRect(const Rect.fromLTRB(-24, -10, 0, 10), fillP(const Color(0xFFDC5B62)));
    canvas.drawRect(const Rect.fromLTRB(0, -10, 24, 10), fillP(_cream));
    canvas.restore();
    canvas.drawRRect(body, strokeP(c.ink, 2.4));
    canvas.drawLine(const Offset(0, -10), const Offset(0, 10), strokeP(c.ink, 1.8));
    canvas.drawLine(const Offset(-16, -5), const Offset(-7, -5), strokeP(Colors.white, 2.6));
  });
  doneSparkles(canvas, done, c.accent);
}

/// Away from the phone: it's put to bed in a drawer, and dims.
void phoneAwayPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  final down = math.max(ease(pingPong(t)), done);
  _plate(canvas, c);
  _placed(canvas, Offset(50, 40 + 20 * down), 0.05 * wave(t, 2) * (1 - down), () {
    final body = RRect.fromRectAndRadius(const Rect.fromLTRB(-15, -30, 15, 28), const Radius.circular(5));
    canvas.drawRRect(body, fillP(const Color(0xFF3D4654)));
    canvas.drawRRect(body, strokeP(c.ink, 2.2));
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-11.5, -24, 11.5, 23), const Radius.circular(2)),
        fillP(Color.lerp(const Color(0xFFBFE3F2), const Color(0xFF55617A), down)!));
    for (final x in const [-5.5, 5.5]) {
      // awake, then asleep
      down < 0.6
          ? canvas.drawCircle(Offset(x, -8), 2, fillP(c.ink))
          : canvas.drawArc(Rect.fromCenter(center: Offset(x, -9), width: 6, height: 5), 0.1, math.pi - 0.2, false, strokeP(Colors.white, 1.7));
    }
  });
  final box = Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(14, 66, 86, 93), const Radius.circular(4)));
  canvas.drawPath(box, fillP(_wood));
  canvas.drawPath(box, strokeP(c.ink, 2.4));
  heartMark(canvas, const Offset(50, 79), 6, _cream, c.ink);
  doneSparkles(canvas, done, c.accent);
}

/// Giving: a coin drops into the box, and a heart comes out of it.
void givingPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  _plate(canvas, c);
  final fall = (t / 0.42).clamp(0.0, 1.0), out = ((t - 0.46) / 0.5).clamp(0.0, 1.0);
  if (fall < 1) {
    final at = Offset(50, 14 + 40 * fall * fall);
    canvas.drawCircle(at, 9, fillP(_gold));
    canvas.drawCircle(at, 9, strokeP(c.ink, 2));
    canvas.drawCircle(at, 5, strokeP(const Color(0xFF8E6420), 1.4));
  }
  if (out > 0 && out < 1) heartMark(canvas, Offset(50 + 4 * wave(out, 1), 50 - 32 * ease(out)), 4 + 7 * math.sin(out * math.pi), const Color(0xFFDC5B62), c.ink);
  final box = RRect.fromRectAndRadius(const Rect.fromLTRB(22, 52, 78, 92), const Radius.circular(5));
  canvas.drawRRect(box, fillP(c.accent));
  canvas.drawRRect(box, strokeP(c.ink, 2.6));
  final lid = RRect.fromRectAndRadius(const Rect.fromLTRB(18, 48, 82, 58), const Radius.circular(3));
  canvas.drawRRect(lid, fillP(Color.lerp(c.accent, Colors.white, 0.35)!));
  canvas.drawRRect(lid, strokeP(c.ink, 2.2));
  canvas.drawLine(const Offset(40, 53), const Offset(60, 53), strokeP(c.ink, 3.4));
  heartMark(canvas, const Offset(50, 74), 9, _cream);
  doneSparkles(canvas, done, c.accent);
}

/// A plant that's looked after: watered, it stands up and flowers.
void plantPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  final well = math.max(ease(pingPong(t)), done);
  _plate(canvas, c);
  for (var i = 0; i < 4; i++) {
    final k = (t * 3 + i / 4) % 1;
    canvas.drawLine(Offset(30 + i * 13.0, 12 + 44 * k), Offset(29 + i * 13.0, 17 + 44 * k), strokeP(_sky.withValues(alpha: math.sin(k * math.pi) * (1 - done)), 2.6));
  }
  final top = Offset(50 + 12 * (1 - well) + wave(t, 2), 36 + 8 * (1 - well));
  canvas.drawPath(
      Path()
        ..moveTo(50, 70)
        ..quadraticBezierTo(48, 52, top.dx, top.dy),
      strokeP(const Color(0xFF55824F), 3.4));
  leafMark(canvas, const Offset(49.5, 62), -2.6 + 0.6 * (1 - well) * -1, 19, c.ink);
  leafMark(canvas, const Offset(49.5, 57), -0.6 + 0.6 * (1 - well), 19, c.ink);
  flowerMark(canvas, top, 6 + 6 * well, _rose, c.ink);
  final pot = Path()
    ..moveTo(32, 68)
    ..lineTo(68, 68)
    ..lineTo(63, 93)
    ..lineTo(37, 93)
    ..close();
  canvas.drawPath(pot, fillP(const Color(0xFFC9764D)));
  canvas.drawPath(pot, strokeP(c.ink, 2.4));
  final rim = RRect.fromRectAndRadius(const Rect.fromLTRB(29, 65, 71, 73), const Radius.circular(3));
  canvas.drawRRect(rim, fillP(const Color(0xFFDB8B61)));
  canvas.drawRRect(rim, strokeP(c.ink, 2.2));
  doneSparkles(canvas, done, c.accent);
}

/// Caring for the skin: a jar of cream, a swirl, and a small shine.
void creamPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  _plate(canvas, c);
  final swirl = Path()
    ..moveTo(26, 52)
    ..quadraticBezierTo(24, 40, 40, 39)
    ..quadraticBezierTo(38, 28, 52, 27)
    ..quadraticBezierTo(52 + 3 * wave(t, 1), 18, 60, 15 + wave(t, 2))
    ..quadraticBezierTo(62, 26, 63, 31)
    ..quadraticBezierTo(76, 34, 71, 42)
    ..quadraticBezierTo(80, 45, 74, 52)
    ..close();
  canvas.drawPath(swirl, fillP(Colors.white));
  canvas.drawPath(swirl, strokeP(c.ink, 2.2));
  canvas.drawArc(const Rect.fromLTRB(36, 30, 68, 46), 0.5, 1.8, false, strokeP(c.accent.withValues(alpha: 0.6), 2));
  final jar = RRect.fromRectAndRadius(const Rect.fromLTRB(20, 56, 80, 90), const Radius.circular(9));
  canvas.drawRRect(jar, fillP(c.accent));
  canvas.drawRRect(jar, strokeP(c.ink, 2.6));
  final rim = RRect.fromRectAndRadius(const Rect.fromLTRB(17, 50, 83, 60), const Radius.circular(4));
  canvas.drawRRect(rim, fillP(_cream));
  canvas.drawRRect(rim, strokeP(c.ink, 2.2));
  flowerMark(canvas, const Offset(50, 75), 8.5, _cream, c.ink);
  for (final (i, at) in const [Offset(86, 28), Offset(16, 34)].indexed) {
    final r = 5.5 * wave(t, 1, i / 2).abs();
    canvas.drawLine(at - Offset(r, 0), at + Offset(r, 0), strokeP(_gold, 2.4));
    canvas.drawLine(at - Offset(0, r), at + Offset(0, r), strokeP(_gold, 2.4));
  }
  doneSparkles(canvas, done, c.accent);
}

/// A day without smoking: two lungs breathing, green again.
void breathPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = _onLight(canvas, c);
  _plate(canvas, c);
  final air = 0.5 - 0.5 * math.cos(t * 2 * math.pi * 2);
  canvas.drawPath(
      Path()
        ..moveTo(50, 14)
        ..lineTo(50, 38)
        ..moveTo(50, 38)
        ..quadraticBezierTo(48, 46, 38, 50)
        ..moveTo(50, 38)
        ..quadraticBezierTo(52, 46, 62, 50),
      strokeP(c.ink, 4));
  for (final side in const [-1.0, 1.0]) {
    canvas.save();
    canvas.translate(50, 60);
    canvas.scale(side * (1 + 0.07 * air), 1 + 0.05 * air);
    final lung = Path()
      ..moveTo(8, -18)
      ..cubicTo(20, -36, 38, -10, 37, 16)
      ..cubicTo(36, 32, 20, 28, 9, 20)
      ..quadraticBezierTo(5, 2, 8, -18)
      ..close();
    canvas.drawPath(lung, fillP(Color.lerp(const Color(0xFFE9A5A0), _rose, air)!));
    canvas.drawPath(lung, strokeP(c.ink, 2.4));
    leafMark(canvas, const Offset(15, 12), -0.9, 13 + 5 * math.max(air, done), c.ink);
    canvas.restore();
  }
  doneSparkles(canvas, done, c.accent);
}
