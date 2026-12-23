import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../logic/coach_look.dart';
import 'base.dart';
import 'figures.dart';

// The areas of the day, drawn warm: people like the coach where someone does
// something, and one dear object everywhere else.

const _skin = Color(0xFFDFA277), _wood = Color(0xFF9C6B3C), _gold = Color(0xFFE9B44C), _leaf = Color(0xFF6E9B6A), _rose = Color(0xFFE58A9B);
const _noLight = Color(0x00FFFFFF);

FigureStyle _style(bool her) => her ? FigureStyle.woman : FigureStyle.man;

void heartMark(Canvas canvas, Offset at, double r, Color color, [Color? line]) {
  final heart = Path()
    ..moveTo(at.dx, at.dy + r)
    ..cubicTo(at.dx - r * 1.9, at.dy - r * 0.25, at.dx - r * 0.95, at.dy - r * 1.45, at.dx, at.dy - r * 0.45)
    ..cubicTo(at.dx + r * 0.95, at.dy - r * 1.45, at.dx + r * 1.9, at.dy - r * 0.25, at.dx, at.dy + r)
    ..close();
  canvas.drawPath(heart, fillP(color));
  if (line != null) canvas.drawPath(heart, strokeP(line, 1.8));
}

/// A small open flower.
void flowerMark(Canvas canvas, Offset at, double r, Color petals, Color line) {
  if (r <= 0.3) return;
  for (var i = 0; i < 5; i++) {
    final a = i * 2 * math.pi / 5 - math.pi / 2;
    final petal = at + Offset(math.cos(a), math.sin(a)) * r * 0.72;
    canvas.drawCircle(petal, r * 0.58, fillP(petals));
    canvas.drawCircle(petal, r * 0.58, strokeP(line, 1.1));
  }
  canvas.drawCircle(at, r * 0.42, fillP(_gold));
}

void leafMark(Canvas canvas, Offset from, double angle, double length, Color line) {
  canvas.save();
  canvas.translate(from.dx, from.dy);
  canvas.rotate(angle);
  final leaf = Path()
    ..moveTo(0, 0)
    ..quadraticBezierTo(length * 0.5, -length * 0.42, length, 0)
    ..quadraticBezierTo(length * 0.5, length * 0.42, 0, 0)
    ..close();
  canvas.drawPath(leaf, fillP(_leaf));
  canvas.drawPath(leaf, strokeP(line, 1.2));
  canvas.restore();
}

/// Prayer: hands raised on a mat, under a lit arch.
IlloPainterFn prayingPainter({required bool her}) {
  final who = coachPainter(_style(her), mood: CoachMood.dua, sky: _noLight, full: true);
  return (canvas, size, t, done, c) {
    final arch = Path()
      ..moveTo(16, 92)
      ..lineTo(16, 42)
      ..quadraticBezierTo(18, 18, 50, 3)
      ..quadraticBezierTo(82, 18, 84, 42)
      ..lineTo(84, 92)
      ..close();
    canvas.drawPath(arch, fillP(Color.lerp(c.accent, const Color(0xFFFFF6E0), 0.76 - 0.1 * done)!));
    canvas.drawPath(arch, strokeP(c.accent, 2.6));
    final mat = Path()
      ..moveTo(20, 88)
      ..lineTo(80, 88)
      ..lineTo(90, 98)
      ..lineTo(10, 98)
      ..close();
    canvas.drawPath(mat, fillP(c.accent));
    canvas.drawLine(const Offset(19, 95), const Offset(81, 95), strokeP(_gold, 1.6));
    who(canvas, size, t, done, c);
  };
}

/// The Quran open on its stand, a page breathing, and light over it.
void mushafPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final light = 0.5 + 0.2 * wave(t, 2) + 0.3 * done;
  canvas.drawCircle(const Offset(50, 40), 36, fillP(_gold.withValues(alpha: 0.2 * light + 0.06)));
  for (var i = 0; i < 7; i++) {
    final a = -math.pi / 2 + (i - 3) * 0.36, far = 37 + 4 * wave(t, 2, i / 7);
    canvas.drawLine(Offset(50 + math.cos(a) * 28, 40 + math.sin(a) * 28), Offset(50 + math.cos(a) * far, 40 + math.sin(a) * far),
        strokeP(_gold.withValues(alpha: light.clamp(0.0, 1.0)), 2.6));
  }
  // the stand
  for (final side in const [-1.0, 1.0]) {
    final leg = Path()
      ..moveTo(50 + side * 26, 95)
      ..lineTo(50 + side * 17, 95)
      ..lineTo(50 - side * 27, 63)
      ..lineTo(50 - side * 18, 61)
      ..close();
    canvas.drawPath(leg, fillP(_wood));
    canvas.drawPath(leg, strokeP(c.ink, 1.8));
  }
  final lift = 2.2 * wave(t, 1);
  Path half(double side, double out, double top, double drop, double up) => Path()
    ..moveTo(50, 38 + drop)
    ..quadraticBezierTo(50 + side * 18, 24 + drop - up, 50 + side * out, top - up)
    ..lineTo(50 + side * out, top + 34 - up)
    ..quadraticBezierTo(50 + side * 18, 60 + drop - up, 50, 72 + drop)
    ..close();
  // the green cover shows around the pages
  for (final side in const [-1.0, 1.0]) {
    final cover = half(side, 43, 33, 4, 0);
    canvas.drawPath(cover, fillP(c.accent));
    canvas.drawPath(cover, strokeP(c.ink, 2));
  }
  for (final side in const [-1.0, 1.0]) {
    final up = side > 0 ? lift : 0.0;
    final page = half(side, 38, 30, 0, up);
    canvas.drawPath(page, fillP(const Color(0xFFFFFBEF)));
    canvas.drawPath(page, strokeP(c.ink, 1.8));
    // a golden frame and lines, never letters
    canvas.save();
    canvas.translate(50, 0);
    canvas.scale(side, 1);
    final frame = Path()
      ..moveTo(7, 41)
      ..quadraticBezierTo(19, 32 - up, 32, 34.5 - up)
      ..lineTo(32, 57 - up)
      ..quadraticBezierTo(19, 56 - up, 7, 64);
    canvas.drawPath(frame, strokeP(_gold, 1.6));
    for (var i = 0; i < 3; i++) {
      canvas.drawPath(
          Path()
            ..moveTo(12, 46.0 + i * 5.4)
            ..quadraticBezierTo(20, 40.5 + i * 5.4 - up, 28, 40.5 + i * 5.4 - up),
          strokeP(c.ink.withValues(alpha: 0.45), 1.4));
    }
    canvas.restore();
  }
  // the ribbon
  final sway = 2 * wave(t, 1.5);
  canvas.drawPath(
      Path()
        ..moveTo(50, 70)
        ..quadraticBezierTo(52, 78, 50 + sway, 87),
      strokeP(const Color(0xFFC8574B), 3));
  doneSparkles(canvas, done, _gold);
}

/// The gaze lowered: as the lid comes down, the heart under it fills with light.
void loweredGazePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final down = math.max(ease(((pingPong(t) - 0.12) / 0.6).clamp(0.0, 1.0)), done);
  const corner = Offset(10, 36), other = Offset(90, 36);
  Path eye() => Path()
    ..moveTo(corner.dx, corner.dy)
    ..quadraticBezierTo(50, 0, other.dx, other.dy)
    ..quadraticBezierTo(50, 62, corner.dx, corner.dy)
    ..close();
  canvas.save();
  canvas.clipPath(eye());
  canvas.drawPath(eye(), fillP(const Color(0xFFFFFDF7)));
  final look = Offset(50, 33 + 9 * down);
  canvas.drawCircle(look, 13.5, fillP(const Color(0xFF8C5A33)));
  canvas.drawCircle(look, 6.5, fillP(c.ink));
  canvas.drawCircle(look + const Offset(-4, -4.5), 2.4, fillP(Colors.white));
  canvas.restore();
  // the upper lid, from open to almost closed
  final edge = 10.0 + 36 * down;
  final lid = Path()
    ..moveTo(corner.dx, corner.dy)
    ..quadraticBezierTo(50, 0, other.dx, other.dy)
    ..quadraticBezierTo(50, edge, corner.dx, corner.dy)
    ..close();
  canvas.drawPath(lid, fillP(_skin));
  canvas.drawPath(eye(), strokeP(c.ink, 2.2));
  canvas.drawPath(
      Path()
        ..moveTo(corner.dx, corner.dy)
        ..quadraticBezierTo(50, edge, other.dx, other.dy),
      strokeP(c.ink, 3));
  for (var i = 0; i < 5; i++) {
    final k = 0.18 + i * 0.16;
    final x = (1 - k) * (1 - k) * corner.dx + 2 * k * (1 - k) * 50 + k * k * other.dx;
    final y = (1 - k) * (1 - k) * corner.dy + 2 * k * (1 - k) * edge + k * k * other.dy;
    canvas.drawLine(Offset(x, y), Offset(x + (i - 2) * 1.8, y + 3 + 5 * down), strokeP(c.ink, 2));
  }
  // the light goes to the heart
  final beat = 1 + 0.05 * wave(t, 3) * down;
  canvas.drawCircle(const Offset(50, 80), 19, fillP(_gold.withValues(alpha: 0.34 * down)));
  for (var i = 0; i < 6; i++) {
    final a = math.pi + (i + 0.5) * math.pi / 6;
    for (final flip in const [1.0, -1.0]) {
      if (flip < 0 && (i == 2 || i == 3)) continue;
      canvas.drawLine(Offset(50 + math.cos(a) * 18, 80 + flip * math.sin(a) * 15), Offset(50 + math.cos(a) * (18 + 7 * down), 80 + flip * math.sin(a) * (15 + 5 * down)),
          strokeP(_gold.withValues(alpha: down), 2.2));
    }
  }
  heartMark(canvas, const Offset(50, 80), 10.5 * beat, Color.lerp(const Color(0xFFE9E1F0), c.accent, down)!, c.ink);
  doneSparkles(canvas, done, _gold);
}

/// The hijab: a woman in it, with flowers opening around her.
final IlloPainterFn hijabBloomPainter = () {
  final who = coachPainter(FigureStyle.woman, mood: CoachMood.calm, look: const CoachLook(person: 1, headColor: 6, clothes: 6), sky: const Color(0xFFFBE4E8), close: true);
  const at = [Offset(11, 72), Offset(24, 90), Offset(89, 72), Offset(76, 90), Offset(9, 40), Offset(91, 40)];
  return (Canvas canvas, Size size, double t, double done, IlloColors c) {
    who(canvas, size, t, done, c);
    for (final (i, o) in at.indexed) {
      final open = math.max(0.72 + 0.28 * wave(t, 1, i / 6), done);
      leafMark(canvas, o, i.isEven ? 0.7 : 2.4, 10, c.ink);
      flowerMark(canvas, o, (i < 4 ? 7.2 : 5.2) * open, i % 3 == 1 ? const Color(0xFFFFF3E8) : (i % 3 == 0 ? _rose : const Color(0xFFF3B9A5)), c.ink);
    }
  };
}();

/// Parents: the two of them, grown old together.
final IlloPainterFn parentsPainter = () {
  final father = coachPainter(FigureStyle.man, look: const CoachLook(age: CoachAge.elder, beard: CoachBeard.full, glasses: true), sky: _noLight, full: true);
  final mother = coachPainter(FigureStyle.woman, look: const CoachLook(age: CoachAge.elder, clothes: 6), sky: _noLight, full: true);
  return (Canvas canvas, Size size, double t, double done, IlloColors c) {
    canvas.drawCircle(const Offset(50, 52), 45, fillP(Color.lerp(c.accent, Colors.white, 0.82)!));
    for (final (who, x, shift) in [(father, -21.0, 0.0), (mother, 19.0, 0.3)]) {
      canvas.save();
      canvas.translate(x, 4);
      who(canvas, size, (t + shift) % 1, 0, c);
      canvas.restore();
    }
    final beat = 1 + 0.14 * math.max(0, wave(t, 3));
    heartMark(canvas, Offset(50, 10 - 1.5 * wave(t, 1)), 6.5 * beat, const Color(0xFFDC5B62), c.ink);
    doneSparkles(canvas, done, c.accent);
  };
}();

/// Knowledge: a plant growing out of an open book, on two more.
void growingBookPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  for (final (i, colour) in const [Color(0xFFC8574B), _gold].indexed) {
    final r = RRect.fromLTRBR(18 + i * 5, 84 - i * 11, 84 - i * 3, 95 - i * 11, const Radius.circular(2.5));
    canvas.drawRRect(r, fillP(colour));
    canvas.drawRRect(r, strokeP(c.ink, 2));
    canvas.drawLine(Offset(26 + i * 5, 85 - i * 11), Offset(26 + i * 5, 94 - i * 11), strokeP(const Color(0xFFFFFBEF), 2));
  }
  // the stem, with leaves that come out one by one
  final grow = math.max(ease((t / 0.55).clamp(0.0, 1.0)) * (1 - ease(((t - 0.92) / 0.08).clamp(0.0, 1.0))), done);
  final sway = 2.4 * wave(t, 1);
  final top = Offset(50 + sway, 56 - 44 * (0.45 + 0.55 * grow));
  canvas.drawPath(
      Path()
        ..moveTo(50, 60)
        ..quadraticBezierTo(48, 40, top.dx, top.dy),
      strokeP(const Color(0xFF4F7D4F), 3));
  for (final (i, k) in const [0.25, 0.45, 0.65].indexed) {
    final out = ((grow - i * 0.2) / 0.5).clamp(0.25, 1.0);
    final from = Offset.lerp(const Offset(49.5, 58), top, k)!;
    leafMark(canvas, from, i.isEven ? -0.45 : math.pi + 0.45, 19 * out, c.ink);
  }
  flowerMark(canvas, top, 4 + 5.5 * grow, const Color(0xFF8FB3E8), c.ink);
  for (final side in const [-1.0, 1.0]) {
    final page = Path()
      ..moveTo(50, 58)
      ..quadraticBezierTo(50 + side * 18, 47, 50 + side * 39, 53)
      ..lineTo(50 + side * 39, 70)
      ..quadraticBezierTo(50 + side * 18, 64, 50, 74)
      ..close();
    canvas.drawPath(page, fillP(const Color(0xFFFFFBEF)));
    canvas.drawPath(page, strokeP(c.accent, 2.4));
    for (var i = 0; i < 2; i++) {
      canvas.drawLine(Offset(50 + side * 11, 59.5 + i * 5), Offset(50 + side * 32, 57.0 + i * 5), strokeP(c.ink.withValues(alpha: 0.4), 1.3));
    }
  }
  doneSparkles(canvas, done, c.accent);
}

/// Sport: running, in the sun.
IlloPainterFn sportPainter({required bool her}) {
  final who = coachPainter(_style(her), mood: CoachMood.run, look: CoachLook(person: her ? 2 : 3, clothes: her ? 2 : 3), sky: _noLight, full: true);
  return (canvas, size, t, done, c) {
    canvas.drawCircle(const Offset(50, 50), 44, fillP(Color.lerp(c.accent, Colors.white, 0.8)!));
    canvas.drawCircle(const Offset(82, 20), 9, fillP(_gold));
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4 + t * math.pi / 4;
      canvas.drawLine(const Offset(82, 20) + Offset(math.cos(a), math.sin(a)) * 12, const Offset(82, 20) + Offset(math.cos(a), math.sin(a)) * 16, strokeP(_gold, 2.2));
    }
    canvas.drawLine(const Offset(12, 95), const Offset(88, 95), strokeP(c.accent, 2.6));
    for (var i = 0; i < 3; i++) {
      final x = 24 - ((t * 7 + i / 3) % 1) * 14;
      canvas.drawLine(Offset(x, 52.0 + i * 13), Offset(x - 9, 52.0 + i * 13), strokeP(c.accent.withValues(alpha: 0.6), 2));
    }
    who(canvas, size, t, done, c);
  };
}

/// Water: a glass that fills, with a slice of lemon.
void glassPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final level = math.max(0.35 + 0.5 * ease(pingPong(t)), done * 0.9);
  final glass = Path()
    ..moveTo(22, 24)
    ..lineTo(78, 24)
    ..lineTo(70, 92)
    ..quadraticBezierTo(50, 97, 30, 92)
    ..close();
  canvas.drawPath(glass, fillP(const Color(0xFFF2FAFD)));
  canvas.save();
  canvas.clipPath(glass);
  final y = 93 - 66 * level, sway = 2.4 * wave(t, 3);
  canvas.drawPath(
      Path()
        ..moveTo(10, y + sway)
        ..quadraticBezierTo(35, y - 4, 50, y)
        ..quadraticBezierTo(68, y + 4, 90, y - sway)
        ..lineTo(90, 100)
        ..lineTo(10, 100)
        ..close(),
      fillP(c.accent.withValues(alpha: 0.62)));
  for (var i = 0; i < 4; i++) {
    final k = (t * 2 + i / 4) % 1;
    canvas.drawCircle(Offset(38 + i * 8 + 2 * wave(t, 2, i / 4), 90 - (90 - y) * k), 1.6 + i % 2, strokeP(Colors.white, 1.4));
  }
  canvas.restore();
  canvas.drawPath(glass, strokeP(c.ink, 2.6));
  canvas.drawLine(const Offset(33, 34), const Offset(36, 62), strokeP(Colors.white, 3));
  // the lemon sits on the rim
  const lemon = Offset(74, 24);
  canvas.drawCircle(lemon, 13, fillP(const Color(0xFFF2C53D)));
  canvas.drawCircle(lemon, 9.6, fillP(const Color(0xFFFFF0B0)));
  for (var i = 0; i < 6; i++) {
    final a = i * math.pi / 3 + 0.2;
    canvas.drawLine(lemon, lemon + Offset(math.cos(a), math.sin(a)) * 9, strokeP(const Color(0xFFF2C53D), 1.6));
  }
  canvas.drawCircle(lemon, 13, strokeP(c.ink, 2));
  // and a drop falls in
  final fall = ((t * 2) % 1) / 0.5;
  if (fall < 1) {
    final d = Offset(44, 2 + (y - 8) * ease(fall));
    final drop = Path()
      ..moveTo(d.dx, d.dy - 7)
      ..quadraticBezierTo(d.dx + 7, d.dy + 2, d.dx, d.dy + 5)
      ..quadraticBezierTo(d.dx - 7, d.dy + 2, d.dx, d.dy - 7)
      ..close();
    canvas.drawPath(drop, fillP(c.accent));
    canvas.drawPath(drop, strokeP(c.ink, 1.4));
  }
  doneSparkles(canvas, done, c.accent);
}

/// The home: swept, its window lit, and a flower at the door.
void homePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final wall = Path()
    ..moveTo(20, 48)
    ..lineTo(80, 48)
    ..lineTo(80, 94)
    ..lineTo(20, 94)
    ..close();
  canvas.drawPath(wall, fillP(const Color(0xFFFFF3DF)));
  canvas.drawPath(wall, strokeP(c.ink, 2.2));
  final roof = Path()
    ..moveTo(10, 50)
    ..lineTo(50, 14)
    ..lineTo(90, 50)
    ..close();
  canvas.drawPath(roof, fillP(c.accent));
  canvas.drawPath(roof, strokeP(c.ink, 2.4));
  heartMark(canvas, const Offset(50, 36), 5.5, const Color(0xFFFFF3DF));
  final door = Path()
    ..moveTo(28, 94)
    ..lineTo(28, 70)
    ..quadraticBezierTo(37, 58, 46, 70)
    ..lineTo(46, 94)
    ..close();
  canvas.drawPath(door, fillP(_wood));
  canvas.drawPath(door, strokeP(c.ink, 1.8));
  final lit = 0.65 + 0.35 * math.max(wave(t, 2), done);
  const window = Rect.fromLTRB(54, 60, 72, 77);
  canvas.drawRect(window, fillP(Color.lerp(const Color(0xFFFFF3DF), _gold, lit)!));
  canvas.drawRect(window, strokeP(c.ink, 1.8));
  canvas.drawLine(const Offset(63, 60), const Offset(63, 77), strokeP(c.ink, 1.3));
  // the broom, leaning and sweeping a little
  canvas.save();
  canvas.translate(88, 44);
  canvas.rotate(0.12 + 0.1 * wave(t, 3));
  canvas.drawLine(Offset.zero, const Offset(0, 34), strokeP(_wood, 3.6));
  final brush = Path()
    ..moveTo(-4, 33)
    ..lineTo(4, 33)
    ..lineTo(10, 51)
    ..lineTo(-10, 51)
    ..close();
  canvas.drawPath(brush, fillP(_gold));
  canvas.drawPath(brush, strokeP(c.ink, 1.6));
  canvas.restore();
  leafMark(canvas, const Offset(15, 90), -1.1, 11, c.ink);
  flowerMark(canvas, Offset(14 + wave(t, 1), 76), 6, _rose, c.ink);
  doneSparkles(canvas, done, c.accent);
}

/// The two of them: two cups side by side, and their steam is a heart.
void togetherPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  canvas.drawCircle(const Offset(50, 52), 45, fillP(Color.lerp(c.accent, Colors.white, 0.84)!));
  final beat = 1 + 0.07 * wave(t, 3);
  for (final side in const [-1.0, 1.0]) {
    canvas.drawPath(
        Path()
          ..moveTo(50 + side * 19, 55)
          ..quadraticBezierTo(50 + side * (27 + 2 * wave(t, 2)), 45, 50 + side * 13, 39),
        strokeP(c.accent.withValues(alpha: 0.55), 2.2));
  }
  heartMark(canvas, Offset(50, 28 - 2 * wave(t, 1)), 12 * beat, const Color(0xFFDC5B62), c.ink);
  for (final (side, colour) in const [(-1.0, Color(0xFF6F93B8)), (1.0, _rose)]) {
    final x = 50 + side * 20;
    canvas.drawOval(Rect.fromCenter(center: Offset(x + side * 15, 71), width: 13, height: 15), strokeP(c.ink, 3));
    final cup = Path()
      ..moveTo(x - 15, 60)
      ..lineTo(x + 15, 60)
      ..quadraticBezierTo(x + 14, 86, x, 87)
      ..quadraticBezierTo(x - 14, 86, x - 15, 60)
      ..close();
    canvas.drawPath(cup, fillP(colour));
    canvas.drawPath(cup, strokeP(c.ink, 2.2));
    canvas.drawOval(Rect.fromCenter(center: Offset(x, 60), width: 30, height: 7), fillP(const Color(0xFF9A5A33)));
    canvas.drawOval(Rect.fromCenter(center: Offset(x, 60), width: 30, height: 7), strokeP(c.ink, 2));
  }
  canvas.drawLine(const Offset(12, 90), const Offset(88, 90), strokeP(_wood, 3.2));
  doneSparkles(canvas, done, c.accent);
}
