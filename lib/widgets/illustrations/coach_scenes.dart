import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../logic/coach_look.dart';
import 'base.dart';
import 'crayon_canvas.dart';
import 'figures.dart';

/// The coach living in the page: small scenes for the quiet moments, when
/// there's nothing to show, something is loading, or the user is back.
enum CoachScene {
  /// Nothing to do: tea at a low table, with a plant.
  rest,

  /// Loading: writing at the desk under a lamp.
  desk,

  /// Back after a while: at the open door, with the key.
  door,

  /// A first meeting, or something to look at: waving beside a stack of books.
  hello,

  /// Something was finished.
  proud,
}

const _wood = Color(0xFFB98A5C), _woodDark = Color(0xFF8E633C);

IlloPainterFn coachScenePainter(CoachScene scene, FigureStyle style, CoachLook look, [Color? sky]) => (canvas, size, t, done, c) {
      if (canvas is CrayonCanvas) canvas = canvas.onLightPaper();
      final mood = switch (scene) {
        CoachScene.rest => CoachMood.tea,
        CoachScene.desk => CoachMood.write,
        CoachScene.door => CoachMood.key,
        CoachScene.hello => CoachMood.wave,
        CoachScene.proud => CoachMood.cheer,
      };
      void coach(double scale, Offset at) {
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.scale(scale);
        coachPainter(style, mood, const Color(0x00000000), look)(canvas, size, t, done, c);
        canvas.restore();
      }

      final light = sky ?? const Color(0xFFE6E7D6);
      switch (scene) {
        case CoachScene.rest:
          canvas.drawOval(const Rect.fromLTWH(6, 8, 88, 82), fillP(light));
          coach(0.78, const Offset(8, 8));
          _plant(canvas, const Offset(85, 80), t);
          _table(canvas, 80);
          _teapot(canvas, const Offset(27, 76), t);
        case CoachScene.desk:
          canvas.drawOval(const Rect.fromLTWH(6, 8, 88, 82), fillP(light));
          _lamp(canvas, const Offset(15, 84), t);
          coach(0.86, const Offset(12, 4));
          _table(canvas, 88);
          _books(canvas, const Offset(87, 86), 2);
        case CoachScene.door:
          _doorway(canvas, t);
          coach(0.82, const Offset(7, 14));
        case CoachScene.hello:
          canvas.drawOval(const Rect.fromLTWH(6, 8, 88, 82), fillP(light));
          coach(0.88, const Offset(2, 8));
          _books(canvas, const Offset(84, 94), 3);
        case CoachScene.proud:
          canvas.drawOval(const Rect.fromLTWH(6, 8, 88, 82), fillP(light));
          coach(0.9, const Offset(5, 8));
      }
    };

void _table(Canvas canvas, double y) {
  canvas.drawRect(Rect.fromLTWH(16, y + 4, 4, 98 - y - 4), fillP(_woodDark));
  canvas.drawRect(Rect.fromLTWH(80, y + 4, 4, 98 - y - 4), fillP(_woodDark));
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(8, y, 84, 6), const Radius.circular(2)), fillP(_wood));
}

void _teapot(Canvas canvas, Offset at, double t) {
  const tin = Color(0xFF6F8FA6);
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - 7, at.dy + 4)
        ..quadraticBezierTo(at.dx - 9, at.dy - 5, at.dx, at.dy - 6)
        ..quadraticBezierTo(at.dx + 9, at.dy - 5, at.dx + 7, at.dy + 4)
        ..close(),
      fillP(tin));
  canvas.drawArc(Rect.fromCenter(center: at + const Offset(8, -1), width: 7, height: 8), -math.pi / 2, math.pi, false, strokeP(tin, 1.8));
  canvas.drawLine(at + const Offset(-7, -1), at + const Offset(-12, -6), strokeP(tin, 2.8));
  canvas.drawCircle(at + const Offset(0, -7.5), 1.6, fillP(const Color(0xFF4F6F86)));
  final p = (t * 1.5) % 1;
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - 13, at.dy - 9 - p * 6)
        ..quadraticBezierTo(at.dx - 10, at.dy - 12 - p * 6, at.dx - 13, at.dy - 15 - p * 6),
      strokeP(const Color(0xFF7D8696).withValues(alpha: 0.8 * (1 - p)), 1.2));
}

void _plant(Canvas canvas, Offset at, double t) {
  for (var i = -2; i <= 2; i++) {
    final a = i * 0.42 + wave(t, 1, i * 0.1) * 0.05;
    final tip = at + Offset(math.sin(a) * 19, -8 - math.cos(a) * 19);
    final mid = at + Offset(math.sin(a) * 11 + 3 * i.sign, -8 - math.cos(a) * 8);
    canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - 6)
          ..quadraticBezierTo(mid.dx + 3, mid.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(mid.dx - 3, mid.dy, at.dx, at.dy - 6)
          ..close(),
        fillP(const Color(0xFF6E9A72)));
  }
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - 7, at.dy - 7)
        ..lineTo(at.dx + 7, at.dy - 7)
        ..lineTo(at.dx + 5, at.dy + 2)
        ..lineTo(at.dx - 5, at.dy + 2)
        ..close(),
      fillP(const Color(0xFFC9704F)));
}

void _lamp(Canvas canvas, Offset at, double t) {
  glow(canvas, at + const Offset(2, -30), 26, const Color(0xFFFFD36B), 1);
  canvas.drawLine(at, at + const Offset(0, -28), strokeP(_woodDark, 2.4));
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - 5, at.dy - 38)
        ..lineTo(at.dx + 5, at.dy - 38)
        ..lineTo(at.dx + 10, at.dy - 27)
        ..lineTo(at.dx - 10, at.dy - 27)
        ..close(),
      fillP(const Color(0xFFF0C25A)));
}

void _books(Canvas canvas, Offset at, int n) {
  const covers = [Color(0xFF6F8FA6), Color(0xFFC9704F), Color(0xFF6E9A72)];
  for (var i = 0; i < n; i++) {
    final r = Rect.fromLTWH(at.dx - 11 + i % 2 * 2, at.dy - 6.0 * (i + 1), 21 - i * 1.5, 5.4);
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(1.2)), fillP(covers[i % 3]));
    canvas.drawLine(r.centerLeft + const Offset(3, 0), r.centerLeft + const Offset(7, 0), strokeP(const Color(0xFFFFFBF2), 1));
  }
}

/// An arched doorway with morning light behind it, one leaf open.
void _doorway(Canvas canvas, double t) {
  Path arch(double inset) => Path()
    ..moveTo(12 + inset, 98)
    ..lineTo(12 + inset, 44)
    ..quadraticBezierTo(13 + inset, 18 + inset, 50, 3 + inset * 1.3)
    ..quadraticBezierTo(87 - inset, 18 + inset, 88 - inset, 44)
    ..lineTo(88 - inset, 98)
    ..close();
  canvas.drawPath(arch(0), fillP(const Color(0xFFD9C3A0)));
  canvas.drawPath(arch(6), fillP(const Color(0xFFFBE7B4)));
  canvas.drawPath(
      Path()
        ..moveTo(18, 98)
        ..lineTo(18, 44)
        ..quadraticBezierTo(20, 30, 29, 22)
        ..lineTo(29, 98)
        ..close(),
      fillP(const Color(0xFF4F8472)));
  canvas.drawCircle(const Offset(26, 64), 1.4, fillP(const Color(0xFFD9A441)));
  sparkle(canvas, const Offset(64, 20), 2.6 + wave(t) * 0.8, const Color(0xFFE8B04B));
}
