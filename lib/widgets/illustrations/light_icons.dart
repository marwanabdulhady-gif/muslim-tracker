import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'base.dart';
import 'habit_icons.dart' show heartMark;
import 'pack_icons.dart' show onLight;

const _brass = Color(0xFFD49A3A);

/// The five prayers' glass: dawn, noon, afternoon, sunset, night.
const lanternGlass = [Color(0xFFE58A9B), Color(0xFFF2B84B), Color(0xFFEB8A4E), Color(0xFFC75D6B), Color(0xFF6C7BC4)];

/// A brass lantern with coloured glass, lit once its prayer is logged.
IlloPainterFn lanternPainter(Color glass) => (canvas, s, t, done, c) {
      (canvas, c) = onLight(canvas, c);
      canvas.save();
      // it hangs from the top, and sways a little
      canvas.translate(50, 4);
      canvas.rotate(0.05 * wave(t, 1));
      canvas.translate(-50, -4);
      if (done > 0) glow(canvas, const Offset(50, 57), 48, const Color(0xFFFFD36B), done);
      canvas.drawArc(Rect.fromCircle(center: const Offset(50, 11), radius: 6), 0, math.pi * 2, false, strokeP(c.ink, 2.6));
      final dome = Path()
        ..moveTo(30, 35)
        ..quadraticBezierTo(33, 21, 50, 16)
        ..quadraticBezierTo(67, 21, 70, 35)
        ..close();
      canvas.drawPath(dome, fillP(_brass));
      canvas.drawPath(dome, strokeP(c.ink, 2.4));
      final body = Path()..addPolygon(const [Offset(27, 36), Offset(73, 36), Offset(80, 58), Offset(69, 82), Offset(31, 82), Offset(20, 58)], true);
      canvas.drawPath(body, fillP(Color.lerp(Color.lerp(glass, const Color(0xFFEDE6DA), 0.62)!, glass, done)!));
      final pane = Path()..addPolygon(const [Offset(42, 38), Offset(58, 38), Offset(62, 58), Offset(56, 80), Offset(44, 80), Offset(38, 58)], true);
      canvas.drawPath(pane, fillP(Color.lerp(const Color(0xFFF6F1E7), const Color(0xFFFFEDB0), done)!));
      for (final line in [pane, body]) {
        canvas.drawPath(line, strokeP(line == body ? c.ink : _brass, 2.4));
      }
      canvas.drawLine(const Offset(20, 58), const Offset(38, 58), strokeP(_brass, 2.2));
      canvas.drawLine(const Offset(62, 58), const Offset(80, 58), strokeP(_brass, 2.2));
      // the candle, and its flame
      canvas.drawRect(const Rect.fromLTRB(46, 65, 54, 80), fillP(const Color(0xFFFFFBF2)));
      canvas.drawRect(const Rect.fromLTRB(46, 65, 54, 80), strokeP(c.ink, 1.4));
      if (done > 0) {
        final f = done * (1 + 0.08 * wave(t, 5)), lean = 1.4 * wave(t, 2);
        Path flame(double k) => Path()
          ..moveTo(50, 64)
          ..quadraticBezierTo(50 - 8 * k, 57, 50 + lean, 64 - 19 * k)
          ..quadraticBezierTo(50 + 8 * k, 57, 50, 64)
          ..close();
        canvas.drawPath(flame(f), fillP(const Color(0xFFF08A3C)));
        canvas.drawPath(flame(f * 0.55), fillP(const Color(0xFFFFE27A)));
      }
      final foot = RRect.fromRectAndRadius(const Rect.fromLTRB(28, 82, 72, 91), const Radius.circular(3));
      canvas.drawRRect(foot, fillP(_brass));
      canvas.drawRRect(foot, strokeP(c.ink, 2.4));
      canvas.restore();
    };

/// A folded patchwork blanket with a warm mug on it: the way into a light day.
void blanketPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  const cloth = [Color(0xFF8DB3C7), Color(0xFFE58A9B), Color(0xFFF2C66B)];
  for (var i = 0; i < 3; i++) {
    final r = RRect.fromRectAndRadius(Rect.fromLTRB(12.0 + i * 2, 78.0 - i * 13, 88.0 - i * 3, 92.0 - i * 13), const Radius.circular(7));
    canvas.drawRRect(r, fillP(cloth[i]));
    for (var x = 22.0 + i * 5; x < 80; x += 15) {
      canvas.drawLine(Offset(x, r.top + 4), Offset(x + 5, r.bottom - 4), strokeP(Colors.white.withValues(alpha: 0.75), 2));
    }
    canvas.drawRRect(r, strokeP(c.ink, 2.2));
  }
  final mug = RRect.fromRectAndCorners(const Rect.fromLTRB(33, 26, 61, 52), bottomLeft: const Radius.circular(8), bottomRight: const Radius.circular(8));
  canvas.drawArc(const Rect.fromLTRB(54, 30, 72, 46), -math.pi / 2, math.pi, false, strokeP(c.ink, 6));
  canvas.drawArc(const Rect.fromLTRB(54, 30, 72, 46), -math.pi / 2, math.pi, false, strokeP(const Color(0xFFFFF6E6), 2.6));
  canvas.drawRRect(mug, fillP(const Color(0xFFFFF6E6)));
  canvas.drawRRect(mug, strokeP(c.ink, 2.2));
  heartMark(canvas, const Offset(47, 39), 5, const Color(0xFFDC5B62));
  for (final x in [41.0, 53.0]) {
    final u = (t + x / 24) % 1, y = 21 - u * 8;
    canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 4, y - 4, x, y - 8),
        strokeP(const Color(0xFF9AA3AE).withValues(alpha: 0.9 * math.sin(u * math.pi)), 2.2));
  }
}
