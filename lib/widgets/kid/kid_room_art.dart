import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/docs/kid_room.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/ink.dart';
import '../../logic/room_look.dart';
import '../illustrations/base.dart';
import '../illustrations/coach.dart';
import '../illustrations/coach_pose.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/figures.dart' show FigureStyle;
import '../illustrations/room.dart' show hangInk, roomAt;

/// The child's room, drawn by the same hand as the coach's: what stands still,
/// then what moves in it. Everything is measured in [roomAt]'s units.

const _wood = Color(0xFFB9824F), _dark = Color(0xFF8A5B38), _gold = Color(0xFFE2AC48), _green = Color(0xFF4F8472);
const _red = Color(0xFFB8564B), _cream = Color(0xFFFFF6E3), _leaf = Color(0xFF6E9A5E), _clay = Color(0xFFC9704F), _blue = Color(0xFF6F93B0);
const _plum = Color(0xFF8C6A9C), _ink = Color(0xFF3B2A22);

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
Color _shade(Color c, [double by = 0.22]) => _mix(c, const Color(0xFF3A2A3E), by);
Color _tint(Color c, [double by = 0.3]) => _mix(c, const Color(0xFFFFFBEF), by);
Path _poly(List<Offset> p) => Path()..addPolygon(p, true);
Path _flat(double x0, double y0, double x1, double y1, [double z = 0]) => _poly([roomAt(x0, y0, z), roomAt(x1, y0, z), roomAt(x1, y1, z), roomAt(x0, y1, z)]);
Path _alongX(double y, double x0, double z0, double x1, double z1) => _poly([roomAt(x0, y, z0), roomAt(x1, y, z0), roomAt(x1, y, z1), roomAt(x0, y, z1)]);
Path _alongY(double x, double y0, double z0, double y1, double z1) => _poly([roomAt(x, y0, z0), roomAt(x, y1, z0), roomAt(x, y1, z1), roomAt(x, y0, z1)]);
void _box(Canvas c, double x0, double y0, double z0, double x1, double y1, double z1, Color color, {Color? top}) => c
  ..drawPath(_alongX(y1, x0, z0, x1, z1), fillP(color))
  ..drawPath(_alongY(x1, y0, z0, y1, z1), fillP(_shade(color, 0.16)))
  ..drawPath(_flat(x0, y0, x1, y1, z1), fillP(top ?? _tint(color)));
Rect _disc(Offset at, double r) => Rect.fromCenter(center: at, width: r * 48, height: r * 24.6);
CrayonCanvas crayon(Canvas canvas, [int hand = 0]) => CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: _ink, hand: hand);

double ez(double t, double a, double b, [Curve c = Curves.easeInOut]) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

/// What a layer picture covers, in room units.
const layerBox = Rect.fromLTWH(-120, -70, 580, 470);
final bowlAt = roomAt(0.95, 0.85, 2.3) + const Offset(0, -12);
final chestAt = roomAt(11.45, 8.1, 1.1);
/// The house's jar, on the floor in front of the toy box.
final kidJarAt = roomAt(8.6, 10.9) + const Offset(71, 28);

/// The jar they save up in for a season, across the floor from it.
final kidSeasonAt = kidJarAt + const Offset(-106, 0);
final tableAt = roomAt(11.7, 3.7);
final tentDoor = roomAt(3.9, 4.3, 1.4);
Offset lampAt(int i) => roomAt(0, 0.75 + i * 1.18, 8.1 - math.sin((i + 0.5) / 5 * math.pi) * 0.35);

/// Where the big stickers go.
final starSpots = [
  roomAt(5.0, 0, 8.7), roomAt(0, 1.4, 9.7), roomAt(4.55, 0, 6.6), roomAt(8.2, 0, 9.9), roomAt(1.0, 0, 8.4), roomAt(0, 4.2, 9.7), roomAt(11.0, 0, 9.9), roomAt(2.0, 0, 9.2), //
  roomAt(0, 5.6, 10.2), roomAt(4.6, 0, 5.2), roomAt(6.9, 0, 9.5), roomAt(0.55, 0, 6.7), roomAt(0, 2.8, 10.3), roomAt(3.2, 0, 8.3), roomAt(9.6, 0, 9.4), roomAt(4.2, 0, 9.3), //
  roomAt(0, 7.1, 9.9), roomAt(0.85, 0, 5.3), roomAt(12.3, 0, 9.5), roomAt(4.75, 0, 7.8), roomAt(0, 1.3, 5.9), roomAt(3.3, 0, 10.2), roomAt(2.0, 0, 7.95), roomAt(6.0, 0, 10.4),
];

/// The older stars, small, higher up. Past these many the wall is a full sky.
const skyHolds = 240;
Offset skySpot(int i) {
  final u = (i * 0.61803) % 1, v = (i * 0.7548 + 0.31) % 1, right = i.isEven;
  final z = 10.9 + v * (right ? 5.0 : 5.6), along = 0.3 + u * (right ? 14.0 : 13.0);
  return right ? roomAt(along, 0, z) : roomAt(0, along, z);
}

const starColours = [Color(0xFFF2B93B), Color(0xFFE58A9B), Color(0xFF7FB8CF), Color(0xFF9DBF7A)];

// ------------------------------------------------------------------ still

void paintBack(Canvas plain, Ambience around, List<KidRow> rows, {bool ar = true}) {
  final c = crayon(plain), sun = around.light.stars, look = around.look;
  final (dayL, dayR) = switch (look) {
    RoomLook.egypt => (const Color(0xFFBFDDDF), const Color(0xFFF8D9A6)),
    RoomLook.hijaz => (const Color(0xFFC9DECB), const Color(0xFFFBE8C4)),
    RoomLook.jeddah => (const Color(0xFFBCDCE8), const Color(0xFFFCEBCB)),
    _ => (const Color(0xFFBFDDDF), const Color(0xFFFBE2AE)),
  };
  final left = _mix(dayL, const Color(0xFFBFD0EC), sun), right = _mix(dayR, const Color(0xFFE3D3EE), sun), boards = _mix(const Color(0xFFE6BD8C), const Color(0xFFE2BFA8), sun);
  for (final (p, col) in [(_alongY(0, 0, -0.1, 18, 26), left), (_alongX(0, 0, -0.1, 18, 26), right), (_flat(0, 0, 26, 26), boards)]) {
    plain.drawPath(p, Paint()..color = _mix(const Color(0xFFFFFBF2), col, 0.88));
    plain
      ..save()
      ..clipPath(p);
    final box = p.getBounds(), pen = Paint()
      ..color = Colors.white.withValues(alpha: 0.22)
      ..strokeWidth = 0.9;
    for (var x = box.left - box.height; x < box.right; x += 5.2) {
      plain.drawLine(Offset(x, box.bottom), Offset(x + box.height * 0.75, box.top), pen);
    }
    plain.restore();
  }
  for (var i = 1; i < 26; i++) {
    c.drawLine(roomAt(0, i.toDouble()), roomAt(26, i.toDouble()), strokeP(const Color(0x55946038), 0.8));
  }
  // painted hills along the foot of both walls
  void hills(Offset Function(double u, double z) on, Color a, Color b) {
    for (final (col, h, k, f) in [(a, 1.9, 0.5, 1.0), (b, 1.15, 0.35, 2.2)]) {
      final p = Path()..moveTo(on(0, 0.35).dx, on(0, 0.35).dy);
      for (var i = 0; i <= 40; i++) {
        final u = i * 0.42, o = on(u, h + math.sin(u * 1.1 + f) * k);
        p.lineTo(o.dx, o.dy);
      }
      p
        ..lineTo(on(16.8, 0.35).dx, on(16.8, 0.35).dy)
        ..close();
      c.drawPath(p, fillP(col));
    }
  }

  hills((u, z) => roomAt(0, u, z), const Color(0xFFA3C9A8), const Color(0xFF86B48F));
  hills((u, z) => roomAt(u, 0, z), const Color(0xFFF0C987), const Color(0xFFE2B06E));
  c
    ..drawPath(_alongY(0, 0, 0, 17, 0.4), fillP(_cream))
    ..drawPath(_alongX(0, 0, 0, 17, 0.4), fillP(_cream))
    ..drawLine(roomAt(0, 0), roomAt(0, 0, 26), strokeP(const Color(0x88705038), 1.2));
  _window(c, plain, around);
  // the cabinet under the fish
  _box(c, 0.2, 0.15, 0, 1.75, 1.6, 2.3, const Color(0xFF8FB0A0));
  c
    ..drawPath(_alongX(1.6, 0.35, 0.25, 1.6, 2.05), strokeP(const Color(0xFF4E7364), 1))
    ..drawCircle(roomAt(1.4, 1.6, 1.2), 1.5, fillP(_gold));
  _bed(c);
  _basin(c, plain);
  _timetable(c, plain, rows, ar);
  // the round play rug
  final rug = roomAt(6.6, 6.6);
  final (edge, field) = switch (look) { RoomLook.egypt => (const Color(0xFF8E3A3A), const Color(0xFF3F7F8C)), RoomLook.hijaz => (_green, const Color(0xFFB8564B)), RoomLook.jeddah => (const Color(0xFF3F7FA0), const Color(0xFF7FB8CF)), _ => (_red, _blue) };
  for (final (r, col) in [(2.75, edge), (2.45, _cream), (2.2, field), (1.5, _gold), (0.95, _cream)]) {
    c.drawOval(_disc(rug, r), fillP(col));
  }
  for (var i = 0; i < 14; i++) {
    final a = i * math.pi / 7;
    c.drawCircle(rug + Offset(math.cos(a) * 1.86 * 24, math.sin(a) * 1.86 * 12.3), 2.4, fillP(_cream));
  }
}

void _window(Canvas c, Canvas plain, Ambience around) {
  const x0 = 1.5, x1 = 4.1, z0 = 3.9, z1 = 7.2;
  final look = around.look, light = around.light, night = light.stars > 0.5;
  final frame = look.roshan ? const Color(0xFF4F8472) : _dark;
  c.drawPath(_alongX(0, x0 - 0.22, z0 - 0.22, x1 + 0.22, z1 + 0.22), fillP(frame));
  final glass = _alongX(0, x0, z0, x1, z1), box = glass.getBounds();
  plain
    ..save()
    ..clipPath(glass)
    ..drawRect(box, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light.skyTop, light.skyLow]).createShader(box));
  if (night) {
    for (final (x, z) in const [(1.8, 6.6), (2.4, 5.9), (3.7, 6.3), (3.3, 5.3)]) {
      sparkle(plain, roomAt(x, 0, z), 2.6, const Color(0xFFFFEFC2));
    }
    plain
      ..drawCircle(roomAt(2.9, 0, 6.4), 7, Paint()..color = const Color(0xFFFFF1CC))
      ..drawCircle(roomAt(2.9, 0, 6.4) + const Offset(3.4, -2), 6, Paint()..color = light.skyTop);
  } else if (light.sun case final sun?) {
    c.drawCircle(roomAt(1.9 + sun * 1.8, 0, 5.2 + math.sin(sun * math.pi) * 1.2), 7, fillP(const Color(0xFFFFCB4A)));
  }
  Color out(Color day) => _mix(day, const Color(0xFF2B4A6C), light.stars);
  switch (look) {
    case RoomLook.egypt:
      // a minaret and a dome over the Nile
      c
        ..drawPath(_alongX(0, 2.0, z0, 2.3, 6.3), fillP(out(const Color(0xFFE2C08C))))
        ..drawPath(_poly([roomAt(1.95, 0, 6.3), roomAt(2.35, 0, 6.3), roomAt(2.15, 0, 6.9)]), fillP(out(const Color(0xFFD0A268))))
        ..drawCircle(roomAt(3.2, 0, 4.9), 11, fillP(out(const Color(0xFFD9B27C))))
        ..drawPath(_alongX(0, x0, z0, x1, 4.6), fillP(out(const Color(0xFF6FB0C8))));
    case RoomLook.hijaz:
      for (final (x, r) in const [(1.8, 17.0), (3.6, 21.0)]) {
        c.drawPath(_poly([roomAt(x - 1.3, 0, z0), roomAt(x, 0, z0) + Offset(0, -r * 1.5), roomAt(x + 1.4, 0, z0)]), fillP(out(const Color(0xFFB08A6C))));
      }
      c.drawPath(_alongX(0, 2.3, z0, 3.1, 5.0), fillP(out(const Color(0xFFF6EBDC))));
    case RoomLook.jeddah:
      c
        ..drawPath(_alongX(0, x0, z0, x1, 5.1), fillP(out(const Color(0xFF55A9C6))))
        ..drawPath(_poly([roomAt(2.7, 0, 4.8), roomAt(3.6, 0, 4.8), roomAt(2.9, 0, 6.0)]), fillP(out(Colors.white)));
    case _:
      // the same garden as the other window's
      for (final (x, r, col) in const [(1.7, 13.0, Color(0xFF6DB06B)), (3.9, 15.0, Color(0xFF4FA06A)), (2.8, 9.0, Color(0xFF9CC46A))]) {
        c.drawCircle(roomAt(x, 0, 4.4), r, fillP(out(col)));
      }
  }
  plain.restore();
  c
    ..drawLine(roomAt((x0 + x1) / 2, 0, z0), roomAt((x0 + x1) / 2, 0, z1), strokeP(_cream, 2.4))
    ..drawLine(roomAt(x0, 0, 5.5), roomAt(x1, 0, 5.5), strokeP(_cream, 2.4));
  if (look.roshan) {
    // the foot of the wooden bay, and its crown
    c.drawPath(_alongX(0, x0 - 0.3, z0 - 0.9, x1 + 0.3, z0 - 0.1), fillP(frame));
    for (var i = 0; i < 6; i++) {
      c.drawLine(roomAt(x0 + i * 0.52, 0, z0 - 0.8), roomAt(x0 + i * 0.52, 0, z0 - 0.2), strokeP(_tint(frame), 1.3));
    }
    c.drawPath(_poly([roomAt(x0 - 0.3, 0, z1 + 0.2), roomAt(x1 + 0.3, 0, z1 + 0.2), roomAt(x1 - 0.2, 0, z1 + 0.6), roomAt((x0 + x1) / 2, 0, z1 + 0.95), roomAt(x0 + 0.2, 0, z1 + 0.6)]), fillP(frame));
  } else if (look == RoomLook.egypt) {
    // a fan of coloured glass
    final m = (x0 + x1) / 2;
    for (var i = 0; i < 5; i++) {
      Offset on(double a, double r) => roomAt(m - math.cos(a) * r, 0, z1 + 0.22 + math.sin(a) * r * 0.75);
      final a = i * math.pi / 5, b = a + math.pi / 5;
      c.drawPath(_poly([on(a, 0), on(a, 1.45), on((a + b) / 2, 1.55), on(b, 1.45)]), fillP(const [_red, _gold, _green, _blue, _plum][i]));
    }
  }
}

void _bed(Canvas c) {
  const x0 = 2.0, x1 = 6.1, y1 = 2.5;
  _box(c, x0, 0.1, 0.25, x1, y1, 0.95, _wood);
  c.drawPath(_alongY(x0 + 0.12, 0.1, 0.25, y1, 2.6), fillP(_wood));
  _box(c, x0 + 0.15, 0.15, 0.9, x1 - 0.05, y1 - 0.05, 1.3, _cream);
  _box(c, x0 + 0.3, 0.45, 1.3, x0 + 1.15, y1 - 0.35, 1.62, const Color(0xFFF7F1F6));
  // a patchwork quilt
  const cols = [_blue, _gold, Color(0xFFE58A9B), Color(0xFF9DBF7A), _plum];
  for (var i = 0; i < 4; i++) {
    for (var j = 0; j < 3; j++) {
      final a = 3.5 + i * 0.64, b = 0.15 + j * 0.78;
      c.drawPath(_flat(a, b, a + 0.64, b + 0.78, 1.36), fillP(_tint(cols[(i * 2 + j) % 5], 0.15)));
    }
    c.drawPath(_alongX(2.52, 3.5 + i * 0.64, 0.55, 4.14 + i * 0.64, 1.36), fillP(cols[(i * 2 + 3) % 5]));
  }
}

void _teddy(Canvas c, Offset at) {
  const fur = Color(0xFFC08A5A), pale = Color(0xFFEBCFA6);
  c
    ..drawOval(Rect.fromCenter(center: at + const Offset(-7, 0), width: 9, height: 7), fillP(fur))
    ..drawOval(Rect.fromCenter(center: at + const Offset(7, 0), width: 9, height: 7), fillP(fur))
    ..drawOval(Rect.fromCenter(center: at + const Offset(0, -7), width: 17, height: 18), fillP(fur))
    ..drawOval(Rect.fromCenter(center: at + const Offset(0, -6), width: 9, height: 11), fillP(pale))
    ..drawCircle(at + const Offset(-6.5, -25), 3.6, fillP(fur))
    ..drawCircle(at + const Offset(6.5, -25), 3.6, fillP(fur))
    ..drawCircle(at + const Offset(0, -20), 8.6, fillP(fur))
    ..drawOval(Rect.fromCenter(center: at + const Offset(0, -17.6), width: 7.4, height: 5.4), fillP(pale))
    ..drawCircle(at + const Offset(-3, -21.6), 0.9, fillP(_ink))
    ..drawCircle(at + const Offset(3, -21.6), 0.9, fillP(_ink))
    ..drawCircle(at + const Offset(0, -18.8), 1.2, fillP(_ink))
    ..drawPath(_poly([at + const Offset(0, -12), at + const Offset(-6, -15), at + const Offset(-6, -9)]), fillP(_red))
    ..drawPath(_poly([at + const Offset(0, -12), at + const Offset(6, -15), at + const Offset(6, -9)]), fillP(_red));
}

/// The den: the place for Quran, adhkar and stories.
void paintTent(Canvas plain, double lit) {
  final c = crayon(plain);
  const a = 0.5, b = 3.9, y0 = 2.6, y1 = 6.0;
  final top = roomAt(2.2, 4.3, 7.4), front = roomAt(b, y1), far = roomAt(b, y0), side = roomAt(a, y1);
  for (final (base, dx) in [(front, -3.0), (far, -6.0), (side, 6.0)]) {
    c.drawLine(base, top + Offset(dx, -11), strokeP(_dark, 2.4));
  }
  Path face(Offset l, Offset r) => Path()
    ..moveTo(top.dx, top.dy)
    ..quadraticBezierTo((top.dx + l.dx) / 2 + (l.dx < top.dx ? 4 : 0), (top.dy + l.dy) / 2 + 3, l.dx, l.dy)
    ..quadraticBezierTo((l.dx + r.dx) / 2, (l.dy + r.dy) / 2 - 2, r.dx, r.dy)
    ..quadraticBezierTo((top.dx + r.dx) / 2 - (r.dx > top.dx + 5 ? 4 : 0), (top.dy + r.dy) / 2 + 3, top.dx, top.dy)
    ..close();
  void cloth(Path p, Offset l, Offset r, Color base, Color band) {
    c.drawPath(p, fillP(base));
    plain
      ..save()
      ..clipPath(p);
    for (final u in const [0.3, 0.56, 0.84]) {
      final m = Offset.lerp(top, l, u)!, n = Offset.lerp(top, r, u)!;
      c.drawPath(_poly([m, n, Offset.lerp(top, r, u + 0.09)!, Offset.lerp(top, l, u + 0.09)!]), fillP(band));
      for (var i = 0; i < 5; i++) {
        sparkle(c, Offset.lerp(m, n, (i + 0.5) / 5)! + Offset(0, 5 + 13 * u), 2.4, _gold);
      }
    }
    plain.restore();
    c.drawPath(p, strokeP(_shade(band, 0.35), 1.2));
  }

  cloth(face(side, front), side, front, const Color(0xFFF1DDB6), _green);
  cloth(face(front, far), front, far, const Color(0xFFFBEBCB), _green);
  // the way in, with the light on inside
  Offset on(double y, double h) => Offset.lerp(roomAt(b, y), top, h)!;
  final open = Path()
    ..moveTo(on(5.45, 0).dx, on(5.45, 0).dy)
    ..quadraticBezierTo(on(5.0, 0.4).dx - 1, on(5.0, 0.4).dy, on(4.3, 0.62).dx, on(4.3, 0.62).dy)
    ..quadraticBezierTo(on(3.6, 0.4).dx + 1, on(3.6, 0.4).dy, on(3.15, 0).dx, on(3.15, 0).dy)
    ..close();
  c.drawPath(open, fillP(_mix(const Color(0xFFD9975A), const Color(0xFFF7B955), lit)));
  plain
    ..save()
    ..clipPath(open);
  glow(plain, tentDoor + const Offset(0, -22), 34, const Color(0xFFFFF0B0), 1.6);
  c
    ..drawOval(Rect.fromCenter(center: tentDoor + const Offset(7, 8), width: 26, height: 14), fillP(_plum))
    ..drawOval(Rect.fromCenter(center: tentDoor + const Offset(-9, 15), width: 24, height: 13), fillP(_red));
  plain.restore();
  final bk = tentDoor + const Offset(2, 7);
  c
    ..drawPath(_poly([bk + const Offset(-10, 0), bk + const Offset(0, 3), bk + const Offset(0, -6), bk + const Offset(-10, -9)]), fillP(Colors.white))
    ..drawPath(_poly([bk + const Offset(10, -5), bk + const Offset(0, 3), bk + const Offset(0, -6), bk + const Offset(10, -13)]), fillP(Colors.white))
    ..drawPath(open, strokeP(_dark, 1.6))
    // a flap tied to one side
    ..drawPath(
        Path()
          ..moveTo(on(4.3, 0.62).dx, on(4.3, 0.62).dy)
          ..quadraticBezierTo(on(3.7, 0.36).dx + 1, on(3.7, 0.36).dy, on(3.4, 0.2).dx, on(3.4, 0.2).dy)
          ..lineTo(on(2.95, 0.02).dx, on(2.95, 0.02).dy)
          ..quadraticBezierTo(on(3.0, 0.36).dx + 2, on(3.0, 0.36).dy, on(4.3, 0.62).dx, on(4.3, 0.62).dy)
          ..close(),
        fillP(_green))
    ..drawPath(_poly([top + const Offset(-2, -11), top + const Offset(-2, -25), top + const Offset(13, -19)]), fillP(_red))
    ..drawLine(top + const Offset(-2, -8), top + const Offset(-2, -26), strokeP(_dark, 1.6));
}

/// The low table for homework and drawing.
void paintTable(Canvas plain) {
  final c = crayon(plain);
  final t = tableAt;
  for (final o in const [Offset(-15, 1), Offset(15, 1), Offset(0, 8)]) {
    c.drawLine(t + o, t + o + const Offset(0, -14), strokeP(_dark, 3));
  }
  c
    ..drawOval(_disc(t + const Offset(0, -14), 1.0), fillP(_wood))
    ..drawOval(_disc(t + const Offset(0, -16), 1.0), fillP(_tint(_wood)))
    ..drawPath(_poly([t + const Offset(-13, -15), t + const Offset(1, -9), t + const Offset(12, -15), t + const Offset(-2, -21)]), fillP(Colors.white))
    ..drawCircle(t + const Offset(-1, -15), 2.6, fillP(_gold));
  for (final (i, col) in const [_red, _blue, _leaf].indexed) {
    c.drawLine(t + Offset(12.0 + i * 1.5, -13 + i * 3), t + Offset(18.0 + i, -17 + i * 3), strokeP(col, 2));
  }
}

/// The toy box with its lid up.
void paintFront(Canvas plain) {
  final c = crayon(plain);
  const x0 = 10.4, x1 = 12.5, y0 = 7.4, y1 = 8.9;
  c.drawPath(_poly([roomAt(x0, y0, 1.5), roomAt(x1, y0, 1.5), roomAt(x1, y0 - 0.3, 2.9), roomAt(x0, y0 - 0.3, 2.9)]), fillP(_clay));
  c.drawPath(_flat(x0, y0, x1, y1, 1.5), fillP(const Color(0xFF6B4630)));
  c
    ..drawPath(_alongX(y1, x0, 0, x1, 1.5), fillP(_clay))
    ..drawPath(_alongY(x1, y0, 0, y1, 1.5), fillP(_shade(_clay, 0.16)));
  sparkle(c, roomAt((x0 + x1) / 2, y1, 0.8), 8, _cream);
  c.drawPath(_alongX(y1, x0, 1.25, x1, 1.5), fillP(_gold));
}

// ------------------------------------------------------------------ alive

void lantern(Canvas plain, Offset at, double on, double t, int hand) {
  final c = crayon(plain, hand);
  plain
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(math.sin(t * 1.2) * 0.06);
  if (on > 0) glow(plain, const Offset(0, 14), 24, const Color(0xFFFFC24A), 1.4 * on);
  c
    ..drawLine(Offset.zero, const Offset(0, 5), strokeP(_dark, 1.3))
    ..drawPath(_poly(const [Offset(-2.5, 5), Offset(2.5, 5), Offset(7, 10), Offset(5, 22), Offset(-5, 22), Offset(-7, 10)]), fillP(_gold))
    ..drawPath(_poly(const [Offset(-1.6, 8), Offset(1.6, 8), Offset(4, 11), Offset(3, 19), Offset(-3, 19), Offset(-4, 11)]), fillP(_mix(const Color(0xFF8D8A96), const Color(0xFFFFEE9E), on)))
    ..drawLine(const Offset(-6, 23), const Offset(6, 23), strokeP(_dark, 2));
  plain.restore();
}

void ropes(Canvas plain) {
  final from = roomAt(0, 0.05, 8.5), rope = Path()..moveTo(from.dx, from.dy);
  for (var i = 0; i < 5; i++) {
    rope.quadraticBezierTo(lampAt(i).dx + 7, lampAt(i).dy - 1, lampAt(i).dx, lampAt(i).dy);
  }
  final end = roomAt(0, 7.6, 8.8);
  rope.lineTo(end.dx, end.dy);
  crayon(plain).drawPath(rope, strokeP(_dark, 1.2));
}

/// A fish in a bowl. [joy] runs 0 to 1 while it turns a somersault, and every
/// glass the child drinks brings it [friends].
void bowl(Canvas plain, double t, double joy, int friends, int hand) {
  final c = crayon(plain, hand), at = bowlAt;
  final glass = Path()..addOval(Rect.fromCenter(center: at, width: 38, height: 32));
  plain.drawPath(glass, Paint()..color = const Color(0xFFEAF5F5));
  plain
    ..save()
    ..clipPath(glass);
  c.drawPath(_poly([at + Offset(-22, -8 + math.sin(t * 2)), at + Offset(22, -8 - math.sin(t * 2)), at + const Offset(22, 20), at + const Offset(-22, 20)]), fillP(const Color(0xFF9AD0E0)));
  c.drawOval(Rect.fromCenter(center: at + const Offset(0, 16), width: 34, height: 9), fillP(_gold));
  for (final x in const [-11.0, 11.0]) {
    c.drawPath(
        Path()
          ..moveTo(at.dx + x, at.dy + 13)
          ..quadraticBezierTo(at.dx + x + math.sin(t * 1.4 + x) * 5, at.dy + 5, at.dx + x + math.sin(t * 1.4) * 3, at.dy - 3),
        strokeP(_leaf, 2.4));
  }
  plain.restore();
  void fish(Offset o, double k, Color col, double turn, double way) {
    plain
      ..save()
      ..translate(o.dx, o.dy)
      ..rotate(turn)
      ..scale(k * way, k);
    final tail = math.sin(t * 9) * 2;
    c
      ..drawPath(_poly([const Offset(5, 0), Offset(12, -5 + tail), Offset(12, 5 + tail)]), fillP(col))
      ..drawOval(Rect.fromCenter(center: Offset.zero, width: 15, height: 9.5), fillP(col))
      ..drawCircle(const Offset(-4, -1.2), 1, fillP(_ink));
    plain.restore();
  }

  for (var i = 0; i < math.min(3, friends); i++) {
    final a = t * (0.8 - i * 0.13) + 2 + i * 2.1;
    fish(at + Offset(math.cos(a) * 9, 7 - i * 5), 0.56 - i * 0.06, const [Color(0xFFE58A9B), Color(0xFFF2C84B), Color(0xFF7F8FCF)][i], 0, math.sin(a) > 0 ? 1 : -1);
  }
  final up = math.sin(joy * math.pi);
  fish(at + Offset(math.cos(t * 0.6) * 5 * (1 - up), 1 - up * 36), 1 + up * 0.25, const Color(0xFFEF8A3C), joy * math.pi * 2, 1);
  if (up > 0.05) {
    for (var i = 0; i < 6; i++) {
      final u = joy * 1.2, d = Offset((i - 2.5) * 7 * u, -30 * math.sin(math.min(1, u) * math.pi) * (0.6 + 0.12 * i));
      plain.drawCircle(at + const Offset(0, -14) + d, 1.7, Paint()..color = const Color(0xFF6FB6D2));
    }
  }
  c.drawPath(glass, strokeP(const Color(0xFF4F7F96), 1.5));
  c.drawOval(Rect.fromCenter(center: at + const Offset(0, -14.5), width: 22, height: 5), strokeP(const Color(0xFF4F7F96), 1.3));
  plain.drawArc(Rect.fromCenter(center: at + const Offset(-2, 0), width: 28, height: 24), 3.4, 0.8, false, strokeP(Colors.white, 2));
}

/// A star sticker: [k] its size, [lit] how much it shines in the dark.
void star(Canvas plain, Offset at, double k, Color col, double lit, double tilt) {
  if (k <= 0) return;
  if (lit > 0) glow(plain, at, 17 * k, const Color(0xFFFFF0A0), 1.5 * lit);
  plain
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(tilt)
    ..scale(k);
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final o = Offset.fromDirection(-math.pi / 2 + i * math.pi / 5, i.isEven ? 6.6 : 3.1);
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  p.close();
  plain
    ..drawPath(p, strokeP(Colors.white, 2.6))
    ..drawPath(p, fillP(_mix(col, const Color(0xFFFFF3A8), lit)))
    ..drawPath(p, strokeP(_shade(col, 0.4), 0.8));
  plain.restore();
}

enum Toy { ball, car, red, yellow, blue }

void toy(Canvas plain, Toy what, Offset at, double turn, int hand, [double k = 1]) {
  if (k <= 0) return;
  final c = crayon(plain, hand);
  plain.drawOval(Rect.fromCenter(center: at + const Offset(0, 1), width: 18 * k, height: 5 * k), Paint()..color = const Color(0x22352A40));
  plain
    ..save()
    ..translate(at.dx, at.dy - 7 * k)
    ..rotate(turn)
    ..scale(k);
  switch (what) {
    case Toy.ball:
      c
        ..drawCircle(Offset.zero, 9, fillP(_cream))
        ..drawPath(_poly([for (var i = 0; i < 5; i++) Offset.fromDirection(i * math.pi * 0.4 - 1.5, 3.6)]), fillP(_blue));
      for (var i = 0; i < 5; i++) {
        c.drawLine(Offset.fromDirection(i * math.pi * 0.4 - 1.5, 3.6), Offset.fromDirection(i * math.pi * 0.4 - 1.5, 9), strokeP(_blue, 1.6));
      }
    case Toy.car:
      c
        ..drawPath(_poly(const [Offset(-13, 4), Offset(-13, -2), Offset(-7, -3), Offset(-4, -9), Offset(5, -9), Offset(8, -3), Offset(13, -1), Offset(13, 4)]), fillP(_red))
        ..drawPath(_poly(const [Offset(-3, -3), Offset(-1.5, -7), Offset(3.6, -7), Offset(5, -3)]), fillP(const Color(0xFFD8ECE4)))
        ..drawCircle(const Offset(-7, 5), 3.4, fillP(_ink))
        ..drawCircle(const Offset(7, 5), 3.4, fillP(_ink));
    case Toy.red || Toy.yellow || Toy.blue:
      final col = switch (what) { Toy.red => const Color(0xFFE58A9B), Toy.yellow => _gold, _ => _blue };
      c
        ..drawPath(_poly(const [Offset(-9, -2), Offset(0, 2.4), Offset(0, 12), Offset(-9, 7.4)]), fillP(col))
        ..drawPath(_poly(const [Offset(9, -2), Offset(0, 2.4), Offset(0, 12), Offset(9, 7.4)]), fillP(_shade(col)))
        ..drawPath(_poly(const [Offset(-9, -2), Offset(0, -6.6), Offset(9, -2), Offset(0, 2.4)]), fillP(_tint(col)));
  }
  plain.restore();
}

/// A prayer rug, rolled out as far as [u].
void prayerRug(Canvas plain, double y, double u, Color col, int hand, {double long = 3.2, double wide = 1.35}) {
  if (u <= 0) return;
  final c = crayon(plain, hand), x1 = 8.6, x0 = x1 - long * u;
  c
    ..drawPath(_flat(x0, y, x1, y + wide, 0.05), fillP(col))
    ..drawPath(_flat(math.min(x0 + 0.2, x1), y + 0.16, x1 - 0.16, y + wide - 0.16, 0.05), strokeP(_cream, 1.3));
  if (u < 1) c.drawLine(roomAt(x0, y, 0.2), roomAt(x0, y + wide, 0.2), strokeP(_shade(col), 7 * (1 - u) + 2));
}

// ----------------------------------------------------------------- people

/// The child in their room: a boy with his hair, a girl with a light scarf, or
/// with her plaits when her family picked them. A teenager has grown.
CoachLook kidLook(bool girl, {bool plaits = false, bool teen = false}) => girl
    ? CoachLook(person: 3, head: plaits ? CoachLook.plaits : -1, clothes: 6, headColor: 6, age: teen ? CoachAge.young : CoachAge.kid, height: teen ? -1 : 0, beard: CoachBeard.none, skin: 2)
    : CoachLook(person: 3, head: 5, clothes: 5, age: teen ? CoachAge.young : CoachAge.kid, height: teen ? -1 : 0, beard: CoachBeard.none);

/// The child as they dressed themselves. What the parent keeps stays theirs:
/// the age, and whether a girl wears her scarf or her plaits.
CoachLook kidOwn(KidRoomDoc room, {bool teen = false, bool? plaits}) {
  final girl = room.girl ?? false, usual = kidLook(girl, plaits: plaits ?? room.plaits, teen: teen);
  if (room.look.isEmpty) return usual;
  final own = CoachLook.decode(room.look);
  return own.copyWith(age: usual.age, height: usual.height, build: 0, beard: CoachBeard.none, head: girl || own.head == CoachLook.plaits ? usual.head : own.head);
}
const _colours = IlloColors(ink: _ink, accent: _gold, paper: Color(0xFFFFFBF2), soft: Color(0x33E2AC48), kid: true);

/// Someone doing [mood], [t] into it, with their feet at [at].
void person(Canvas canvas, CoachLook look, CoachMood mood, double t, Offset at, double k, {bool her = false, bool? sits, double slope = 0}) {
  canvas
    ..save()
    ..translate(at.dx - 50 * k, at.dy - 95 * k)
    ..scale(k);
  coachPainter(her ? FigureStyle.woman : FigureStyle.man, mood: mood, sky: const Color(0x00000000), look: look, full: true, sits: sits, slope: slope)(canvas, const Size(100, 100), t % 1, 0, _colours);
  canvas.restore();
}

double loopOf(CoachMood m) => (m == CoachMood.pray ? prayLoop : m.loop).inMilliseconds / 1000;

void teddy(Canvas plain) => _teddy(crayon(plain), roomAt(3.55, 1.15, 1.45));

// ---------------------------------------------------- washing and school

final brushesAt = roomAt(0.7, 11.0, 3.0), basketAt = roomAt(1.3, 12.3, 1.4), bagAt = roomAt(7.6, 1.0, 1.0);

void _basin(Canvas c, Canvas plain) {
  _box(c, 0, 9.0, 0, 1.5, 11.4, 2.3, const Color(0xFF8FB0A0));
  c
    ..drawPath(_alongY(1.5, 9.2, 0.25, 10.15, 2.05), strokeP(const Color(0xFF4E7364), 1))
    ..drawPath(_alongY(1.5, 10.25, 0.25, 11.2, 2.05), strokeP(const Color(0xFF4E7364), 1));
  _box(c, 0, 8.9, 2.3, 1.65, 11.5, 2.55, _cream);
  final at = roomAt(0.85, 10.0, 2.55);
  c
    ..drawOval(_disc(at, 0.62), fillP(Colors.white))
    ..drawOval(_disc(at, 0.45), fillP(const Color(0xFFBFE0EA)));
  final tap = roomAt(0.2, 10.0, 2.55);
  c.drawPath(
      Path()
        ..moveTo(tap.dx, tap.dy)
        ..lineTo(tap.dx, tap.dy - 11)
        ..quadraticBezierTo(tap.dx + 8, tap.dy - 13, tap.dx + 9, tap.dy - 5),
      strokeP(_blue, 3.2));
  // the mirror, and two brushes in their cup: one small, one big
  c.drawPath(_alongY(0, 9.05, 3.7, 11.0, 6.5), fillP(_wood));
  final glass = _alongY(0, 9.25, 3.9, 10.8, 6.3);
  c.drawPath(glass, fillP(const Color(0xFFDDF0F3)));
  plain
    ..save()
    ..clipPath(glass)
    ..drawLine(roomAt(0, 10.6, 4.2), roomAt(0, 9.6, 6.6), strokeP(Colors.white, 5))
    ..drawLine(roomAt(0, 10.1, 3.9), roomAt(0, 9.2, 6.0), strokeP(Colors.white, 2.4))
    ..restore();
  final cup = roomAt(0.7, 11.0, 2.55);
  for (final (dx, dy, col) in const [(-4.0, -17.0, _red), (4.0, -21.0, _green)]) {
    c
      ..drawLine(cup + const Offset(0, -3), cup + Offset(dx, dy), strokeP(col, 2.2))
      ..drawLine(cup + Offset(dx, dy), cup + Offset(dx * 1.1, dy - 4), strokeP(Colors.white, 3));
  }
  c.drawPath(_poly([cup + const Offset(-5, -9), cup + const Offset(5, -9), cup + const Offset(4, 1), cup + const Offset(-4, 1)]), fillP(_gold));
  // the washing basket, and a towel on its hook
  final b = roomAt(1.3, 12.3);
  c
    ..drawPath(_poly([b + const Offset(-14, -23), b + const Offset(14, -23), b + const Offset(11, 3), b + const Offset(-11, 3)]), fillP(_wood))
    ..drawOval(Rect.fromCenter(center: b + const Offset(0, -23), width: 28, height: 11), fillP(const Color(0xFF6B4630)));
  for (var i = 0; i < 3; i++) {
    c.drawLine(b + Offset(-12.5 + i, -16.0 + i * 6), b + Offset(12.5 - i, -16.0 + i * 6), strokeP(_dark, 1.2));
  }
  c
    ..drawPath(_alongY(0, 11.6, 3.4, 12.7, 6.0), fillP(const Color(0xFFE58A9B)))
    ..drawPath(_alongY(0, 11.6, 3.8, 12.7, 4.1), fillP(_cream));
}

const _ox = 6.6, _oz = 8.7, _wide = 6.2, _head = 1.65, _deep = 4.0;

/// The whole sheet on the wall, and one day's row of it.
final timetablePath = _alongX(0, _ox - 0.15, _oz - _head - 0.2 - _deep, _ox + _wide + 0.15, _oz + 0.1);
Path dayRow(int i, int of) => _alongX(0, _ox + 0.12, _oz - _head - (i + 1) * _deep / of, _ox + _wide - 0.12, _oz - _head - i * _deep / of);

/// Words lying along the right wall.
void wallWords(Canvas plain, String s, Offset at, double size, Color col, {double most = 200}) {
  final t = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'Marhey', fontWeight: FontWeight.w700, fontSize: size, color: col, height: 1.2)), textDirection: TextDirection.rtl)..layout();
  plain
    ..save()
    ..translate(at.dx, at.dy)
    ..transform(Matrix4(1, 8.7 / 17, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1).storage);
  if (t.width > most) plain.scale(most / t.width);
  t.paint(plain, Offset(-t.width / 2, -t.height / 2));
  plain.restore();
  t.dispose();
}

/// Lessons, studying and sport, on one sheet.
void _timetable(Canvas c, Canvas plain, List<KidRow> rows, bool ar) {
  final row = _deep / rows.length;
  c
    ..drawPath(timetablePath, fillP(_wood))
    ..drawPath(_alongX(0, _ox, _oz - _head - 0.08 - _deep, _ox + _wide, _oz - 0.03), fillP(_cream));
  for (final (from, col) in const [(4.2, Color(0xFFDDEBF2)), (5.15, Color(0xFFE3EFD6))]) {
    plain.drawPath(_alongX(0, _ox + _wide - from - 0.93, _oz - _head - _deep, _ox + _wide - from, _oz - 0.9), Paint()..color = col);
  }
  wallWords(plain, ar ? 'جدولي' : 'My week', roomAt(_ox + _wide / 2, 0, _oz - 0.45), 11, _red);
  for (final (s, x) in [(ar ? 'المدرسة' : 'School', 2.9), (ar ? 'مذاكرة' : 'Study', 4.67), (ar ? 'تمرين' : 'Sport', 5.62)]) {
    wallWords(plain, s, roomAt(_ox + _wide - x, 0, _oz - 1.25), 5.4, _dark);
  }
  for (final x in const [1.5, 4.2, 5.15]) {
    c.drawLine(roomAt(_ox + _wide - x, 0, _oz - 1.0), roomAt(_ox + _wide - x, 0, _oz - _head - _deep), strokeP(const Color(0xFFD9BE94), 0.8));
  }
  for (final (i, (name, day)) in rows.indexed) {
    final z = _oz - _head - (i + 0.5) * row;
    Offset on(double from) => roomAt(_ox + _wide - from, 0, z);
    c.drawLine(roomAt(_ox + 0.2, 0, z - row / 2), roomAt(_ox + _wide - 0.2, 0, z - row / 2), strokeP(const Color(0xFFD9BE94), 0.8));
    wallWords(plain, name, on(0.78), 6.4, _ink, most: 21);
    if (day.study > 0) {
      c.drawLine(on(4.85) + const Offset(-2, 3), on(4.85) + const Offset(2, -4), strokeP(_gold, 2.4));
      wallWords(plain, figures(day.study, ar), on(4.45), 6.4, _ink);
    }
    if (day.sport case final sport?) {
      sportSign(c, sport, on(5.85), 0.8);
      wallWords(plain, figures(day.sportAt, ar), on(5.42), 6.4, _ink);
    }
    final n = day.lessons.length, k = n <= 3 ? 1.0 : 3 / n;
    for (final (j, lesson) in day.lessons.indexed) {
      lessonSign(c, plain, lesson, on(1.62 + (j + 0.5) * 2.5 / math.max(3, n)), k, ar: ar, onWall: true);
    }
  }
}

/// A number as the child reads it.
String figures(int n, bool ar) => ar ? '$n'.replaceAllMapped(RegExp(r'\d'), (m) => String.fromCharCode(0x660 + int.parse(m[0]!))) : '$n';

/// What stands for a lesson, about ten units wide.
void lessonSign(Canvas c, Canvas plain, KidLesson lesson, Offset at, double k, {required bool ar, bool onWall = false}) {
  void words(String s, Color col) {
    if (onWall) return wallWords(plain, s, at, 6.6 * k, col, most: 13 * k);
    final t = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'Marhey', fontWeight: FontWeight.w700, fontSize: 6.6 * k, color: col, height: 1.2)), textDirection: ar ? TextDirection.rtl : TextDirection.ltr)..layout();
    t.paint(plain, at - Offset(t.width / 2, t.height / 2));
    t.dispose();
  }

  Offset o(double x, double y) => at + Offset(x, y) * k;
  switch (lesson) {
    case KidLesson.arabic:
      words('أ ب', _green);
    case KidLesson.maths:
      words(ar ? '١+٢' : '1+2', _blue);
    case KidLesson.english:
      words('ABC', _plum);
    case KidLesson.drawing:
      for (final (n, col) in const [_red, _gold, _blue].indexed) {
        c.drawLine(o(-4.0 + n * 3.4, 3), o(-2.0 + n * 3.4, -4), strokeP(col, 2 * k));
      }
    case KidLesson.sport:
      sportSign(c, KidSport.ball, at, k);
    case KidLesson.science:
      c.drawPath(
          Path()
            ..moveTo(o(-4, 4).dx, o(-4, 4).dy)
            ..quadraticBezierTo(o(-5, -5).dx, o(-5, -5).dy, o(5, -5).dx, o(5, -5).dy)
            ..quadraticBezierTo(o(4, 4).dx, o(4, 4).dy, o(-4, 4).dx, o(-4, 4).dy)
            ..close(),
          fillP(_leaf));
    case KidLesson.religion:
      c
        ..drawPath(_poly([o(-5, -2), o(0, 0), o(0, 4), o(-5, 2)]), fillP(_green))
        ..drawPath(_poly([o(5, -2), o(0, 0), o(0, 4), o(5, 2)]), fillP(_green))
        ..drawPath(_poly([o(-4.4, -3.4), o(0, -1.4), o(0, 2.4), o(-4.4, 0.6)]), fillP(Colors.white))
        ..drawPath(_poly([o(4.4, -3.4), o(0, -1.4), o(0, 2.4), o(4.4, 0.6)]), fillP(Colors.white));
    case KidLesson.social:
      c
        ..drawCircle(at, 4.6 * k, fillP(const Color(0xFF9AD0E0)))
        ..drawPath(_poly([o(-3, -2), o(0, -3), o(1, 0), o(-1, 2)]), fillP(_leaf))
        ..drawCircle(at, 4.6 * k, strokeP(_ink, 0.9 * k));
    case KidLesson.computer:
      c
        ..drawPath(_poly([o(-5, -4), o(5, -4), o(5, 2.4), o(-5, 2.4)]), fillP(_ink))
        ..drawPath(_poly([o(-4, -3), o(4, -3), o(4, 1.4), o(-4, 1.4)]), fillP(const Color(0xFFBFE0EA)))
        ..drawLine(o(-3, 4.2), o(3, 4.2), strokeP(_ink, 1.4 * k));
  }
}

void sportSign(Canvas c, KidSport sport, Offset at, double k) {
  Offset o(double x, double y) => at + Offset(x, y) * k;
  switch (sport) {
    case KidSport.ball:
      c
        ..drawCircle(at, 4.6 * k, fillP(Colors.white))
        ..drawCircle(at, 4.6 * k, strokeP(_ink, 1 * k))
        ..drawCircle(at, 1.6 * k, fillP(_ink));
    case KidSport.swim:
      for (final dy in const [-2.4, 1.6]) {
        final (a, b, d) = (o(-5, dy), o(0, dy), o(5, dy));
        c.drawPath(Path()..moveTo(a.dx, a.dy)..quadraticBezierTo(o(-2.5, dy - 4).dx, o(0, dy - 4).dy, b.dx, b.dy)..quadraticBezierTo(o(2.5, 0).dx, o(0, dy + 4).dy, d.dx, d.dy), strokeP(_blue, 1.6 * k));
      }
    case KidSport.karate:
      // a white belt, tied
      c
        ..drawPath(_poly([o(-5, -2), o(5, -2), o(5, 0.6), o(-5, 0.6)]), fillP(_gold))
        ..drawLine(o(0, 0), o(-3, 5), strokeP(_gold, 2 * k))
        ..drawLine(o(0, 0), o(3, 5), strokeP(_gold, 2 * k))
        ..drawCircle(o(0, -0.6), 1.6 * k, fillP(_shade(_gold)));
    case KidSport.run:
      c
        ..drawPath(_poly([o(-5, -3), o(-1, -3), o(1, 0), o(5, 1), o(5, 3.4), o(-5, 3.4)]), fillP(_red))
        ..drawLine(o(-5, 3.8), o(5, 3.8), strokeP(Colors.white, 1.4 * k));
    case KidSport.bike:
      c
        ..drawCircle(o(-3.2, 2), 2.5 * k, strokeP(_ink, 1.1 * k))
        ..drawCircle(o(3.2, 2), 2.5 * k, strokeP(_ink, 1.1 * k))
        ..drawPath(Path()..addPolygon([o(-3.2, 2), o(-0.6, -2.4), o(2.4, -2.4), o(0, 2), o(-0.6, -2.4)], false), strokeP(_red, 1.2 * k))
        ..drawLine(o(3.2, 2), o(2, -4), strokeP(_red, 1.2 * k));
  }
}

/// The school bag, [full] when everything for tomorrow is in it.
void bag(Canvas plain, double full, double squash, int hand) {
  final c = crayon(plain, hand), at = roomAt(7.6, 1.0);
  plain
    ..save()
    ..translate(at.dx, at.dy)
    ..scale(1 + squash * 0.12, 1 - squash * 0.12);
  c.drawArc(Rect.fromCenter(center: const Offset(0, -34), width: 13, height: 12), math.pi, math.pi, false, strokeP(_dark, 2.4));
  if (full > 0) {
    for (final (i, col) in const [_red, _gold, _leaf].indexed) {
      c.drawLine(Offset(-7.0 + i * 5, -30), Offset(-9.0 + i * 5, -32 - 9 * full), strokeP(col, 2.6));
    }
  }
  c
    ..drawPath(
        Path()
          ..moveTo(-15, 0)
          ..lineTo(-15, -22)
          ..quadraticBezierTo(-14, -34, 0, -34)
          ..quadraticBezierTo(14, -34, 15, -22)
          ..lineTo(15, 0)
          ..close(),
        fillP(_blue))
    ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-10, -14, 10, -2), const Radius.circular(3))), fillP(_gold))
    ..drawLine(const Offset(-14, -20), const Offset(14, -20), strokeP(_cream, 1.6));
  star(plain, const Offset(0, -8), 0.6, _red, 0, 0);
  plain.restore();
}

/// The quilt as the night left it, smoothed out by [u].
void messyQuilt(Canvas plain, double u, int hand) {
  if (u >= 1) return;
  final c = crayon(plain, hand), smooth = ez(u, 0, 0.85), gone = ez(u, 0.85, 1);
  plain.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: 1 - gone));
  c
    ..drawPath(_flat(3.42, 0.12, 6.08, 2.5, 1.38), fillP(_cream))
    ..drawPath(_alongX(2.54, 3.42, 0.5, 6.08, 1.38), fillP(_cream));
  const crumpled = [(3.9, 0.9, 1.9), (4.6, 0.5, 2.6), (5.2, 0.9, 2.1), (5.9, 1.2, 2.5), (6.3, 2.2, 1.7), (6.2, 3.1, 0.5), (5.3, 2.9, 0.9), (4.7, 3.2, 0.3), (4.3, 2.3, 1.7)];
  const flat = [(3.5, 0.15, 1.38), (4.4, 0.15, 1.38), (5.2, 0.15, 1.38), (6.06, 0.15, 1.38), (6.06, 1.4, 1.38), (6.06, 2.5, 1.38), (5.2, 2.5, 1.38), (4.3, 2.5, 1.38), (3.5, 2.5, 1.38)];
  final at = [for (var i = 0; i < 9; i++) Offset.lerp(roomAt(crumpled[i].$1, crumpled[i].$2, crumpled[i].$3), roomAt(flat[i].$1, flat[i].$2, flat[i].$3), smooth)!];
  final p = Path();
  for (var i = 0; i < 9; i++) {
    final a = at[i], b = at[(i + 1) % 9], m = (a + b) / 2;
    i == 0 ? p.moveTo(m.dx, m.dy) : null;
    final n = at[(i + 2) % 9], o = (b + n) / 2;
    p.quadraticBezierTo(b.dx, b.dy, o.dx, o.dy);
  }
  p.close();
  c.drawPath(p, fillP(_plum));
  final mid = p.getBounds().center;
  for (var i = 0; i < 3; i++) {
    c.drawPath(
        Path()
          ..moveTo(mid.dx - 14 + i * 12, mid.dy - 12)
          ..quadraticBezierTo(mid.dx - 6 + i * 9, mid.dy, mid.dx - 12 + i * 13, mid.dy + 11),
        strokeP(_tint(_plum, 0.5), 1.8 * (1 - smooth) + 0.1));
  }
  plain.restore();
}

/// Soap bubbles round [at].
void bubbles(Canvas plain, Offset at, double t, double much, {double wide = 34, int many = 16}) {
  if (much <= 0) return;
  for (var i = 0; i < many; i++) {
    final u = (t * (0.35 + i % 4 * 0.06) + i * 0.37) % 1, x = math.sin(i * 2.4) * wide * (0.6 + 0.4 * u) + math.sin(t * 2 + i) * 2;
    final o = at + Offset(x, 10 - u * 62), r = (2.0 + i % 4 * 1.4) * math.min(1, much), a = math.sin(u * math.pi) * much.clamp(0, 1);
    plain
      ..drawCircle(o, r, Paint()..color = Colors.white.withValues(alpha: 0.65 * a))
      ..drawCircle(o, r, strokeP(const Color(0xFF6FB6D2).withValues(alpha: a), 0.9))
      ..drawCircle(o + Offset(-r * 0.35, -r * 0.35), r * 0.22, Paint()..color = Colors.white.withValues(alpha: a));
  }
}

void shirt(Canvas plain, Offset at, double turn, double k) {
  plain
    ..save()
    ..translate(at.dx, at.dy)
    ..rotate(turn)
    ..scale(k);
  crayon(plain).drawPath(_poly(const [Offset(-5, -9), Offset(5, -9), Offset(14, -3), Offset(10, 3), Offset(7, 0), Offset(7, 12), Offset(-7, 12), Offset(-7, 0), Offset(-10, 3), Offset(-14, -3)]), fillP(_red));
  plain.restore();
}

// --------------------------------------------------- the child's own things

/// The mushaf stands higher than the other books.
final mushafAt = roomAt(5.5, 3.5) - const Offset(0, 20), storiesAt = roomAt(7.4, 3.0);

void _label(Canvas plain, String s, Offset at, double size, Color col, double most, bool ar) {
  final w = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'Marhey', fontWeight: FontWeight.w700, fontSize: size, color: col, height: 1.2)), textDirection: ar ? TextDirection.rtl : TextDirection.ltr, maxLines: 1)..layout();
  plain
    ..save()
    ..translate(at.dx, at.dy);
  if (w.width > most) plain.scale(most / w.width);
  w.paint(plain, Offset(-w.width / 2, -w.height / 2));
  plain.restore();
  w.dispose();
}

/// The mushaf on its stand, with the child's surah on a ribbon over it.
void mushaf(Canvas plain, double t, String surah, double lit, int hand, {bool ar = true}) {
  final c = crayon(plain, hand), at = mushafAt;
  if (lit > 0) glow(plain, at + const Offset(0, -18), 34 + math.sin(t * 2) * 2, const Color(0xFFFFE48A), 1.3 * lit);
  c
    ..drawLine(at + const Offset(-13, 22), at + const Offset(9, -13), strokeP(_dark, 4))
    ..drawLine(at + const Offset(13, 22), at + const Offset(-9, -13), strokeP(_wood, 4));
  for (final s in const [-1.0, 1.0]) {
    final page = Path()
      ..moveTo(at.dx, at.dy - 11)
      ..quadraticBezierTo(at.dx + s * 9, at.dy - 18, at.dx + s * 19, at.dy - 15)
      ..lineTo(at.dx + s * 19, at.dy - 27)
      ..quadraticBezierTo(at.dx + s * 9, at.dy - 30, at.dx, at.dy - 23)
      ..close();
    c
      ..drawPath(page.shift(const Offset(0, 2)), fillP(_green))
      ..drawPath(page, fillP(const Color(0xFFFFFDF6)));
    for (var i = 0; i < 3; i++) {
      c.drawLine(at + Offset(s * 4, -20.0 + i * 3), at + Offset(s * 16, -23.0 + i * 3), strokeP(const Color(0xFFC7B892), 0.9));
    }
  }
  if (surah.isEmpty) return;
  final o = at + Offset(0, -40 + math.sin(t * 1.6) * 0.7);
  c.drawPath(_poly([for (final p in const [Offset(-32, -8), Offset(32, -8), Offset(27, 0), Offset(32, 8), Offset(-32, 8), Offset(-27, 0)]) o + p]), fillP(_green));
  _label(plain, surah, o, 8, _cream, 50, ar);
}

/// How many books the pile shows; the older ones are under them.
const pileShows = 6;

/// The stories read so far, in a pile that only grows. The newest falls on it
/// with [fall], 0 to 1.
void stories(Canvas plain, List<String> names, double fall, int hand, {bool ar = true}) {
  const cols = [_blue, _clay, _leaf, _plum, _gold, _red];
  final from = math.max(0, names.length - pileShows);
  for (var i = from; i < names.length; i++) {
    final u = i == names.length - 1 ? fall : 1.0, row = i - from;
    if (u <= 0) continue;
    final at = storiesAt + Offset(i.isEven ? -1 : 1.5, -5.5 - row * 10.4 - 70 * (1 - u)), r = Rect.fromCenter(center: at, width: 46.0 - row, height: 10);
    crayon(plain, hand)
      ..drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), fillP(cols[i % 6]))
      ..drawLine(r.topRight + const Offset(-4, 1), r.bottomRight + const Offset(-4, -1), strokeP(_cream, 1.4));
    _label(plain, names[i], at + const Offset(-2, 0), 6.8, const Color(0xFFFFFBF2), 34, ar);
  }
}

/// The places for drawings on the left wall: from y, to y, the foot, the top.
const hungPlaces = [(8.6, 10.6, 7.0, 8.6), (10.85, 12.85, 7.0, 8.6), (6.45, 7.95, 4.3, 5.5), (6.9, 8.3, 5.85, 6.97)];

Path hungPath(int i) {
  final (y0, y1, z0, z1) = hungPlaces[i];
  return _alongY(0, y0, z0, y1, z1);
}

/// A drawing pegged on the wall: its strokes, or the photo of a paper one.
void hung(Canvas plain, int i, List<InkStroke> strokes, ui.Image? photo, int hand) {
  var (y0, y1, z0, z1) = hungPlaces[i];
  if (photo != null) {
    // as wide or as tall as the paper is
    final shape = photo.height / photo.width, wide = y1 - y0, high = z1 - z0;
    final w = shape > high / wide ? high / shape : wide, h = w * shape, mid = (y0 + y1) / 2;
    (y0, y1, z0) = (mid - w / 2, mid + w / 2, z1 - h);
  }
  // on this wall, what is to the left is further along
  final tl = roomAt(0, y1, z1), tr = roomAt(0, y0, z1), bl = roomAt(0, y1, z0);
  final c = crayon(plain, hand), sheet = _alongY(0, y0, z0, y1, z1);
  plain.drawPath(sheet.shift(const Offset(1, 1.6)), Paint()..color = const Color(0x33352A40));
  c.drawPath(sheet, fillP(const Color(0xFFFFFDF6)));
  if (photo != null) {
    final a = (tr - tl) / photo.width.toDouble(), b = (bl - tl) / photo.height.toDouble();
    plain
      ..save()
      ..transform(Matrix4(a.dx, a.dy, 0, 0, b.dx, b.dy, 0, 0, 0, 0, 1, 0, tl.dx, tl.dy, 0, 1).storage)
      ..drawImage(photo, Offset.zero, Paint()..filterQuality = FilterQuality.medium)
      ..restore();
  } else {
    hangInk(plain, strokes, tl, tr, bl);
  }
  plain.drawPath(sheet, strokeP(const Color(0xFFC9B48C), 0.9));
  final peg = (tl + tr) / 2;
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: peg, width: 3.6, height: 7), const Radius.circular(1.2)), fillP(const [_gold, _leaf, _red, _blue][i]));
}

/// A finger's ring where the child touched.
/// The family's picture in its frame, on the wall by the corner: a tree with
/// everyone's face on it.
final kidTreeAt = roomAt(1.35, 0, 6.3);
void familyFrame(Canvas plain, int hand) {
  final c = crayon(plain, hand);
  Offset at(double u, double v) => roomAt(0.45 + u * 1.8, 0.02, 5.35 + v * 2.05);
  c
    ..drawPath(_poly([at(0, 0), at(1, 0), at(1, 1), at(0, 1)]), fillP(_wood))
    ..drawPath(_poly([at(0.1, 0.08), at(0.9, 0.08), at(0.9, 0.92), at(0.1, 0.92)]), fillP(const Color(0xFFFFF6E0)))
    ..drawLine(at(0.5, 0.12), at(0.5, 0.5), strokeP(const Color(0xFF9A6B46), 2.2))
    ..drawOval(Rect.fromCenter(center: at(0.5, 0.62), width: 21, height: 20), fillP(const Color(0xFFA9CDB0)));
  for (final (u, v, col) in const [(0.32, 0.66, _red), (0.66, 0.7, _blue), (0.5, 0.5, _gold), (0.5, 0.82, _plum), (0.3, 0.3, _clay), (0.7, 0.3, _green)]) {
    c.drawCircle(at(u, v), 2.5, fillP(col));
  }
}

void touchRing(Canvas plain, Offset at, double u) => plain
  ..drawCircle(at, 7 + 16 * u, strokeP(Colors.white.withValues(alpha: 1 - u), 3))
  ..drawCircle(at, 7, Paint()..color = Colors.white.withValues(alpha: 0.6 * (1 - u)));

/// Water from the tap over the basin.
void running(Canvas plain, double t) {
  final from = roomAt(0.2, 10, 2.55) + const Offset(9, -5);
  plain.drawLine(from, from + Offset(math.sin(t * 20) * 0.5, 9), strokeP(const Color(0xFF6FB6D2), 3));
}
