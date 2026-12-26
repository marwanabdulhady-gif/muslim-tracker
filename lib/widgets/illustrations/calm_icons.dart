import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'base.dart';
import 'habit_icons.dart' show heartMark;
import 'pack_icons.dart' show onLight, placed, plate;

const _cream = Color(0xFFFFF6E6), _wood = Color(0xFF9C6B3C);

void _shape(Canvas canvas, Path path, Color fill, Color ink, [double w = 2.4]) {
  canvas.drawPath(path, fillP(fill));
  canvas.drawPath(path, strokeP(ink, w));
}

/// Anger: a kettle on the boil, its lid rattling, that settles once it's done.
void kettlePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  final boil = 1 - done.clamp(0.0, 1.0), shake = math.sin(t * math.pi * 24) * 0.8 * boil;
  // the flame under it
  for (final (x, h) in const [(38.0, 8.0), (50.0, 11.0), (62.0, 8.0)]) {
    final up = h * (0.4 + 0.6 * boil) * (1 + 0.14 * wave(t, 4, x / 24));
    _shape(
        canvas,
        Path()
          ..moveTo(x, 91)
          ..quadraticBezierTo(x - 7, 87, x, 91 - up)
          ..quadraticBezierTo(x + 7, 87, x, 91)
          ..close(),
        const Color(0xFFF2A23C),
        const Color(0xFFD9642F),
        1.6);
  }
  for (var i = 0; i < 3; i++) {
    final u = (t + i / 3) % 1;
    canvas.drawCircle(Offset(88 + 5 * wave(u, 1), 40 - 28 * u), 3 + 5 * u, fillP(const Color(0xFFB9C6D2).withValues(alpha: 0.85 * math.sin(u * math.pi) * boil)));
  }
  placed(canvas, Offset(shake, 0), 0, () {
    canvas.drawArc(const Rect.fromLTRB(29, 14, 67, 58), math.pi * 1.04, math.pi * 0.92, false, strokeP(c.ink, 6.4));
    canvas.drawArc(const Rect.fromLTRB(29, 14, 67, 58), math.pi * 1.04, math.pi * 0.92, false, strokeP(_wood, 3.2));
    _shape(
        canvas,
        Path()
          ..moveTo(68, 58)
          ..quadraticBezierTo(80, 58, 82, 43)
          ..lineTo(90, 45)
          ..quadraticBezierTo(89, 70, 68, 74)
          ..close(),
        const Color(0xFFD2574B),
        c.ink);
    _shape(
        canvas,
        Path()
          ..moveTo(26, 48)
          ..quadraticBezierTo(48, 38, 70, 48)
          ..quadraticBezierTo(82, 66, 72, 80)
          ..lineTo(24, 80)
          ..quadraticBezierTo(14, 66, 26, 48)
          ..close(),
        const Color(0xFFDF6B5C),
        c.ink,
        2.6);
    // a cross face, then a calm one
    for (final side in const [-1.0, 1.0]) {
      final x = 48 + side * 9;
      canvas.drawCircle(Offset(x, 63), 2.3, fillP(c.ink));
      canvas.drawLine(Offset(x - side * 4.5, 58 + boil * 1.5), Offset(x + side * 4.5, 58 - boil * 2.6), strokeP(c.ink, 2.2));
    }
    canvas.drawPath(
        Path()
          ..moveTo(43, 72)
          ..quadraticBezierTo(48, 72 + 4 * (1 - 2 * boil), 53, 72),
        strokeP(c.ink, 2.2));
    canvas.drawPath(
        Path()
          ..moveTo(26, 62)
          ..quadraticBezierTo(26, 54, 32, 51),
        strokeP(Colors.white.withValues(alpha: 0.7), 3));
  });
  placed(canvas, Offset(48 + shake, 44 - 3.4 * math.max(0, wave(t, 5)) * boil), 0.09 * wave(t, 6) * boil, () {
    _shape(
        canvas,
        Path()
          ..moveTo(-17, 1)
          ..quadraticBezierTo(0, -11, 17, 1)
          ..close(),
        const Color(0xFFF0A79B),
        c.ink);
    canvas.drawCircle(const Offset(0, -8), 3.6, fillP(_wood));
    canvas.drawCircle(const Offset(0, -8), 3.6, strokeP(c.ink, 1.8));
  });
}

/// Seeking forgiveness: a string of beads, one of them passing at a time.
void beadsPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  const n = 17, middle = Offset(50, 43);
  Offset at(double i) {
    final a = math.pi / 2 + i * math.pi * 2 / n;
    return middle + Offset(math.cos(a) * 31, math.sin(a) * 25);
  }

  final cord = Path()..addOval(Rect.fromCenter(center: middle, width: 62, height: 50));
  canvas.drawPath(cord, strokeP(c.ink.withValues(alpha: 0.7), 1.6));
  final now = (t * n).floor() % n;
  for (var i = 1; i < n; i++) {
    final lit = i == now || done > 0.5;
    canvas.drawCircle(at(i.toDouble()), lit ? 5.8 : 4.8, fillP(lit ? const Color(0xFFF2C24F) : (i.isEven ? const Color(0xFF4F9C95) : const Color(0xFF6DB5AC))));
    canvas.drawCircle(at(i.toDouble()), lit ? 5.8 : 4.8, strokeP(c.ink, 1.7));
    canvas.drawCircle(at(i.toDouble()) - const Offset(1.4, 1.4), 1.1, fillP(Colors.white.withValues(alpha: 0.85)));
  }
  final sway = 1.6 * wave(t, 1);
  _shape(canvas, Path()..addOval(const Rect.fromLTRB(45.5, 64, 54.5, 77)), const Color(0xFFD49A3A), c.ink, 2);
  for (var i = -2; i <= 2; i++) {
    canvas.drawPath(
        Path()
          ..moveTo(50, 77)
          ..quadraticBezierTo(50 + i * 1.6, 84, 50 + i * 3.0 + sway, 93),
        strokeP(const Color(0xFFC75D6B), 2.4));
  }
  doneSparkles(canvas, done, c.accent);
}

/// Talk about people: two bubbles whispering, one of them closing its mouth.
void whispersPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  void bubble(Offset at, double k, Color fill, double tail, void Function() inside) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(k);
    final path = Path.combine(
        PathOperation.union,
        Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-25, -17, 25, 17), const Radius.circular(14))),
        Path()..addPolygon([Offset(tail * 6, 13), Offset(tail * 21, 28), Offset(tail * 18, 11)], true));
    _shape(canvas, path, fill, c.ink);
    inside();
    canvas.restore();
  }

  bubble(Offset(37 + wave(t, 1), 35), 1 + 0.03 * wave(t, 2), const Color(0xFFF0A79B), -1, () {
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(-11.0 + i * 11, -2.6 * math.max(0, wave(t, 2, -i / 5))), 3.4, fillP(c.ink));
    }
  });
  bubble(Offset(62 - wave(t, 1), 66), 1, _cream, 1, () {
    // a zip, being pulled closed
    final to = -15 + 30 * math.max(ease(pingPong(t)), done.clamp(0.0, 1.0));
    canvas.drawLine(const Offset(-15, 0), const Offset(15, 0), strokeP(c.ink.withValues(alpha: 0.35), 2));
    for (var x = -15.0; x < to; x += 4) {
      canvas.drawLine(Offset(x, -3.4), Offset(x, 3.4), strokeP(const Color(0xFF6F87A8), 2.2));
    }
    _shape(canvas, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(to - 3.4, -5.4, to + 3.4, 5.4), const Radius.circular(2.4))), const Color(0xFFF2C24F), c.ink, 1.8);
  });
}

/// The family at the other end of the line: a phone with a heart coming out.
void kindCallPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  placed(canvas, const Offset(42, 60), -0.42 + 0.04 * wave(t, 3), () {
    final handset = Path()
      ..moveTo(-27, 12)
      ..quadraticBezierTo(-30, -12, 0, -14)
      ..quadraticBezierTo(30, -12, 27, 12)
      ..lineTo(13, 12)
      ..quadraticBezierTo(13, -1, 0, -1)
      ..quadraticBezierTo(-13, -1, -13, 12)
      ..close();
    _shape(canvas, handset, const Color(0xFF4F9C95), c.ink, 2.6);
    canvas.drawPath(
        Path()
          ..moveTo(-19, -2)
          ..quadraticBezierTo(-14, -9, -4, -10),
        strokeP(Colors.white.withValues(alpha: 0.7), 2.6));
  });
  for (var i = 0; i < 3; i++) {
    final u = (t + i / 3) % 1;
    heartMark(canvas, Offset(62 + 16 * u + 3 * wave(u, 1), 48 - 32 * u), 3 + 7 * math.sin(u * math.pi), const Color(0xFFDC5B62), c.ink);
  }
  doneSparkles(canvas, done, c.accent);
}
