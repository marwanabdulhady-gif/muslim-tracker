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

IlloPainterFn coachScenePainter(CoachScene scene, FigureStyle style, CoachLook look, [Color? sky]) {
  final mood = switch (scene) {
    CoachScene.rest => CoachMood.tea,
    CoachScene.desk => CoachMood.write,
    CoachScene.door => CoachMood.key,
    CoachScene.hello => CoachMood.wave,
    CoachScene.proud => CoachMood.cheer,
  };
  final figure = coachPainter(style, mood: mood, sky: const Color(0x00000000), look: look);
  final behind = CrayonPage(), before = CrayonPage();
  final light = sky ?? const Color(0xFFE6E7D6);
  const disc = Rect.fromLTWH(6, 8, 88, 82);
  // the coach's size and place, and where its body ends
  final (double scale, Offset at, double end) = switch (scene) {
    CoachScene.rest => (0.8, const Offset(10, 3), 82),
    CoachScene.desk => (0.86, const Offset(8, 2), 90),
    CoachScene.door => (0.8, const Offset(12, 14), 98),
    CoachScene.hello || CoachScene.proud => (0.88, const Offset(6, 6), 0), // with the disc
  };
  return (canvas, size, t, done, c) {
    if (canvas is CrayonCanvas) canvas = canvas.onLightPaper();
    behind.paint(canvas, t, (canvas) {
      if (scene == CoachScene.door) return _doorway(canvas, t);
      canvas.drawOval(disc, fillP(light));
      if (scene == CoachScene.rest) _plant(canvas, const Offset(87, 80), t);
      if (scene == CoachScene.desk) _lamp(canvas, const Offset(12, 88), t);
    });
    canvas.save();
    canvas.clipPath(end > 0
        ? (Path()..addRect(Rect.fromLTRB(-20, -20, 120, end)))
        : (Path()
          ..addRect(const Rect.fromLTRB(-20, -20, 120, 50))
          ..addOval(disc)));
    canvas.translate(at.dx, at.dy);
    canvas.scale(scale);
    figure(canvas, size, t, done, c);
    canvas.restore();
    before.paint(canvas, t, (canvas) {
      switch (scene) {
        case CoachScene.rest:
          _table(canvas, 80);
          _teapot(canvas, const Offset(22, 76), t);
        case CoachScene.desk:
          _table(canvas, 88);
          _books(canvas, const Offset(88, 88), 2);
        case CoachScene.hello:
          _books(canvas, const Offset(86, 96), 3);
        case CoachScene.door || CoachScene.proud:
          break;
      }
    });
  };
}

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
