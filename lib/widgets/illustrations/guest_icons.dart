import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'base.dart';
import 'pack_icons.dart' show onLight;

// What an assistant may be let in to see, its message, and the door it knocks on.

/// Today's page as a list: one line ticked, one under way.
void listPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  final sheet = RRect.fromRectAndRadius(const Rect.fromLTRB(20, 12, 80, 92), const Radius.circular(5));
  canvas.drawRRect(sheet, fillP(const Color(0xFFD9CBEF)));
  canvas.drawRRect(sheet, strokeP(c.ink, 2.4));
  final clip = RRect.fromRectAndRadius(const Rect.fromLTRB(38, 5, 62, 18), const Radius.circular(4));
  canvas.drawRRect(clip, fillP(const Color(0xFFD49A3A)));
  canvas.drawRRect(clip, strokeP(c.ink, 2));
  for (final (i, y) in const [33.0, 53.0, 73.0].indexed) {
    final box = Rect.fromCenter(center: Offset(68, y), width: 12, height: 12);
    canvas.drawRect(box, fillP(const Color(0xFFFFFBF2)));
    canvas.drawRect(box, strokeP(c.ink, 2));
    if (i < 2) {
      canvas.drawPath(
          Path()
            ..moveTo(64, y - 1)
            ..lineTo(68, y + 4)
            ..lineTo(76, y - 9),
          strokeP(const Color(0xFF2E6E50), 3.4));
    }
    canvas.drawLine(Offset(56, y), Offset(i == 1 ? 36 : 29, y), strokeP(c.ink.withValues(alpha: 0.6), 2.6));
  }
}

/// A folded letter with a heart for a seal.
void letterPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  final body = RRect.fromRectAndRadius(const Rect.fromLTRB(8, 24, 92, 82), const Radius.circular(5));
  canvas.drawRRect(body, fillP(const Color(0xFFF2D9A2)));
  canvas.drawRRect(body, strokeP(c.ink, 2.4));
  canvas.drawLine(const Offset(10, 80), const Offset(40, 54), strokeP(c.ink, 2));
  canvas.drawLine(const Offset(90, 80), const Offset(60, 54), strokeP(c.ink, 2));
  final flap = Path()
    ..moveTo(9, 26)
    ..lineTo(50, 60)
    ..lineTo(91, 26)
    ..close();
  canvas.drawPath(flap, fillP(const Color(0xFFF7E8C4)));
  canvas.drawPath(flap, strokeP(c.ink, 2.4));
  canvas.drawCircle(const Offset(50, 57), 9, fillP(const Color(0xFFC75D6B)));
  canvas.drawCircle(const Offset(50, 57), 9, strokeP(c.ink, 2));
}

/// The notebook room's door, shut, with a lantern lit over it: somebody is
/// expected.
void shutDoorPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  Path arch(double l, double top, double r, double b) => Path()
    ..moveTo(l, b)
    ..lineTo(l, top + (r - l) * 0.5)
    ..quadraticBezierTo(l + 1, top + (r - l) * 0.12, (l + r) / 2, top)
    ..quadraticBezierTo(r - 1, top + (r - l) * 0.12, r, top + (r - l) * 0.5)
    ..lineTo(r, b)
    ..close();
  canvas.drawCircle(const Offset(50, 52), 46, fillP(const Color(0xFFE6E7D6)));
  final frame = arch(24, 12, 76, 96), wood = arch(30, 19, 70, 96);
  canvas.drawPath(frame, fillP(const Color(0xFFF1E2C2)));
  canvas.drawPath(wood, fillP(const Color(0xFFB57A45)));
  for (final x in const [43.0, 57.0]) {
    canvas.drawLine(Offset(x, 32), Offset(x, 94), strokeP(const Color(0x773B2A22), 1.2));
  }
  canvas.drawCircle(const Offset(50, 40), 6.5, fillP(const Color(0xFFF6D77A)));
  canvas.drawCircle(const Offset(63, 66), 2.6, fillP(const Color(0xFFE9B949)));
  canvas.drawCircle(const Offset(63, 66), 2.6, strokeP(c.ink, 1.2));
  // the mat, and a plant that waits with you
  final mat = RRect.fromRectAndRadius(const Rect.fromLTRB(26, 93, 74, 99), const Radius.circular(2));
  canvas.drawRRect(mat, fillP(const Color(0xFFB8564B)));
  for (var i = -2; i <= 2; i++) {
    final a = i * 0.42, tip = Offset(88 + math.sin(a) * 15, 82 - math.cos(a) * 17);
    canvas.drawLine(const Offset(88, 84), tip, strokeP(const Color(0xFF5F8F66), 3));
  }
  canvas.drawPath(Path()..addPolygon(const [Offset(81, 84), Offset(95, 84), Offset(93, 96), Offset(83, 96)], true), fillP(const Color(0xFFC9704F)));
}

/// A little drawn padlock: what stays shut whatever is chosen.
void lockPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  canvas.drawArc(const Rect.fromLTRB(28, 12, 72, 62), math.pi, math.pi, false, strokeP(const Color(0xFF8C7A5C), 8));
  final body = RRect.fromRectAndRadius(const Rect.fromLTRB(18, 42, 82, 90), const Radius.circular(9));
  canvas.drawRRect(body, fillP(const Color(0xFFD9A441)));
  canvas.drawRRect(body, strokeP(c.ink, 3.4));
  canvas.drawCircle(const Offset(50, 62), 6, fillP(c.ink));
  canvas.drawLine(const Offset(50, 64), const Offset(50, 76), strokeP(c.ink, 5));
}
