import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'base.dart';
import 'pack_icons.dart' show onLight, placed, plate;

// What can hold someone back: one small scene for each, none of them scolding.

const _cream = Color(0xFFFFF6E6), _wood = Color(0xFF9C6B3C), _rose = Color(0xFFE58A9B);

void _shape(Canvas canvas, Path path, Color fill, Color ink, [double w = 2.2]) {
  canvas.drawPath(path, fillP(fill));
  canvas.drawPath(path, strokeP(ink, w));
}

Path _cloud(Offset at, double k) => Path()
  ..moveTo(at.dx - 24 * k, at.dy + 9 * k)
  ..quadraticBezierTo(at.dx - 33 * k, at.dy - 5 * k, at.dx - 17 * k, at.dy - 8 * k)
  ..quadraticBezierTo(at.dx - 10 * k, at.dy - 24 * k, at.dx + 5 * k, at.dy - 14 * k)
  ..quadraticBezierTo(at.dx + 21 * k, at.dy - 20 * k, at.dx + 21 * k, at.dy - 5 * k)
  ..quadraticBezierTo(at.dx + 34 * k, at.dy - 1 * k, at.dx + 25 * k, at.dy + 9 * k)
  ..close();

/// Tired: a pillow under a moon, breathing slowly.
void pillowPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  final puff = 1.6 * wave(t, 1);
  Path pillow(double x, double y, double w, double h) => Path()
    ..moveTo(x, y)
    ..quadraticBezierTo(x + w / 2, y - 6 - puff, x + w, y)
    ..quadraticBezierTo(x + w - 4, y + h / 2, x + w, y + h)
    ..quadraticBezierTo(x + w / 2, y + h + 4, x, y + h)
    ..quadraticBezierTo(x + 4, y + h / 2, x, y)
    ..close();
  _shape(canvas, pillow(14, 62, 72, 24), const Color(0xFF8FA6D8), c.ink, 2.4);
  _shape(canvas, pillow(22, 42, 58, 22), _cream, c.ink, 2.4);
  for (final x in const [36.0, 51.0, 66.0]) {
    canvas.drawCircle(Offset(x, 53 - puff * 0.5), 2.4, fillP(_rose));
  }
  for (var i = 0; i < 3; i++) {
    final u = (t + i / 3) % 1, k = 3.5 + u * 5, at = Offset(58 + u * 20, 36 - u * 24);
    canvas.drawPath(
        Path()
          ..moveTo(at.dx - k / 2, at.dy - k / 2)
          ..lineTo(at.dx + k / 2, at.dy - k / 2)
          ..lineTo(at.dx - k / 2, at.dy + k / 2)
          ..lineTo(at.dx + k / 2, at.dy + k / 2),
        strokeP(c.ink.withValues(alpha: math.sin(u * math.pi)), 2.2));
  }
}

/// Too much on: a leaning pile of papers, and an alarm clock on top.
void papersPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  final lean = 1.6 * wave(t, 1);
  const sheets = [Color(0xFFF2C66B), _cream, Color(0xFF9CC7DA), _cream, Color(0xFFF0A79B)];
  for (final (i, color) in sheets.indexed) {
    placed(canvas, Offset(50 + (i.isEven ? -3.0 : 4.0) + lean * i / 4, 86 - i * 8.5), (i.isEven ? 0.05 : -0.06), () {
      final r = RRect.fromRectAndRadius(const Rect.fromLTRB(-28, -5, 28, 5), const Radius.circular(2));
      canvas.drawRRect(r, fillP(color));
      canvas.drawRRect(r, strokeP(c.ink, 2));
      canvas.drawLine(const Offset(-20, 0), const Offset(6, 0), strokeP(c.ink.withValues(alpha: 0.3), 1.6));
    });
  }
  final ring = math.sin(t * math.pi * 12) * (t < 0.4 ? 0.09 : 0);
  placed(canvas, Offset(50 + lean, 30), ring, () {
    canvas.drawLine(const Offset(-8, 13), const Offset(-12, 18), strokeP(c.ink, 3));
    canvas.drawLine(const Offset(8, 13), const Offset(12, 18), strokeP(c.ink, 3));
    for (final x in const [-10.0, 10.0]) {
      canvas.drawCircle(Offset(x, -13), 5.4, fillP(const Color(0xFFD95F4F)));
      canvas.drawCircle(Offset(x, -13), 5.4, strokeP(c.ink, 2));
    }
    canvas.drawCircle(Offset.zero, 15.5, fillP(const Color(0xFFD95F4F)));
    canvas.drawCircle(Offset.zero, 15.5, strokeP(c.ink, 2.4));
    canvas.drawCircle(Offset.zero, 11, fillP(_cream));
    canvas.drawLine(Offset.zero, const Offset(0, -7.5), strokeP(c.ink, 2.2));
    canvas.drawLine(Offset.zero, const Offset(5.4, 3), strokeP(c.ink, 2.2));
  });
}

/// Worried: a cloud with rain, and the sun waiting behind it.
void worryPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  const sun = Offset(68, 32);
  for (var i = 0; i < 9; i++) {
    final a = Offset.fromDirection(i * math.pi * 2 / 9 + 0.1 * wave(t, 1));
    canvas.drawLine(sun + a * 16, sun + a * 21, strokeP(const Color(0xFFF2B84B), 3));
  }
  canvas.drawCircle(sun, 12.5, fillP(const Color(0xFFFFD25E)));
  canvas.drawCircle(sun, 12.5, strokeP(c.ink, 2.2));
  _shape(canvas, _cloud(Offset(46 + 1.6 * wave(t, 1), 50), 1.12), const Color(0xFF9FB2CC), c.ink, 2.4);
  for (var i = 0; i < 5; i++) {
    final u = (t * 2 + i * 0.37) % 1, x = 26.0 + i * 10, y = 65 + u * 20;
    canvas.drawLine(Offset(x, y), Offset(x - 2, y + 6), strokeP(const Color(0xFF4E8FC0).withValues(alpha: math.sin(u * math.pi)), 2.8));
  }
}

/// Sad: a heart with a plaster on it, still beating.
void mendedHeartPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  final k = 1 + 0.035 * wave(t, 2);
  canvas.save();
  canvas.translate(50, 53);
  canvas.scale(k);
  final heart = Path()
    ..moveTo(0, 30)
    ..cubicTo(-46, 2, -30, -32, -9, -24)
    ..quadraticBezierTo(-2, -21, 0, -13)
    ..quadraticBezierTo(2, -21, 9, -24)
    ..cubicTo(30, -32, 46, 2, 0, 30)
    ..close();
  _shape(canvas, heart, const Color(0xFFDF6B76), c.ink, 2.6);
  canvas.drawPath(
      Path()
        ..moveTo(-21, -9)
        ..quadraticBezierTo(-20, -16, -13, -17),
      strokeP(Colors.white.withValues(alpha: 0.8), 3));
  placed(canvas, const Offset(5, 1), -0.6, () {
    final r = RRect.fromRectAndRadius(const Rect.fromLTRB(-17, -6, 17, 6), const Radius.circular(6));
    canvas.drawRRect(r, fillP(const Color(0xFFF3C99C)));
    canvas.drawRRect(r, strokeP(c.ink, 2));
    canvas.drawRect(const Rect.fromLTRB(-6, -5, 6, 5), fillP(_cream));
    for (final x in const [-12.0, 12.0]) {
      canvas.drawCircle(Offset(x, 0), 1.1, fillP(c.ink));
    }
  });
  canvas.restore();
}

/// Alone: a bench under a tree, with one cup, and room for another.
void benchPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  final sway = 1.4 * wave(t, 1);
  canvas.drawLine(const Offset(24, 86), Offset(25 + sway * 0.3, 44), strokeP(_wood, 5.5));
  for (final (at, r) in [(Offset(17 + sway, 36), 12.0), (Offset(35 + sway, 33), 12.5), (Offset(26 + sway, 23), 13.5)]) {
    canvas.drawCircle(at, r, fillP(const Color(0xFF8DB580)));
    canvas.drawCircle(at, r, strokeP(c.ink, 1.8));
  }
  for (final x in const [42.0, 80.0]) {
    canvas.drawLine(Offset(x, 48), Offset(x, 88), strokeP(c.ink, 3.4));
  }
  for (final y in const [52.0, 60.0, 72.0]) {
    canvas.drawLine(Offset(37, y), Offset(86, y), strokeP(c.ink, 6.6));
    canvas.drawLine(Offset(37, y), Offset(86, y), strokeP(const Color(0xFFC48A52), 3.8));
  }
  _shape(canvas, Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(66, 60, 77, 70), const Radius.circular(3))), _cream, c.ink, 1.8);
  final u = t;
  canvas.drawPath(
      Path()
        ..moveTo(71, 57 - u * 6)
        ..quadraticBezierTo(74, 53 - u * 6, 71, 49 - u * 6),
      strokeP(c.ink.withValues(alpha: 0.6 * math.sin(u * math.pi)), 1.8));
  // a leaf coming down where someone could sit
  placed(canvas, Offset(48 + 4 * wave(t, 1.0), 30 + 36 * t), wave(t, 2) * 0.8, () {
    _shape(canvas, Path()..addOval(const Rect.fromLTRB(-4.5, -2.4, 4.5, 2.4)), const Color(0xFFE9A94B), c.ink, 1.2);
  });
}

/// Afraid it won't be good: a sheet with one wobbly line, and crumpled tries.
void crumpledPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  placed(canvas, const Offset(45, 46), -0.08, () {
    _shape(canvas, Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-23, -30, 23, 30), const Radius.circular(3))), Colors.white, c.ink, 2.4);
    for (final y in const [-16.0, -4.0, 8.0, 20.0]) {
      canvas.drawLine(Offset(-17, y), Offset(17, y), strokeP(const Color(0xFFA9C6DD), 1.4));
    }
    final on = (t * 1.6).clamp(0.05, 1.0), line = Path()..moveTo(-16, -18);
    for (var x = 0.0; x <= 30 * on; x += 1.5) {
      line.lineTo(-16 + x, -18 + 2.6 * math.sin(x * 0.75));
    }
    canvas.drawPath(line, strokeP(c.accent, 2.8));
    placed(canvas, Offset(-16 + 30 * on, -18), 0.6, () {
      _shape(canvas, Path()..addRect(const Rect.fromLTRB(-3, -27, 3, -6)), const Color(0xFFF2B84B), c.ink, 1.8);
      _shape(canvas, Path()..addPolygon(const [Offset(-3, -6), Offset(3, -6), Offset(0, 0)], true), _cream, c.ink, 1.6);
    });
  });
  for (final (at, r, turn) in const [(Offset(74, 78), 12.0, 0.2), (Offset(52, 86), 8.0, 1.1)]) {
    placed(canvas, at, turn, () {
      final ball = Path()..moveTo(r, 0);
      for (var i = 1; i < 9; i++) {
        final a = Offset.fromDirection(i * math.pi * 2 / 9) * (i.isEven ? r : r * 0.8);
        ball.lineTo(a.dx, a.dy);
      }
      _shape(canvas, ball..close(), _cream, c.ink, 2);
      canvas.drawLine(Offset(-r * 0.5, -r * 0.3), Offset(r * 0.2, r * 0.1), strokeP(c.ink.withValues(alpha: 0.5), 1.4));
      canvas.drawLine(Offset(r * 0.2, r * 0.1), Offset(0, r * 0.55), strokeP(c.ink.withValues(alpha: 0.5), 1.4));
    });
  }
}

/// Fasting days: a plate of dates under a thin moon.
void datesPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  final moon = Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: const Offset(66, 28), radius: 14)),
      Path()..addOval(Rect.fromCircle(center: const Offset(72, 24), radius: 12.5)));
  _shape(canvas, moon, const Color(0xFFF2C24F), c.ink, 2);
  sparkle(canvas, const Offset(34, 26), 4 + 1.4 * wave(t, 1), const Color(0xFFE0A93A));
  sparkle(canvas, const Offset(80, 46), 3 + 1.2 * wave(t, 1, 0.5), const Color(0xFFE0A93A));
  for (final (x, y, a) in const [(34.0, 64.0, 0.3), (50.0, 62.0, -0.2), (66.0, 64.0, 0.2), (42.0, 54.0, -0.3), (58.0, 53.0, 0.4)]) {
    placed(canvas, Offset(x, y), a, () {
      _shape(canvas, Path()..addOval(const Rect.fromLTRB(-9.5, -6, 9.5, 6)), const Color(0xFF8A4B2D), c.ink, 2);
      canvas.drawLine(const Offset(-5, -2), const Offset(3, -2.6), strokeP(const Color(0xFFD79A6B), 1.8));
    });
  }
  _shape(
      canvas,
      Path()
        ..moveTo(16, 68)
        ..lineTo(84, 68)
        ..quadraticBezierTo(78, 86, 58, 86)
        ..lineTo(42, 86)
        ..quadraticBezierTo(22, 86, 16, 68)
        ..close(),
      const Color(0xFF4F9C95),
      c.ink,
      2.4);
  canvas.drawLine(const Offset(26, 75), const Offset(74, 75), strokeP(_cream, 2.4));
}
