import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'base.dart';
import 'crayon_canvas.dart';
import 'habit_icons.dart' show heartMark;

enum SheepMood { standing, chewing, hopping }

const _wool = Color(0xFFFFF8EA), _shade = Color(0xFFE7D8BF), _line = Color(0xFFA08C74), _face = Color(0xFFE9C9A3), _hoof = Color(0xFF6B5147), _horn = Color(0xFFC2985F), _dark = Color(0xFF3B2A22);

double _of(double small, double big, double t) => small + (big - small) * t;

/// How wide the sheep is at [growth], before any scaling.
double sheepWidth(double growth) => _of(30, 58, growth);

/// The Eid sheep, standing with its feet on [at] and looking left: a lamb at
/// [growth] 0, a horned ram at 1. [t] is the time in seconds. [henna], [kohl]
/// and [ribbon] dress it up; [loved] runs from 0 to 1 after it was stroked.
void drawSheep(
  Canvas c,
  Offset at, {
  required double growth,
  double t = 0,
  SheepMood mood = SheepMood.standing,
  bool ribbon = false,
  bool henna = false,
  bool kohl = false,
  double? loved,
}) {
  final g = growth.clamp(0.0, 1.0);
  final long = _of(19, 40, g), high = _of(13, 25, g), leg = _of(12, 17, g), r = _of(7.4, 9.4, g);
  final hop = mood == SheepMood.hopping ? math.sin(t * 7).abs() : 0.0, lift = hop * _of(8, 5, g);
  final breath = math.sin(t * 1.8) * 0.5;
  final body = at + Offset(3, -leg - high * 0.45 - lift);

  // its shadow stays on the floor
  c.drawOval(Rect.fromCenter(center: at + const Offset(2, 1), width: long * (1.05 - hop * 0.15), height: 6), fillP(const Color(0x33513A2E)));

  // tail
  c.drawOval(Rect.fromCenter(center: body + Offset(long * 0.52, -high * 0.08 + math.sin(t * 9) * (mood == SheepMood.hopping ? 2 : 0.6)), width: _of(7, 11, g), height: _of(6, 10, g)), fillP(_wool));

  // legs, the far ones darker
  for (final (x, far) in [(-0.22, true), (0.36, true), (-0.33, false), (0.25, false)]) {
    final top = body + Offset(x * long, high * 0.3), foot = Offset(top.dx + (mood == SheepMood.hopping ? hop * (x < 0 ? -3 : 3) : 0), at.dy - lift - (far ? 1.6 : 0));
    c
      ..drawLine(top, foot + const Offset(0, -2), strokeP(far ? const Color(0xFFCDAA86) : _face, _of(3, 4.2, g)))
      ..drawLine(foot + const Offset(0, -2.4), foot, strokeP(_hoof, _of(3.2, 4.6, g)));
  }

  // the fleece: puffs round an oval
  final puff = _of(4.2, 6.6, g), rx = long / 2, ry = high / 2 + breath * 0.5;
  var fleece = Path()..addOval(Rect.fromCenter(center: body, width: long, height: ry * 2));
  final puffs = (9 + g * 3).round();
  for (var i = 0; i < puffs; i++) {
    final a = i * 2 * math.pi / puffs;
    fleece = Path.combine(PathOperation.union, fleece, Path()..addOval(Rect.fromCircle(center: body + Offset(math.cos(a) * rx * 0.86, math.sin(a) * ry * 0.8), radius: puff)));
  }
  c
    ..drawPath(fleece, fillP(_wool))
    ..drawPath(fleece, strokeP(_line, 1.3));
  for (final (x, y) in [(0.1, -0.35), (0.42, -0.1), (0.2, 0.2), (0.6, 0.25), if (g > 0.35) (-0.12, 0.05), if (g > 0.6) (0.62, -0.42)]) {
    c.drawArc(Rect.fromCircle(center: body + Offset(x * rx, y * high), radius: puff * 0.62), 0.3, 2.4, false, strokeP(_shade, 1.5));
  }

  // the head bows to eat now and then
  final eats = mood == SheepMood.chewing ? math.max(0.0, math.sin(t * 0.7)) : 0.0;
  final jaw = mood == SheepMood.chewing ? math.sin(t * 8) * 0.9 : 0.0;
  final h = body + Offset(-rx - r * 0.28, -high * 0.34 - r * 0.45 + eats * r * 0.5 + math.sin(t * 1.3) * 0.5);

  // a ribbon round the neck, with a bell
  if (ribbon) {
    final n = h + Offset(r * 0.75, r * 1.05);
    const red = Color(0xFFD2564F);
    c
      ..drawArc(Rect.fromCenter(center: n + Offset(0, -r * 0.35), width: r * 2, height: r * 1.3), 0.15, math.pi - 0.5, false, strokeP(red, 3.4))
      ..drawPath(Path()..addPolygon([n, n + const Offset(9, -5), n + const Offset(9, 4.5)], true), fillP(red))
      ..drawPath(Path()..addPolygon([n, n + const Offset(-7, -4.5), n + const Offset(-7, 4.5)], true), fillP(red))
      ..drawCircle(n + const Offset(0, 0.5), 2.6, fillP(const Color(0xFFE2AC48)))
      ..drawCircle(n + Offset(math.sin(t * 5) * 0.6, 5.5), 3, fillP(const Color(0xFFE2AC48)));
  }

  // ears hang, and flick
  final flick = math.sin(t * 0.9) > 0.93 ? math.sin(t * 20) * 1.6 : 0.0;
  for (final s in const [-1.0, 1.0]) {
    final root = h + Offset(s * r * 0.72, -r * 0.18), tip = root + Offset(s * r * 0.85, r * 0.42 + flick);
    c
      ..drawPath(
          Path()
            ..moveTo(root.dx, root.dy - 2)
            ..quadraticBezierTo(tip.dx, root.dy - 3, tip.dx, tip.dy)
            ..quadraticBezierTo(root.dx + s * r * 0.3, tip.dy + 2.2, root.dx, root.dy + 3)
            ..close(),
          fillP(_face))
      ..drawLine(Offset.lerp(root, tip, 0.3)!, Offset.lerp(root, tip, 0.75)!, strokeP(const Color(0xFFE8A79C), 1.6));
  }

  // the face
  c
    ..drawOval(Rect.fromCenter(center: h, width: r * 1.62, height: r * 1.95), fillP(_face))
    ..drawOval(Rect.fromCenter(center: h + Offset(0, r * 0.58 + jaw * 0.3), width: r * 1.12, height: r * 0.84 + jaw * 0.5), fillP(const Color(0xFFF7E3C8)));

  // horns come with age, and curl
  if (g > 0.45) {
    final k = (g - 0.45) / 0.55;
    for (final s in const [-1.0, 1.0]) {
      final root = h + Offset(s * r * 0.42, -r * 0.82);
      final horn = Path()..moveTo(root.dx, root.dy);
      for (var i = 1; i <= 12; i++) {
        final u = i / 12 * k, a = -math.pi / 2 + u * 4.3, rad = r * 0.66 * (1 - u * 0.35);
        horn.lineTo(root.dx + s * (r * 0.3 + math.cos(a) * rad), root.dy + r * 0.5 + math.sin(a) * rad);
      }
      c
        ..drawPath(horn, strokeP(const Color(0xFF8B6538), _of(3.4, 5.2, k)))
        ..drawPath(horn, strokeP(_horn, _of(2, 3.4, k)));
    }
  }

  // a curly fringe
  var fringe = Path();
  for (final (x, y, q) in const [(-0.48, -0.78, 0.36), (0.0, -0.96, 0.44), (0.48, -0.78, 0.36)]) {
    fringe = Path.combine(PathOperation.union, fringe, Path()..addOval(Rect.fromCircle(center: h + Offset(x * r, y * r), radius: q * r)));
  }
  c
    ..drawPath(fringe, fillP(_wool))
    ..drawPath(fringe, strokeP(_line, 1));
  if (henna) c.drawOval(Rect.fromCenter(center: h + Offset(0, -r * 0.88), width: r * 0.7, height: r * 0.46), fillP(const Color(0xFFC8652B)));

  // eyes: shut with joy when it's stroked, and a blink now and then
  final shut = loved != null || math.sin(t * 1.1 + 1) > 0.985;
  for (final s in const [-1.0, 1.0]) {
    final e = h + Offset(s * r * 0.4, -r * 0.12);
    if (shut) {
      c.drawArc(Rect.fromCenter(center: e, width: r * 0.42, height: r * 0.36), math.pi + 0.2, math.pi - 0.4, false, strokeP(_dark, 1.4));
    } else {
      c
        ..drawOval(Rect.fromCenter(center: e, width: r * 0.32, height: r * 0.42), fillP(_dark))
        ..drawCircle(e + Offset(-r * 0.05, -r * 0.09), r * 0.075, fillP(Colors.white));
      if (kohl) c.drawLine(e + Offset(-s * r * 0.16, -r * 0.2), e + Offset(s * r * 0.34, -r * 0.26), strokeP(_dark, 1.5));
    }
    c.drawOval(Rect.fromCenter(center: h + Offset(s * r * 0.58, r * 0.28), width: r * 0.34, height: r * 0.22), fillP(const Color(0x99E98F86)));
  }

  // nose and mouth
  final nose = h + Offset(0, r * 0.42);
  c
    ..drawPath(Path()..addPolygon([nose + Offset(-r * 0.17, -r * 0.07), nose + Offset(r * 0.17, -r * 0.07), nose + Offset(0, r * 0.12)], true), fillP(const Color(0xFFD98078)))
    ..drawArc(Rect.fromCenter(center: nose + Offset(0, r * 0.2 + jaw * 0.4), width: r * 0.5, height: r * 0.3), 0.3, math.pi - 0.6, false, strokeP(_dark, 1));
  if (mood == SheepMood.chewing) {
    c.drawLine(nose + Offset(-r * 0.1, r * 0.3), nose + Offset(-r * 0.95, r * 0.36 + jaw * 1.4), strokeP(const Color(0xFF9BB35A), 1.6));
  }

  if (loved case final double p) {
    for (var i = 0; i < 3; i++) {
      final u = ((p - i * 0.18) * 1.6).clamp(0.0, 1.0);
      if (u > 0 && u < 1) heartMark(c, h + Offset(-7.0 + i * 8 + math.sin(u * 6 + i) * 2, -r * 1.6 - u * 20), 3.2 + u, const Color(0xFFE8787C).withValues(alpha: math.sin(u * math.pi)));
    }
  }
}

/// Clover and hay in front of it.
void drawFodder(Canvas c, Offset at, [double k = 1]) {
  for (var i = 0; i < 9; i++) {
    final a = -math.pi / 2 + (i - 4) * 0.27;
    c.drawLine(at, at + Offset(math.cos(a) * 11, math.sin(a) * 9) * k, strokeP(i.isEven ? const Color(0xFF7FA35C) : const Color(0xFFD9B95A), 1.9));
  }
  c.drawOval(Rect.fromCenter(center: at, width: 15 * k, height: 5 * k), fillP(const Color(0xFF6E9A5E)));
}

/// The sheep in its own layer, so that whoever is behind it stays behind.
class SheepPainter extends CustomPainter {
  final Offset at;
  final double growth, t;
  final SheepMood mood;
  final bool ribbon, henna, kohl;
  final double? loved;
  final double width; // of the drawing's own box
  const SheepPainter({required this.at, required this.growth, required this.t, this.mood = SheepMood.standing, this.ribbon = false, this.henna = false, this.kohl = false, this.loved, required this.width});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / width);
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: _dark, hand: (t * 5).floor() % 3);
    drawFodder(c, at + Offset(-sheepWidth(growth) * 0.62, 3), 0.8 + growth * 0.3);
    drawSheep(c, at, growth: growth, t: t, mood: mood, ribbon: ribbon, henna: henna, kohl: kohl, loved: loved);
    canvas.restore();
  }

  @override
  bool shouldRepaint(SheepPainter old) => old.t != t || old.growth != growth || old.loved != loved || old.mood != mood || old.ribbon != ribbon || old.henna != henna || old.kohl != kohl;
}
