import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'base.dart';

// All painters draw in a 100×100 box. `t` loops 0..1, `done` 0..1.

// ------------------------------------------------------------------ Quran
/// Open mushaf on a rehal (stand) with a misbaha swinging from it.
void quranPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  // light rays
  final rays = 0.25 + 0.15 * wave(t, 2) + 0.6 * done;
  for (var i = 0; i < 7; i++) {
    final a = -math.pi / 2 + (i - 3) * 0.28;
    canvas.drawLine(
      Offset(50 + math.cos(a) * 26, 40 + math.sin(a) * 26),
      Offset(50 + math.cos(a) * (34 + 4 * wave(t, 2, i / 7)), 40 + math.sin(a) * (34 + 4 * wave(t, 2, i / 7))),
      strokeP(c.accent.withValues(alpha: rays.clamp(0.0, 1.0)), 2.2),
    );
  }
  glow(canvas, const Offset(50, 52), 46, c.accent, done);

  // rehal (X stand)
  final stand = strokeP(c.ink, 4);
  canvas.drawLine(const Offset(30, 92), const Offset(68, 62), stand);
  canvas.drawLine(const Offset(70, 92), const Offset(32, 62), stand);

  // pages (the right one breathes as if being turned slightly)
  final lift = 2.5 * wave(t, 1);
  final left = Path()
    ..moveTo(18, 40)
    ..quadraticBezierTo(34, 40, 50, 48)
    ..lineTo(50, 76)
    ..quadraticBezierTo(34, 68, 18, 68)
    ..close();
  final right = Path()
    ..moveTo(50, 48)
    ..quadraticBezierTo(66, 40 - lift, 82, 40 - lift)
    ..lineTo(82, 68 - lift)
    ..quadraticBezierTo(66, 68 - lift, 50, 76)
    ..close();
  // cover edge
  final cover = Path()
    ..moveTo(15, 43)
    ..lineTo(15, 71)
    ..quadraticBezierTo(34, 71, 50, 79)
    ..quadraticBezierTo(66, 71 - lift, 85, 71 - lift)
    ..lineTo(85, 43 - lift);
  canvas.drawPath(cover, strokeP(c.accent, 3.5));
  canvas.drawPath(left, fillP(c.paper));
  canvas.drawPath(right, fillP(c.paper));
  canvas.drawPath(left, strokeP(c.ink, 2));
  canvas.drawPath(right, strokeP(c.ink, 2));
  // text lines
  for (var i = 0; i < 4; i++) {
    final y = 50.0 + i * 5;
    canvas.drawLine(Offset(23, y - 2 + i * 0.6), Offset(46, y + 3 + i * 0.3), strokeP(c.ink.withValues(alpha: 0.35), 1.1));
    canvas.drawLine(Offset(54, y + 3 + i * 0.3), Offset(77, y - 2 - lift + i * 0.6), strokeP(c.ink.withValues(alpha: 0.35), 1.1));
  }
  // diamond ornaments like the printed journal
  for (final cx in [34.0, 66.0]) {
    final cy = cx < 50 ? 46.0 : 46.0 - lift;
    final d = Path()
      ..moveTo(cx, cy - 4)
      ..lineTo(cx + 4, cy)
      ..lineTo(cx, cy + 4)
      ..lineTo(cx - 4, cy)
      ..close();
    canvas.drawPath(d, fillP(c.accent));
  }

  // misbaha swinging from the right corner
  final pivot = Offset(82, 68 - lift);
  final swing = 0.35 * wave(t, 1.5);
  canvas.save();
  canvas.translate(pivot.dx, pivot.dy);
  canvas.rotate(swing);
  for (var i = 0; i < 11; i++) {
    final a = math.pi / 2 + (i - 5) * 0.32;
    final p = Offset(math.cos(a) * 9 - 0, math.sin(a) * 12 + 4);
    canvas.drawCircle(p, 2.1, fillP(i == 5 ? c.accent : c.ink));
  }
  canvas.drawLine(const Offset(0, 16), const Offset(0, 22), strokeP(c.accent, 2));
  canvas.drawCircle(const Offset(0, 23.5), 2, fillP(c.accent));
  canvas.restore();
  doneSparkles(canvas, done, c.accent, center: const Offset(50, 50), radius: 46);
}

// -------------------------------------------------------------- Knowledge
/// Head in profile with a brain network that lights up node by node.
void knowledgePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final head = Path()
    ..moveTo(36, 94)
    ..quadraticBezierTo(34, 76, 26, 64)
    ..quadraticBezierTo(16, 42, 30, 24)
    ..quadraticBezierTo(46, 6, 66, 14)
    ..quadraticBezierTo(82, 22, 80, 40)
    ..lineTo(88, 53)
    ..quadraticBezierTo(89, 56, 84, 57)
    ..lineTo(83, 62)
    ..quadraticBezierTo(85, 64, 82, 66)
    ..quadraticBezierTo(83, 74, 76, 75)
    ..lineTo(66, 76)
    ..lineTo(66, 94);
  canvas.drawPath(head, fillP(c.soft));
  canvas.drawPath(head, strokeP(c.ink, 3));

  const nodes = [
    Offset(40, 32), Offset(56, 24), Offset(68, 36), Offset(52, 44), Offset(36, 50), Offset(58, 58), Offset(44, 64),
  ];
  const edges = [(0, 1), (1, 2), (1, 3), (0, 3), (0, 4), (3, 4), (3, 5), (2, 5), (4, 6), (5, 6)];
  for (final e in edges) {
    canvas.drawLine(nodes[e.$1], nodes[e.$2], strokeP(c.ink.withValues(alpha: 0.5), 1.6));
  }
  // traveling pulse along the edges
  final et = t * edges.length;
  final ei = et.floor() % edges.length;
  final ef = et - et.floor();
  final pulse = Offset.lerp(nodes[edges[ei].$1], nodes[edges[ei].$2], ef)!;
  canvas.drawCircle(pulse, 2.6, fillP(c.accent));
  glow(canvas, pulse, 8, c.accent, 1);

  for (var i = 0; i < nodes.length; i++) {
    final lit = done > 0.5 || ((t * nodes.length).floor() % nodes.length) == i ||
        edges[ei].$1 == i || edges[ei].$2 == i;
    canvas.drawCircle(nodes[i], lit ? 4.6 : 3.6, fillP(lit ? c.accent : c.paper));
    canvas.drawCircle(nodes[i], lit ? 4.6 : 3.6, strokeP(c.ink, 1.6));
  }
  // bulb idea when done
  if (done > 0) {
    final b = Offset(70, 8 - 4 * done);
    glow(canvas, b, 14, c.accent, done);
    canvas.drawCircle(b, 4.5 * done.clamp(0.0, 1.0), fillP(c.accent));
  }
}

// ------------------------------------------------------------------- Book
/// Open book with a page turning over and over.
void bookPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 55), 44, c.accent, done);
  const spine = 50.0;
  final base = Path()
    ..moveTo(12, 34)
    ..quadraticBezierTo(32, 28, spine, 36)
    ..quadraticBezierTo(68, 28, 88, 34)
    ..lineTo(88, 80)
    ..quadraticBezierTo(68, 74, spine, 82)
    ..quadraticBezierTo(32, 74, 12, 80)
    ..close();
  canvas.drawPath(base, fillP(c.paper));
  canvas.drawPath(base, strokeP(c.ink, 2.5));
  canvas.drawLine(const Offset(spine, 36), const Offset(spine, 82), strokeP(c.ink, 2));
  for (var i = 0; i < 5; i++) {
    final y = 44.0 + i * 7;
    canvas.drawLine(Offset(18, y), Offset(44, y + 1), strokeP(c.ink.withValues(alpha: 0.3), 1.4));
    canvas.drawLine(Offset(56, y + 1), Offset(82, y), strokeP(c.ink.withValues(alpha: 0.3), 1.4));
  }
  // turning page: width = cos(angle)
  final a = ease((t * 1.25).clamp(0.0, 1.0)) * math.pi;
  final w = math.cos(a) * 36;
  final lift = math.sin(a) * 8;
  final page = Path()
    ..moveTo(spine, 36)
    ..quadraticBezierTo(spine + w * 0.5, 30 - lift, spine + w, 34 - lift * 0.6)
    ..lineTo(spine + w, 80 - lift * 0.6)
    ..quadraticBezierTo(spine + w * 0.5, 76 - lift, spine, 82)
    ..close();
  canvas.drawPath(page, fillP(Color.lerp(c.paper, c.soft, math.sin(a).abs())!));
  canvas.drawPath(page, strokeP(c.ink, 2));
  // bookmark ribbon
  canvas.drawLine(const Offset(spine + 14, 34), const Offset(spine + 14, 92), strokeP(c.accent, 3));
}

// ------------------------------------------------------------------ Video
void videoPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final screen = RRect.fromRectAndRadius(const Rect.fromLTRB(12, 18, 88, 72), const Radius.circular(6));
  canvas.drawRRect(screen, fillP(c.soft));
  canvas.drawRRect(screen, strokeP(c.ink, 3));
  canvas.drawLine(const Offset(50, 72), const Offset(50, 84), strokeP(c.ink, 3));
  canvas.drawLine(const Offset(34, 86), const Offset(66, 86), strokeP(c.ink, 3.5));
  // pulsing play button
  final sc = 1 + 0.12 * wave(t, 2) + 0.15 * done;
  canvas.save();
  canvas.translate(50, 44);
  canvas.scale(sc);
  canvas.drawCircle(Offset.zero, 13, fillP(c.accent));
  final tri = Path()
    ..moveTo(-4, -7)
    ..lineTo(8, 0)
    ..lineTo(-4, 7)
    ..close();
  canvas.drawPath(tri, fillP(c.paper));
  canvas.restore();
  // progress bar
  canvas.drawLine(const Offset(20, 64), const Offset(80, 64), strokeP(c.ink.withValues(alpha: 0.25), 2.5));
  final double px = 20 + 60 * (done > 0.5 ? 1.0 : t);
  canvas.drawLine(const Offset(20, 64), Offset(px, 64), strokeP(c.accent, 2.5));
  canvas.drawCircle(Offset(px, 64), 3, fillP(c.accent));
}

// -------------------------------------------------------------- Sunrise
/// Morning azkar: sun rising over the sea, rays turning, a cloud drifting.
void sunrisePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  canvas.drawCircle(const Offset(50, 50), 46, fillP(c.soft));
  canvas.save();
  canvas.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(50, 50), radius: 46)));
  final rise = 64 - 10 * ease(pingPong(t)) - 6 * done;
  final sun = Offset(50, rise);
  // rays
  canvas.save();
  canvas.translate(sun.dx, sun.dy);
  canvas.rotate(t * math.pi / 2);
  for (var i = 0; i < 12; i++) {
    final a = i * math.pi / 6;
    canvas.drawLine(Offset(math.cos(a) * 17, math.sin(a) * 17), Offset(math.cos(a) * 24, math.sin(a) * 24),
        strokeP(c.accent, 2.6));
  }
  canvas.restore();
  canvas.drawCircle(sun, 13, fillP(c.accent));
  // sea
  canvas.drawRect(const Rect.fromLTRB(0, 66, 100, 100), fillP(c.paper));
  for (var i = 0; i < 3; i++) {
    final y = 72.0 + i * 7;
    final shift = 6 * wave(t, 1, i / 3);
    canvas.drawLine(Offset(28 + shift - i * 4, y), Offset(72 + shift + i * 4, y), strokeP(c.accent.withValues(alpha: 0.6), 2));
  }
  canvas.drawLine(const Offset(0, 66), const Offset(100, 66), strokeP(c.ink, 2.4));
  // drifting cloud
  final cx = -20 + 140 * t;
  final cloud = Path()
    ..addOval(Rect.fromCenter(center: Offset(cx, 30), width: 20, height: 10))
    ..addOval(Rect.fromCenter(center: Offset(cx + 8, 26), width: 14, height: 12));
  canvas.drawPath(cloud, fillP(c.paper));
  canvas.drawPath(cloud, strokeP(c.ink.withValues(alpha: 0.6), 1.5));
  canvas.restore();
  canvas.drawCircle(const Offset(50, 50), 46, strokeP(c.ink, 2.4));
}

// ------------------------------------------------------------------ Moon
/// Evening azkar: rocking crescent and twinkling stars on a night disc.
void moonPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  const night = Color(0xFF1E2A44);
  canvas.drawCircle(const Offset(50, 50), 46, fillP(night));
  canvas.drawCircle(const Offset(50, 50), 46, strokeP(c.ink, 2.4));
  glow(canvas, const Offset(46, 48), 34, const Color(0xFFFFE08A), 0.4 + 0.6 * done);
  canvas.save();
  canvas.translate(46, 48);
  canvas.rotate(0.18 * wave(t, 1));
  final moon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 20)),
    Path()..addOval(Rect.fromCircle(center: const Offset(9, -6), radius: 17)),
  );
  canvas.drawPath(moon, fillP(const Color(0xFFFFE08A)));
  canvas.restore();
  const stars = [Offset(70, 28), Offset(76, 52), Offset(62, 72), Offset(30, 24), Offset(24, 68)];
  for (var i = 0; i < stars.length; i++) {
    final tw = 0.5 + 0.5 * wave(t, 2, i / stars.length);
    sparkle(canvas, stars[i], 2.5 + 3 * tw, Colors.white.withValues(alpha: 0.5 + 0.5 * tw));
  }
}

// ------------------------------------------------------------------ Phone
/// A handset that rings in bursts with sound waves.
void phonePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final ring = (t * 3) % 1 < 0.45; // ring, pause, ring…
  final shake = ring ? 0.22 * math.sin(t * 3 * 2 * math.pi * 8) : 0.0;
  if (done > 0) glow(canvas, const Offset(50, 50), 44, c.accent, done);
  for (var i = 0; i < 3; i++) {
    final grow = ((t * 3 + i / 3) % 1);
    final alpha = ring ? (1 - grow) : 0.0;
    final r = 22 + grow * 18;
    final rect = Rect.fromCircle(center: const Offset(48, 52), radius: r);
    canvas.drawArc(rect, -1.2, 0.9, false, strokeP(c.accent.withValues(alpha: alpha), 3));
    canvas.drawArc(rect, math.pi + 0.3, 0.9, false, strokeP(c.accent.withValues(alpha: alpha), 3));
  }
  canvas.save();
  canvas.translate(48, 52);
  canvas.rotate(shake - 0.6);
  final handset = Path()
    ..moveTo(-16, -6)
    ..quadraticBezierTo(0, -14, 16, -6);
  canvas.drawPath(handset, strokeP(c.ink, 7));
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(-17, 1), width: 10, height: 13), const Radius.circular(4)), fillP(c.ink));
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(17, 1), width: 10, height: 13), const Radius.circular(4)), fillP(c.ink));
  canvas.restore();
  doneSparkles(canvas, done, c.accent);
}

// ------------------------------------------------------------------- Duaa
/// Two raised palms with light rising from them.
void duaaPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  // rising light particles
  for (var i = 0; i < 6; i++) {
    final p = (t + i / 6) % 1;
    final x = 50 + 14 * wave(p, 1, i / 6);
    final y = 52 - 46 * p;
    sparkle(canvas, Offset(x, y), 2.5 + 2 * (1 - p), c.accent.withValues(alpha: (1 - p) * (0.6 + 0.4 * done)));
  }
  glow(canvas, const Offset(50, 40), 40, c.accent, 0.3 + 0.7 * done);
  final lift = 1.5 * wave(t, 1);
  for (final side in [-1.0, 1.0]) {
    canvas.save();
    canvas.translate(50 + side * 13, 66 + lift);
    canvas.rotate(side * 0.22);
    final palm = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 20, height: 26), const Radius.circular(9));
    canvas.drawRRect(palm, fillP(c.paper));
    canvas.drawRRect(palm, strokeP(c.ink, 2.6));
    // fingers
    for (var f = 0; f < 4; f++) {
      final fx = -7.0 + f * 4.6;
      canvas.drawLine(Offset(fx, -12), Offset(fx, -22 + (f == 0 || f == 3 ? 3 : 0)), strokeP(c.ink, 3.6));
    }
    // thumb (inner side)
    canvas.drawLine(Offset(-side * 9, 2), Offset(-side * 15, -6), strokeP(c.ink, 3.6));
    // sleeve
    canvas.drawLine(const Offset(0, 14), const Offset(0, 30), strokeP(c.ink, 12));
    canvas.restore();
  }
}

// ------------------------------------------------------------------ House
/// Visiting: a house with a heart floating out of the door and smoke curling.
void housePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 60), 44, c.accent, done);
  final body = Path()
    ..moveTo(22, 52)
    ..lineTo(50, 26)
    ..lineTo(78, 52)
    ..lineTo(72, 52)
    ..lineTo(72, 88)
    ..lineTo(28, 88)
    ..lineTo(28, 52)
    ..close();
  canvas.drawPath(body, fillP(c.paper));
  canvas.drawPath(body, strokeP(c.ink, 3));
  canvas.drawRect(const Rect.fromLTRB(62, 30, 69, 44), fillP(c.ink));
  // smoke
  for (var i = 0; i < 3; i++) {
    final p = (t + i / 3) % 1;
    canvas.drawCircle(Offset(65.5 + 4 * wave(p, 1), 26 - p * 22), 2.5 + 3 * p,
        strokeP(c.ink.withValues(alpha: (1 - p) * 0.6), 1.5));
  }
  // door opening
  final open = 0.5 + 0.5 * wave(t, 1);
  canvas.drawRect(const Rect.fromLTRB(43, 64, 57, 88), fillP(c.accent.withValues(alpha: 0.35)));
  canvas.drawRect(Rect.fromLTRB(43, 64, 43 + 14 * (1 - open * 0.7), 88), fillP(c.accent));
  canvas.drawRect(const Rect.fromLTRB(43, 64, 57, 88), strokeP(c.ink, 2.4));
  // window
  canvas.drawRect(const Rect.fromLTRB(32, 58, 40, 66), strokeP(c.ink, 2));
  // heart floating up
  final hp = (t * 1.0) % 1;
  _heart(canvas, Offset(50, 60 - hp * 30), 5 + 2 * done, c.accent.withValues(alpha: 1 - hp));
}

void _heart(Canvas canvas, Offset c, double r, Color color) {
  final p = Path()
    ..moveTo(c.dx, c.dy + r)
    ..cubicTo(c.dx - r * 2, c.dy - r * 0.4, c.dx - r * 0.8, c.dy - r * 1.8, c.dx, c.dy - r * 0.6)
    ..cubicTo(c.dx + r * 0.8, c.dy - r * 1.8, c.dx + r * 2, c.dy - r * 0.4, c.dx, c.dy + r);
  canvas.drawPath(p, fillP(color));
}

// ------------------------------------------------------------------ Needs
/// Fulfilling their needs: a shopping bag that bounces, items popping up.
void bagPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final b = -4 * pingPong((t * 2) % 1);
  glow(canvas, const Offset(50, 60), 44, c.accent, done);
  canvas.drawOval(Rect.fromCenter(center: const Offset(50, 92), width: 46 + b * 2, height: 5), fillP(c.ink.withValues(alpha: 0.15)));
  canvas.save();
  canvas.translate(0, b);
  // bread & leaf peeking out
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(36, 30, 46, 52), const Radius.circular(5)), fillP(const Color(0xFFE2B66B)));
  final leaf = Path()
    ..moveTo(58, 46)
    ..quadraticBezierTo(70, 30, 62, 22)
    ..quadraticBezierTo(52, 32, 58, 46);
  canvas.drawPath(leaf, fillP(const Color(0xFF4CAF50)));
  final bag = Path()
    ..moveTo(26, 46)
    ..lineTo(74, 46)
    ..lineTo(70, 88)
    ..lineTo(30, 88)
    ..close();
  canvas.drawPath(bag, fillP(c.accent));
  canvas.drawPath(bag, strokeP(c.ink, 2.6));
  canvas.drawArc(const Rect.fromLTRB(38, 36, 62, 58), math.pi, math.pi, false, strokeP(c.ink, 2.6));
  _heart(canvas, const Offset(50, 68), 5, c.paper);
  canvas.restore();
}

// ----------------------------------------------------------------- Remind
/// Reminding them of Allah: a speech bubble with a crescent and typing dots.
void remindPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 46), 44, c.accent, done);
  final bubble = Path()
    ..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(14, 20, 86, 70), const Radius.circular(16)))
    ..moveTo(30, 68)
    ..lineTo(24, 86)
    ..lineTo(44, 69);
  canvas.drawPath(bubble, fillP(c.paper));
  canvas.drawPath(bubble, strokeP(c.ink, 2.8));
  final moon = Path.combine(
    PathOperation.difference,
    Path()..addOval(Rect.fromCircle(center: const Offset(30, 45), radius: 9)),
    Path()..addOval(Rect.fromCircle(center: const Offset(34, 42), radius: 7.5)),
  );
  canvas.drawPath(moon, fillP(c.accent));
  for (var i = 0; i < 3; i++) {
    final double up = -4 * math.max(0.0, wave(t, 2, -i / 6));
    canvas.drawCircle(Offset(52 + i * 11, 46 + up), 3.6, fillP(c.ink));
  }
}

// -------------------------------------------------------------------- Eye
/// Lowering the gaze: an eye that blinks and looks down; closes calmly when done.
void eyePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final blink = (t % 0.5) > 0.45 ? 1.0 : 0.0;
  final lower = ease(pingPong(t)) * 0.5 + done * 0.5 + blink * 0.5;
  final lid = lower.clamp(0.0, 1.0);
  final eye = Path()
    ..moveTo(10, 50)
    ..quadraticBezierTo(50, 14, 90, 50)
    ..quadraticBezierTo(50, 86, 10, 50)
    ..close();
  canvas.save();
  canvas.clipPath(eye);
  canvas.drawPath(eye, fillP(c.paper));
  final look = Offset(50, 52 + 8 * lid);
  canvas.drawCircle(look, 16, fillP(c.accent));
  canvas.drawCircle(look, 7, fillP(c.ink));
  canvas.drawCircle(look + const Offset(-4, -4), 2.5, fillP(Colors.white));
  // upper lid closing
  final lidY = 14 + 58 * lid;
  canvas.drawRect(Rect.fromLTRB(0, 0, 100, lidY), fillP(c.soft.withValues(alpha: 1)));
  canvas.drawRect(Rect.fromLTRB(0, 0, 100, lidY), fillP(c.ink.withValues(alpha: 0.25)));
  canvas.restore();
  canvas.drawPath(eye, strokeP(c.ink, 3));
  // lashes on the lid line
  final ly = (14 + 58 * lid).clamp(32.0, 72.0);
  for (var i = 0; i < 5; i++) {
    final x = 26.0 + i * 12;
    canvas.drawLine(Offset(x, ly), Offset(x - 2, ly + 7), strokeP(c.ink, 2));
  }
  doneSparkles(canvas, done, c.accent);
}

// ------------------------------------------------------------------ Hijab
/// A woman in hijab; the fabric edge sways gently.
void hijabPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 50), 46, c.accent, done);
  final sway = 3 * wave(t, 1);
  // shoulders / abaya
  final body = Path()
    ..moveTo(14, 96)
    ..quadraticBezierTo(18, 66, 50, 62)
    ..quadraticBezierTo(82, 66, 86, 96)
    ..close();
  canvas.drawPath(body, fillP(c.ink));
  // hijab outer
  final hijab = Path()
    ..moveTo(28, 76 + sway * 0.3)
    ..quadraticBezierTo(22, 40, 34, 24)
    ..quadraticBezierTo(50, 8, 66, 24)
    ..quadraticBezierTo(78, 40, 72 + sway, 78)
    ..quadraticBezierTo(50, 88 + sway, 28, 76 + sway * 0.3)
    ..close();
  canvas.drawPath(hijab, fillP(c.accent));
  canvas.drawPath(hijab, strokeP(c.ink, 2.2));
  // face
  canvas.drawOval(Rect.fromCenter(center: const Offset(50, 44), width: 26, height: 32), fillP(const Color(0xFFF2D3B1)));
  // closed calm eyes + smile
  final eyeP = strokeP(c.ink, 1.8);
  canvas.drawArc(Rect.fromCenter(center: const Offset(44, 42), width: 6, height: 4), 0, math.pi, false, eyeP);
  canvas.drawArc(Rect.fromCenter(center: const Offset(56, 42), width: 6, height: 4), 0, math.pi, false, eyeP);
  canvas.drawArc(Rect.fromCenter(center: const Offset(50, 51), width: 8, height: 5), 0.2, math.pi - 0.4, false, eyeP);
  // pin on the hijab
  canvas.drawCircle(Offset(64 + sway * 0.3, 62), 2.4, fillP(c.paper));
  doneSparkles(canvas, done, c.accent);
}

// ----------------------------------------------------------------- Target
/// Task of the day: an arrow flies in and hits the bullseye.
void targetPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  const center = Offset(44, 54);
  final wobble = t > 0.45 && t < 0.7 ? 2 * math.sin((t - 0.45) * 60) * (0.7 - t) * 4 : 0.0;
  for (var i = 4; i >= 1; i--) {
    canvas.drawCircle(center, i * 9.0, fillP(i.isEven ? c.paper : c.accent.withValues(alpha: 0.75)));
    canvas.drawCircle(center, i * 9.0, strokeP(c.ink, 2));
  }
  final fly = ease((t / 0.45).clamp(0.0, 1.0));
  final tip = Offset.lerp(const Offset(130, -10), center + const Offset(2, -2), fly)!;
  canvas.save();
  canvas.translate(tip.dx, tip.dy);
  canvas.rotate(2.45 + wobble * 0.05);
  canvas.drawLine(Offset.zero, const Offset(-34, 0), strokeP(c.ink, 3));
  canvas.drawPath(Path()..moveTo(4, 0)..lineTo(-4, -4)..lineTo(-4, 4)..close(), fillP(c.ink));
  canvas.drawPath(Path()..moveTo(-34, 0)..lineTo(-40, -6)..lineTo(-30, 0)..lineTo(-40, 6)..close(), fillP(c.accent));
  canvas.restore();
  if (t > 0.45 && t < 0.75) {
    final k = (t - 0.45) / 0.3;
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      canvas.drawLine(center + Offset(math.cos(a), math.sin(a)) * (12 + 10 * k),
          center + Offset(math.cos(a), math.sin(a)) * (16 + 12 * k), strokeP(c.accent.withValues(alpha: 1 - k), 2));
    }
  }
  doneSparkles(canvas, done, c.accent);
}

// ------------------------------------------------------------------ Broom
/// Household: a broom sweeping with dust puffs.
void broomPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 60), 44, c.accent, done);
  final a = 0.35 * wave(t, 1.5);
  canvas.save();
  canvas.translate(56, 14);
  canvas.rotate(a);
  canvas.drawLine(Offset.zero, const Offset(0, 56), strokeP(const Color(0xFF9C6B3C), 5));
  final head = Path()
    ..moveTo(-8, 54)
    ..lineTo(8, 54)
    ..lineTo(16, 80)
    ..lineTo(-16, 80)
    ..close();
  canvas.drawPath(head, fillP(c.accent));
  canvas.drawPath(head, strokeP(c.ink, 2.4));
  for (var i = -3; i <= 3; i++) {
    canvas.drawLine(Offset(i * 2.0, 58), Offset(i * 4.5, 80), strokeP(c.ink.withValues(alpha: 0.5), 1.2));
  }
  canvas.restore();
  for (var i = 0; i < 4; i++) {
    final p = (t * 1.5 + i / 4) % 1;
    canvas.drawCircle(Offset(30 - p * 16 + i * 4, 88 - p * 10), 2 + p * 3, fillP(c.ink.withValues(alpha: (1 - p) * 0.3)));
  }
  canvas.drawLine(const Offset(8, 94), const Offset(92, 94), strokeP(c.ink, 2));
}

// ----------------------------------------------------------------- Family
/// Parents corner: two parents with a beating heart above.
void familyPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 40), 44, c.accent, 0.2 + 0.8 * done);
  // father
  canvas.drawPath(
    Path()
      ..moveTo(10, 96)
      ..quadraticBezierTo(14, 66, 36, 64)
      ..quadraticBezierTo(56, 66, 60, 96)
      ..close(),
    fillP(c.ink),
  );
  canvas.drawCircle(const Offset(36, 50), 11, fillP(c.ink));
  canvas.drawArc(Rect.fromCircle(center: const Offset(36, 47), radius: 9.5), math.pi, math.pi, true, fillP(c.paper.withValues(alpha: 0.9)));
  // mother in hijab
  canvas.drawPath(
    Path()
      ..moveTo(42, 96)
      ..quadraticBezierTo(46, 66, 66, 62)
      ..quadraticBezierTo(88, 66, 92, 96)
      ..close(),
    fillP(c.accent),
  );
  canvas.drawCircle(const Offset(66, 52), 13, fillP(c.accent));
  canvas.drawOval(Rect.fromCenter(center: const Offset(65, 53), width: 12, height: 15), fillP(const Color(0xFFF2D3B1)));
  // heart beat
  final beat = 1 + 0.18 * math.max(0, wave(t, 2)) + 0.25 * done;
  canvas.save();
  canvas.translate(51, 22);
  canvas.scale(beat);
  _heart(canvas, Offset.zero, 7, const Color(0xFFE5484D));
  canvas.restore();
}

// ------------------------------------------------------------------ Chest
/// Kids' treasure chest: jiggles while filling, opens with light when full.
void chestPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final open = done.clamp(0.0, 1.0);
  final jiggle = open > 0 ? 0.0 : 0.05 * math.sin(t * math.pi * 2 * 3) * (t % 0.5 < 0.15 ? 1 : 0);
  glow(canvas, const Offset(50, 46), 50, const Color(0xFFFFD54F), open);
  canvas.save();
  canvas.translate(50, 90);
  canvas.rotate(jiggle);
  canvas.translate(-50, -90);
  // light beams
  if (open > 0) {
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + (i - 2) * 0.35;
      canvas.drawLine(const Offset(50, 54), Offset(50 + math.cos(a) * 46 * open, 54 + math.sin(a) * 46 * open),
          strokeP(const Color(0xFFFFE082).withValues(alpha: 0.8), 4));
    }
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1;
      canvas.drawCircle(Offset(40 + i * 10, 52 - p * 30), 3.5, fillP(const Color(0xFFFFC107).withValues(alpha: 1 - p)));
    }
  }
  // box
  final box = RRect.fromRectAndRadius(const Rect.fromLTRB(20, 54, 80, 90), const Radius.circular(4));
  canvas.drawRRect(box, fillP(const Color(0xFFB0703A)));
  canvas.drawRRect(box, strokeP(c.ink, 2.6));
  canvas.drawLine(const Offset(20, 66), const Offset(80, 66), strokeP(const Color(0xFFFFC107), 4));
  // lid (rotates open around the back hinge)
  canvas.save();
  canvas.translate(80, 54);
  canvas.rotate(-1.9 * open);
  final lid = Path()
    ..moveTo(-60, 0)
    ..quadraticBezierTo(-30, -26, 0, 0)
    ..close();
  canvas.drawPath(lid, fillP(const Color(0xFFC6824A)));
  canvas.drawPath(lid, strokeP(c.ink, 2.6));
  canvas.drawLine(const Offset(-30, -13), const Offset(-30, 0), strokeP(const Color(0xFFFFC107), 4));
  canvas.restore();
  // lock
  canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(45, 60, 55, 72), const Radius.circular(2)), fillP(const Color(0xFFFFC107)));
  canvas.restore();
}

// ------------------------------------------------------------------ Water
/// A drop falling into water with ripples.
void waterDropPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 60), 44, c.accent, done);
  final fall = ease((t / 0.55).clamp(0.0, 1.0));
  if (t < 0.55) {
    final y = 8 + fall * 60;
    final drop = Path()
      ..moveTo(50, y - 14)
      ..quadraticBezierTo(62, y, 50, y + 8)
      ..quadraticBezierTo(38, y, 50, y - 14);
    canvas.drawPath(drop, fillP(c.accent));
    canvas.drawPath(drop, strokeP(c.ink, 2));
  }
  // ripples
  if (t >= 0.5) {
    final k = (t - 0.5) / 0.5;
    for (var i = 0; i < 2; i++) {
      final r = (k - i * 0.25).clamp(0.0, 1.0);
      canvas.drawOval(Rect.fromCenter(center: const Offset(50, 76), width: 20 + r * 60, height: 6 + r * 14),
          strokeP(c.accent.withValues(alpha: 1 - r), 2.4));
    }
    canvas.drawCircle(Offset(50, 70 - 14 * math.sin(k * math.pi)), 3 * (1 - k), fillP(c.accent));
  }
  canvas.drawOval(const Rect.fromLTRB(14, 72, 86, 82), strokeP(c.ink.withValues(alpha: 0.5), 1.6));
}

// ----------------------------------------------------------------- Course
/// Online course: a laptop whose lesson progress fills, cap bobbing above.
void coursePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 50), 46, c.accent, done);
  final screen = RRect.fromRectAndRadius(const Rect.fromLTRB(18, 30, 82, 70), const Radius.circular(4));
  canvas.drawRRect(screen, fillP(c.soft));
  canvas.drawRRect(screen, strokeP(c.ink, 2.6));
  // base
  final base = Path()
    ..moveTo(10, 76)
    ..lineTo(90, 76)
    ..lineTo(84, 70)
    ..lineTo(16, 70)
    ..close();
  canvas.drawPath(base, fillP(c.paper));
  canvas.drawPath(base, strokeP(c.ink, 2.4));
  // lesson list ticking off
  for (var i = 0; i < 3; i++) {
    final y = 40.0 + i * 9;
    final on = done > 0.5 || (t * 3) % 3 > i;
    canvas.drawCircle(Offset(28, y), 2.6, fillP(on ? c.accent : c.paper));
    canvas.drawCircle(Offset(28, y), 2.6, strokeP(c.ink, 1.2));
    canvas.drawLine(Offset(34, y), Offset(70 - i * 6, y), strokeP(c.ink.withValues(alpha: 0.4), 2));
  }
  // graduation cap bobbing
  final b = -3 * wave(t, 1);
  canvas.save();
  canvas.translate(0, b);
  final cap = Path()
    ..moveTo(50, 8)
    ..lineTo(72, 17)
    ..lineTo(50, 26)
    ..lineTo(28, 17)
    ..close();
  canvas.drawPath(cap, fillP(c.ink));
  canvas.drawRect(const Rect.fromLTRB(40, 20, 60, 27), fillP(c.ink));
  canvas.drawLine(const Offset(72, 17), const Offset(72, 27), strokeP(c.accent, 1.6));
  canvas.drawCircle(const Offset(72, 28), 2, fillP(c.accent));
  canvas.restore();
  doneSparkles(canvas, done, c.accent);
}

// ----------------------------------------------------------------- Series
/// A video series: film strip sliding by, episodes lighting up.
void seriesPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 50), 46, c.accent, done);
  canvas.save();
  canvas.clipRect(const Rect.fromLTRB(6, 20, 94, 80));
  final shift = -(t * 30) % 30;
  canvas.drawRect(const Rect.fromLTRB(0, 28, 100, 72), fillP(c.ink));
  for (double x = shift - 30; x < 110; x += 30) {
    // sprocket holes
    for (double hx = x; hx < x + 30; hx += 7.5) {
      canvas.drawRect(Rect.fromLTWH(hx + 1.5, 30.5, 4, 3), fillP(c.paper));
      canvas.drawRect(Rect.fromLTWH(hx + 1.5, 66.5, 4, 3), fillP(c.paper));
    }
    final frame = Rect.fromLTWH(x + 3, 37, 24, 26);
    final idx = ((x - shift) / 30).round();
    final lit = done > 0.5 || idx.isEven;
    canvas.drawRect(frame, fillP(lit ? c.accent.withValues(alpha: 0.85) : c.soft));
    final tri = Path()
      ..moveTo(frame.center.dx - 4, frame.center.dy - 6)
      ..lineTo(frame.center.dx + 6, frame.center.dy)
      ..lineTo(frame.center.dx - 4, frame.center.dy + 6)
      ..close();
    canvas.drawPath(tri, fillP(c.paper));
  }
  canvas.restore();
  doneSparkles(canvas, done, c.accent);
}

// ---------------------------------------------------------------- Podcast
/// A podcast: a microphone with sound waves pulsing out.
void podcastPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 42), 44, c.accent, done);
  for (var i = 0; i < 3; i++) {
    final p = (t + i / 3) % 1;
    final r = 24 + p * 18;
    final a = (1 - p);
    final rect = Rect.fromCircle(center: const Offset(50, 40), radius: r);
    canvas.drawArc(rect, -0.7, 1.4, false, strokeP(c.accent.withValues(alpha: a), 2.6));
    canvas.drawArc(rect, math.pi - 0.7, 1.4, false, strokeP(c.accent.withValues(alpha: a), 2.6));
  }
  final head = RRect.fromRectAndRadius(const Rect.fromLTRB(40, 16, 60, 52), const Radius.circular(10));
  canvas.drawRRect(head, fillP(c.ink));
  for (var i = 0; i < 4; i++) {
    canvas.drawLine(Offset(43, 24.0 + i * 6), Offset(57, 24.0 + i * 6), strokeP(c.paper.withValues(alpha: 0.5), 1.2));
  }
  canvas.drawArc(const Rect.fromLTRB(32, 30, 68, 62), 0, math.pi, false, strokeP(c.ink, 3));
  canvas.drawLine(const Offset(50, 62), const Offset(50, 78), strokeP(c.ink, 3));
  canvas.drawLine(const Offset(38, 80), const Offset(62, 80), strokeP(c.ink, 3.5));
}

// ---------------------------------------------------------------- Swimmer
/// Swimming: a swimmer doing front crawl through waves.
void swimmerPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 55), 46, c.accent, done);
  final bob = 2 * wave(t, 2);
  // body (horizontal) + head
  canvas.drawLine(Offset(30, 56 + bob), Offset(68, 54 + bob), strokeP(c.ink, 9));
  canvas.drawCircle(Offset(74, 50 + bob), 6.5, fillP(c.ink));
  canvas.drawArc(Rect.fromCircle(center: Offset(74, 50 + bob), radius: 6.5), math.pi, math.pi, true, fillP(c.accent));
  // arms: windmill
  for (final ph in [0.0, 0.5]) {
    final a = (t + ph) * 2 * math.pi;
    final shoulder = Offset(62, 53 + bob);
    final hand = shoulder + Offset(math.cos(a) * 18, -math.sin(a).abs() * 16 * (math.sin(a) > 0 ? 1 : 0.3));
    canvas.drawLine(shoulder, hand, strokeP(c.ink, 5));
  }
  // kicking legs
  final k = 5 * wave(t, 4);
  canvas.drawLine(Offset(30, 56 + bob), Offset(16, 54 + bob + k), strokeP(c.ink, 5));
  canvas.drawLine(Offset(30, 57 + bob), Offset(16, 59 + bob - k), strokeP(c.ink, 5));
  // water waves
  for (var row = 0; row < 3; row++) {
    final y = 62.0 + row * 9;
    final path = Path()..moveTo(0, y);
    for (double x = 0; x <= 100; x += 2) {
      path.lineTo(x, y + math.sin(x / 9 + t * 2 * math.pi + row) * 2.4);
    }
    canvas.drawPath(path, strokeP(c.accent.withValues(alpha: 0.8 - row * 0.2), 2.4));
  }
  // splash
  final sp = (t * 2) % 1;
  for (var i = 0; i < 3; i++) {
    canvas.drawCircle(Offset(14 - sp * 6 + i * 3, 52 - sp * 10 + i * 2), 1.8 * (1 - sp), fillP(c.accent));
  }
  doneSparkles(canvas, done, c.accent);
}

// ----------------------------------------------------------------- Runner
/// Running: side-view runner with swinging arms and legs, ground moving.
void runnerPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 50), 46, c.accent, done);
  final a = t * 2 * math.pi * 2;
  final bob = -2 * math.sin(a * 2).abs();
  const hip = Offset(50, 56);
  final h = hip + Offset(0, bob);
  final neck = h + const Offset(4, -24);
  // legs
  for (final ph in [0.0, math.pi]) {
    final sw = math.sin(a + ph);
    final knee = h + Offset(sw * 10, 14);
    final foot = knee + Offset(sw * 6 - 4, 14 - (sw > 0 ? 0 : 4));
    canvas.drawPath(Path()..moveTo(h.dx, h.dy)..lineTo(knee.dx, knee.dy)..lineTo(foot.dx, foot.dy), strokeP(c.ink, 6));
  }
  // torso + head
  canvas.drawLine(h, neck, strokeP(c.accent, 10));
  canvas.drawCircle(neck + const Offset(3, -8), 7, fillP(c.ink));
  // arms
  for (final ph in [math.pi, 0.0]) {
    final sw = math.sin(a + ph);
    final elbow = neck + Offset(-sw * 9, 10);
    final hand = elbow + Offset(6 - sw * 3, -4);
    canvas.drawPath(Path()..moveTo(neck.dx, neck.dy + 2)..lineTo(elbow.dx, elbow.dy)..lineTo(hand.dx, hand.dy), strokeP(c.ink, 5));
  }
  // ground with speed lines
  canvas.drawLine(const Offset(10, 86), const Offset(90, 86), strokeP(c.ink, 2));
  for (var i = 0; i < 4; i++) {
    final x = 90 - ((t * 120 + i * 25) % 100);
    canvas.drawLine(Offset(x, 91), Offset(x + 10, 91), strokeP(c.ink.withValues(alpha: 0.4), 1.6));
    canvas.drawLine(Offset(x - 6, 40.0 + i * 8), Offset(x + 2, 40.0 + i * 8), strokeP(c.accent.withValues(alpha: 0.3), 1.6));
  }
  doneSparkles(canvas, done, c.accent);
}

// ---------------------------------------------------------------- Wallet
/// A wallet with a coin dropping in; the stack grows when the day's log is done.
void walletPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 56), 44, c.accent, done);
  // falling coin (spins as it drops)
  final fall = ease((t / 0.6).clamp(0.0, 1.0));
  if (t < 0.62) {
    final y = 6 + fall * 34;
    final w = 14 * (0.35 + 0.65 * (math.cos(t * math.pi * 6)).abs());
    final coin = Rect.fromCenter(center: Offset(58, y), width: w, height: 14);
    canvas.drawOval(coin, fillP(const Color(0xFFF2C14E)));
    canvas.drawOval(coin, strokeP(c.ink, 1.8));
  }
  // wallet back flap
  final back = RRect.fromRectAndRadius(const Rect.fromLTRB(16, 38, 84, 86), const Radius.circular(8));
  canvas.drawRRect(back, fillP(c.soft));
  canvas.drawRRect(back, strokeP(c.ink, 2.6));
  // notes peeking out
  final bump = 2 * wave(t, 1);
  canvas.drawRect(Rect.fromLTRB(24, 32 - bump, 62, 46), fillP(c.paper));
  canvas.drawRect(Rect.fromLTRB(24, 32 - bump, 62, 46), strokeP(c.ink, 1.8));
  canvas.drawCircle(Offset(43, 39 - bump / 2), 3, strokeP(c.accent, 1.6));
  // front pocket
  final front = Path()
    ..moveTo(16, 50)
    ..quadraticBezierTo(50, 46, 84, 50)
    ..lineTo(84, 78)
    ..quadraticBezierTo(84, 86, 76, 86)
    ..lineTo(24, 86)
    ..quadraticBezierTo(16, 86, 16, 78)
    ..close();
  canvas.drawPath(front, fillP(c.accent.withValues(alpha: 0.85)));
  canvas.drawPath(front, strokeP(c.ink, 2.6));
  // clasp
  final clasp = RRect.fromRectAndRadius(const Rect.fromLTRB(68, 60, 90, 74), const Radius.circular(5));
  canvas.drawRRect(clasp, fillP(c.paper));
  canvas.drawRRect(clasp, strokeP(c.ink, 2.2));
  canvas.drawCircle(const Offset(76, 67), 2.6, fillP(c.ink));
  // stitch line
  for (double x = 22; x < 64; x += 6) {
    canvas.drawLine(Offset(x, 80), Offset(x + 3, 80), strokeP(c.paper.withValues(alpha: 0.8), 1.4));
  }
  doneSparkles(canvas, done, c.accent);
}

// ------------------------------------------------------------------- Care
/// Self-care & pamper: a little cream jar with a heart and rising sparkles.
/// The lid lifts slightly and steam of care rises when the day is logged.
void carePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 56), 44, c.accent, done);
  final lift = 2.5 * wave(t, 1);
  // jar body
  final jar = RRect.fromRectAndRadius(
    Rect.fromCenter(center: const Offset(50, 66), width: 52, height: 40),
    const Radius.circular(10),
  );
  canvas.drawRRect(jar, fillP(c.soft));
  canvas.drawRRect(jar, strokeP(c.ink, 2.4));
  // cream level that rises a little on the loop
  final level = 60 + 2 * wave(t, 1.5);
  canvas.drawPath(
    Path()
      ..moveTo(26, level)
      ..quadraticBezierTo(38, level - 4, 50, level)
      ..quadraticBezierTo(62, level + 4, 74, level)
      ..lineTo(74, 84)
      ..lineTo(26, 84)
      ..close(),
    fillP(c.accent.withValues(alpha: 0.75)),
  );
  canvas.drawRRect(jar, strokeP(c.ink, 2.4));
  // lid, gently bobbing
  final lid = RRect.fromRectAndRadius(
    Rect.fromCenter(center: Offset(50, 40 + lift), width: 58, height: 13),
    const Radius.circular(6),
  );
  canvas.drawRRect(lid, fillP(c.paper));
  canvas.drawRRect(lid, strokeP(c.ink, 2.4));
  // heart on the jar
  final beat = 1 + 0.08 * wave(t, 2);
  canvas.save();
  canvas.translate(50, 68);
  canvas.scale(beat);
  final heart = Path()
    ..moveTo(0, 8)
    ..cubicTo(-11, 1, -11, -8, -4, -8)
    ..cubicTo(-1, -8, 0, -5, 0, -4)
    ..cubicTo(0, -5, 1, -8, 4, -8)
    ..cubicTo(11, -8, 11, 1, 0, 8)
    ..close();
  canvas.drawPath(heart, fillP(c.paper));
  canvas.drawPath(heart, strokeP(c.ink, 1.8));
  canvas.restore();
  // rising sparkles (only when something was logged)
  if (done > 0.02) {
    for (var i = 0; i < 3; i++) {
      final p = (t + i / 3) % 1;
      sparkle(
        canvas,
        Offset(34 + i * 16 + math.sin(p * 6) * 3, 34 - p * 22),
        (1 - p) * 4 * done.clamp(0.0, 1.0),
        c.accent.withValues(alpha: (1 - p).clamp(0.0, 1.0)),
      );
    }
  }
  doneSparkles(canvas, done, c.accent);
}

// ------------------------------------------------------------------ Cycle
/// Rest days: a crescent moon resting over a soft pillow, one small star.
/// Deliberately calm — nothing in this section should look like an alarm.
void cyclePainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  glow(canvas, const Offset(50, 50), 44, c.accent, done);
  final breathe = 1 + 0.03 * wave(t, 1);
  // pillow
  final pillow = RRect.fromRectAndRadius(
    Rect.fromCenter(center: const Offset(50, 72), width: 62 * breathe, height: 26),
    const Radius.circular(13),
  );
  canvas.drawRRect(pillow, fillP(c.soft));
  canvas.drawRRect(pillow, strokeP(c.ink, 2.4));
  // a soft seam across the pillow
  canvas.drawLine(
    Offset(50 - 22 * breathe, 72),
    Offset(50 + 22 * breathe, 72),
    strokeP(c.ink.withValues(alpha: 0.35), 1.4),
  );
  // crescent moon, gently bobbing
  final bob = 2.2 * wave(t, 1, 0.25);
  final centre = Offset(50, 38 + bob);
  canvas.drawCircle(centre, 20, fillP(c.accent));
  canvas.drawCircle(centre, 20, strokeP(c.ink, 2.4));
  canvas.drawCircle(centre.translate(9, -5), 16, fillP(c.paper));
  // one small star
  sparkle(canvas, Offset(76, 28 + bob * 0.6), 3.4, c.accent);
  sparkle(canvas, Offset(24, 40 - bob * 0.4), 2.4, c.accent.withValues(alpha: 0.7));
  doneSparkles(canvas, done, c.accent);
}
