part of 'room.dart';

void _washed(CrayonCanvas c, Canvas plain, Path p, Color col, [double by = 0.6]) {
  c.drawPath(p, fillP(col));
  plain.drawPath(p, Paint()..color = col.withValues(alpha: by));
}

/// A small clay house standing on a low stool: your house, in the hand. Its
/// windows are lit when someone has left something for you in it.
class SmallHousePainter extends CustomPainter {
  final bool lit;
  const SmallHousePainter({this.lit = false});
  static const size = Size(118, 138);

  @override
  void paint(Canvas plain, Size s) {
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    plain.drawOval(Rect.fromCenter(center: const Offset(60, 124), width: 104, height: 26), Paint()
      ..color = const Color(0x4D352A20)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    // the stool, woven on top
    for (final (x, y) in const [(18.0, 96.0), (102.0, 96.0), (60.0, 112.0)]) {
      c.drawPath(_poly([Offset(x - 4, y), Offset(x + 4, y), Offset(x + 3, y + 20), Offset(x - 3, y + 20)]), fillP(_mudwood));
    }
    c
      ..drawPath(Path()..addOval(Rect.fromCenter(center: const Offset(60, 98), width: 108, height: 44)), fillP(_shade(_straw, 0.2)))
      ..drawPath(Path()..addOval(Rect.fromCenter(center: const Offset(60, 93), width: 108, height: 44)), fillP(_straw))
      ..drawPath(Path()..addOval(Rect.fromCenter(center: const Offset(60, 93), width: 88, height: 35)), strokeP(_kilim, 2.2));
    plain
      ..save()
      ..translate(60, 88)
      ..scale(0.68)
      ..translate(-180, -152);
    _house(plain, c, lit);
    plain.restore();
  }

  void _house(Canvas plain, CrayonCanvas c, bool on) {
    const r = 2.05, hi = 2.75;
    const wall = Color(0xFFD9A06C), trim = _teal;
    Offset f(double x, double z) => roomAt(x, r, z); // its front
    Offset g(double y, double z) => roomAt(r, y, z); // and its side
    plain.drawOval(Rect.fromCenter(center: const Offset(182, 158), width: 158, height: 62), Paint()
      ..color = const Color(0x33352A20)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
    if (on) glow(plain, const Offset(180, 140), 110, const Color(0xFFFFD27A), 1.1);
    _box(c, -r, -r, 0, r, r, hi, wall, top: _tint(wall, 0.45));
    // a low edge round the roof, a room up there, and the washing out to dry
    final edge = _tint(wall, 0.2);
    _box(c, -r, -r, hi, r, -r + 0.18, hi + 0.3, edge);
    _box(c, -r, -r, hi, -r + 0.18, r, hi + 0.3, edge);
    _box(c, -1.6, -1.6, hi, 0.1, 0.1, hi + 1.25, _tint(wall, 0.12), top: _tint(wall, 0.45));
    c
      ..drawPath(_poly([roomAt(-1.05, 0.1, hi), roomAt(-0.45, 0.1, hi), roomAt(-0.45, 0.1, hi + 0.92), roomAt(-1.05, 0.1, hi + 0.92)]), fillP(_mudwood))
      ..drawOval(Rect.fromCenter(center: roomAt(-0.75, -0.75, hi + 1.25), width: 30, height: 12), fillP(_straw));
    final p1 = roomAt(0.75, -1.4, hi), p2 = roomAt(0.75, 1.3, hi);
    c
      ..drawLine(p1, p1 - const Offset(0, 21), strokeP(_mudwood, 2))
      ..drawLine(p2, p2 - const Offset(0, 21), strokeP(_mudwood, 2))
      ..drawLine(p1 - const Offset(0, 20), p2 - const Offset(0, 20), strokeP(_dark, 1));
    for (final (t, col, w) in [(0.22, _cream, 8.0), (0.5, trim, 7.0), (0.77, const Color(0xFFE8C27A), 8.0)]) {
      final o = Offset.lerp(p1, p2, t)! - const Offset(0, 19.5), d = Offset.lerp(p1, p2, t + w / 60)! - const Offset(0, 19.5);
      c.drawPath(_poly([o, d, d + const Offset(0, 11), o + const Offset(0, 11)]), fillP(col));
    }
    _box(c, -r, r - 0.18, hi, r, r, hi + 0.3, edge);
    _box(c, r - 0.18, -r, hi, r, r, hi + 0.3, edge);
    // the door, and a window each way
    final glass = on ? const Color(0xFFFFDE8A) : const Color(0xFF59658C);
    c
      ..drawPath(_arched(f, -0.72, 0, 0.62, 2.0), fillP(_cream))
      ..drawPath(_arched(f, -0.52, 0, 0.42, 1.78), fillP(trim))
      ..drawLine(f(-0.05, 0), f(-0.05, 1.75), strokeP(_shade(trim, 0.35), 1.3));
    for (final (p, u) in [(f, 1.28), (f, -1.38), (g, 0.9), (g, -0.9)]) {
      c
        ..drawPath(_arched(p, u - 0.46, 0.95, u + 0.46, 2.05), fillP(_cream))
        ..drawPath(_arched(p, u - 0.3, 1.08, u + 0.3, 1.9), fillP(glass))
        ..drawLine(p(u, 1.1), p(u, 1.85), strokeP(_mudwood, 1.4));
      if (on) glow(plain, p(u, 1.45), 17, const Color(0xFFFFE08A), 1.3);
    }
    // painted for a good welcome: a band, and a pot by the door
    for (var k = 0; k < 9; k++) {
      final u = -r + 0.25 + k * 0.45;
      plain
        ..drawPath(_poly([f(u - 0.14, 2.42), f(u, 2.56), f(u + 0.14, 2.42), f(u, 2.28)]), Paint()..color = k.isEven ? _cream : trim)
        ..drawPath(_poly([g(u - 0.14, 2.42), g(u, 2.56), g(u + 0.14, 2.42), g(u, 2.28)]), Paint()..color = k.isEven ? _cream : trim);
    }
    final pot = roomAt(1.3, r + 0.5);
    c
      ..drawPath(_poly([pot + const Offset(-5, -9), pot + const Offset(5, -9), pot + const Offset(3.6, 0), pot + const Offset(-3.6, 0)]), fillP(_clay))
      ..drawCircle(pot + const Offset(-3, -12), 4.2, fillP(_leaf))
      ..drawCircle(pot + const Offset(3.4, -13), 4.4, fillP(const Color(0xFF7FB96A)))
      ..drawCircle(pot + const Offset(0, -17), 2.4, fillP(const Color(0xFFE2857A)));
  }

  @override
  bool shouldRepaint(SmallHousePainter old) => old.lit != lit;
}

/// The whole house with its front open: what stands round and behind the rooms.
/// Drawn in the room's own steps, from the back corner of your room.
class WholeHousePainter extends CustomPainter {
  final double night, s;
  final RoomLook look;
  final Offset at; // where your room's box starts on the screen
  final bool front; // the edges over the rooms, rather than what's behind
  const WholeHousePainter({required this.night, required this.look, required this.at, required this.s, this.front = false});

  @override
  void paint(Canvas plain, Size size) {
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    Color see(Color d) => Color.lerp(d, Color.alphaBlend(const Color(0x99404A86), d), night)!;
    final mud = look == RoomLook.reef ? const Color(0xFFDDB07A) : _mix(roomColors(look).right, const Color(0xFFDDB07A), 0.35);
    final w = size.width / s, left = -at.dx / s, top = -at.dy / s, low = (size.height - at.dy) / s;
    if (!front) {
      final sky = Rect.fromLTRB(0, 0, size.width, size.height);
      final a = Color.lerp(const Color(0xFFBFE0EA), const Color(0xFF39487E), night)!, b = Color.lerp(const Color(0xFFFFF0D2), const Color(0xFF8A86AE), night)!;
      plain.drawRect(sky, Paint()..shader = ui.Gradient.linear(const Offset(0, 60), Offset(0, at.dy - 30), [a, b]));
      c.drawPath(Path()..addRect(sky), fillP(Color.lerp(const Color(0x66CFE6EA), const Color(0x554A578C), night)!));
    }
    plain
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(s);
    if (front) {
      // the thickness of the walls, seen from above
      for (final o in [_up, _right, Offset.zero]) {
        plain
          ..save()
          ..translate(o.dx, o.dy);
        const h = _wallHeight;
        c.drawPath(_poly([roomAt(0, 0, h), roomAt(0, 10.1, h), roomAt(-0.55, 10.1, h), roomAt(-0.55, -0.55, h), roomAt(10.1, -0.55, h), roomAt(10.1, 0, h)]), fillP(see(const Color(0xFFF3DDB2))));
        c
          ..drawPath(_alongX(10.1, -0.55, 0, 0, h), fillP(see(const Color(0xFFE6C18A))))
          ..drawPath(_alongY(10.1, -0.55, 0, 0, h), fillP(see(const Color(0xFFCFA26C))));
        plain.restore();
      }
      // the step your room stands on
      c
        ..drawPath(_alongX(10.1, 0, -0.55, 10.1, 0), fillP(see(const Color(0xFFD29E6A))))
        ..drawPath(_alongY(10.1, 0, -0.55, 10.1, 0), fillP(see(const Color(0xFFB98452))));
      plain.restore();
      return;
    }
    if (night < 0.5) {
      glow(plain, Offset(left + w * 0.19, top + 185), 80, const Color(0xFFFFE08A), 0.9);
      c.drawCircle(Offset(left + w * 0.19, top + 185), 26, fillP(const Color(0xFFFFD36B)));
      for (final (x, y, k) in [(0.72, 150.0, 1.0), (0.42, 112.0, 0.7)]) {
        final o = Offset(left + w * x, top + y);
        final cloud = Path()
          ..addOval(Rect.fromCenter(center: o, width: 74 * k, height: 26 * k))
          ..addOval(Rect.fromCenter(center: o + Offset(-16 * k, -10 * k), width: 38 * k, height: 30 * k))
          ..addOval(Rect.fromCenter(center: o + Offset(14 * k, -13 * k), width: 44 * k, height: 34 * k));
        plain.drawPath(cloud, Paint()..color = const Color(0xD9FFFDF6));
      }
    } else {
      for (final (x, y, r) in const [(0.1, 110.0, 4.0), (0.24, 190.0, 3.0), (0.37, 96.0, 3.4), (0.62, 130.0, 3.0), (0.73, 84.0, 4.0), (0.9, 180.0, 3.4), (0.84, 250.0, 2.8), (0.08, 290.0, 2.8)]) {
        sparkle(plain, Offset(left + w * x, top + y), r, const Color(0xFFFFF1C4));
      }
      final o = Offset(left + w * 0.19, top + 185);
      glow(plain, o, 70, const Color(0xFFFFF0C0), 0.5);
      plain.drawPath(Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: o, radius: 24)), Path()..addOval(Rect.fromCircle(center: o + const Offset(-11, -6), radius: 21))), Paint()..color = const Color(0xFFFFE9A6));
    }
    // the fields, and the dust of the yard
    _washed(c, plain, _swoop(Offset(left - 9, -206), [(Offset(left + w * 0.28, -262), Offset(left + w * 0.5, -232)), (Offset(left + w * 0.8, -262), Offset(left + w + 9, -210)), (Offset(left + w + 9, low), Offset(left + w + 9, low + 9)), (Offset(left + w / 2, low + 20), Offset(left - 9, low + 9))], close: true), see(const Color(0xFF93BE7C)));
    _washed(c, plain, _swoop(Offset(left - 9, 96), [(Offset(left + w * 0.3, 60), Offset(left + w * 0.5, 74)), (Offset(left + w * 0.8, 58), Offset(left + w + 9, 92)), (Offset(left + w + 9, low), Offset(left + w + 9, low + 9)), (Offset(left + w / 2, low + 20), Offset(left - 9, low + 9))], close: true), see(const Color(0xFFE3BE8C)));
    for (final (x, y) in const [(0.5, 250.0), (0.57, 232.0), (0.64, 256.0)]) {
      if (night > 0.5) break;
      final o = Offset(left + w * x, top + y);
      plain.drawPath(Path()..moveTo(o.dx - 9, o.dy - 4)..quadraticBezierTo(o.dx - 4, o.dy - 8, o.dx, o.dy)..quadraticBezierTo(o.dx + 4, o.dy - 8, o.dx + 9, o.dy - 4), strokeP(const Color(0xFF7D8AA0), 2.2));
    }
    // the path to the door
    _washed(c, plain, _swoop(const Offset(120, 330), [(const Offset(150, 420), Offset(60, low + 9)), (Offset(150, low + 12), Offset(250, low + 9)), (const Offset(250, 420), const Offset(232, 330))], close: true), see(const Color(0xFFF0D6A8)), 0.5);
    for (final (x, y, k) in const [(-84.0, 330.0, 1.0), (448.0, 344.0, 1.1), (392.0, 392.0, 0.7), (-30.0, 400.0, 0.7)]) {
      for (final (dx, dy, e) in const [(-12.0, 0.0, 11.0), (12.0, 1.0, 12.0), (0.0, -9.0, 13.0)]) {
        c.drawCircle(Offset(x + dx * k, y + dy * k), e * k, fillP(see(const Color(0xFF7FAE69))));
      }
      plain
        ..drawCircle(Offset(x - 5 * k, y - 8 * k), 2.6, Paint()..color = see(const Color(0xFFE2857A)))
        ..drawCircle(Offset(x + 9 * k, y - 2 * k), 2.6, Paint()..color = see(const Color(0xFFFFF1C4)));
    }
    _mosque(plain, c, const Offset(180, -84), see);
    _palm(c, Offset(left + w * 0.085, -120), 160, 1.2, -8, see);
    _palm(c, Offset(left + w * 0.93, -120), 130, 1.0, 9, see);
    // the shade of the house, then its two outer walls downstairs
    plain.drawPath(_poly([roomAt(-10.4, 10.4), roomAt(0, 10.6), roomAt(0, 11.4), roomAt(11, 11.4), roomAt(11.4, 0), roomAt(10.4, -10.4), roomAt(13, -9)]).shift(const Offset(0, 12)), Paint()
      ..color = const Color(0x4D352A20)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
    for (final (face, col, q) in [
      (_alongX(10.1, -10.1, -0.5, 0, _wallHeight), mud, (double u, double z) => roomAt(-10 + u, 10.1, z)),
      (_alongY(10.1, -10.1, -0.5, 0, _wallHeight), _shade(mud, 0.12), (double u, double z) => roomAt(10.1, -u, z)),
    ]) {
      _washed(c, plain, face, see(col));
      for (var i = 0; i < 16; i++) {
        final u = 0.2 + i * 0.61;
        plain.drawPath(_poly([q(u, 7.1), q(u + 0.46, 7.1), q(u + 0.23, 7.55)]), Paint()..color = see(i.isEven ? _kilim : const Color(0xFFF1D9AE)));
      }
      for (final u in const [3.0, 7.0]) {
        final lit = night > 0.3;
        if (lit) glow(plain, q(u, 2.6), 34, const Color(0xFFFFD27A), night);
        c
          ..drawPath(_arched(q, u - 0.95, 1.3, u + 0.95, 4.0), fillP(see(_cream)))
          ..drawPath(_arched(q, u - 0.65, 1.55, u + 0.65, 3.7), fillP(lit ? const Color(0xFFFFDE8A) : _teal))
          ..drawLine(q(u, 1.6), q(u, 3.6), strokeP(_mudwood, 2));
      }
    }
    plain.restore();
  }

  static final _up = roomAt(-10, 0, _wallHeight) - roomAt(0, 0), _right = roomAt(0, -10, _wallHeight) - roomAt(0, 0);

  /// Where the library's box and the sitting room's start, from your room's.
  static Offset get library => _up;
  static Offset get majlis => _right;

  void _palm(CrayonCanvas c, Offset foot, double high, double k, double lean, Color Function(Color) see) => countryPalm(c, foot, high, k, lean: lean, at: see);

  void _mosque(Canvas plain, CrayonCanvas c, Offset o, Color Function(Color) see) {
    final stone = see(const Color(0xFFF2E2C2)), side = see(const Color(0xFFDCC49A)), dome = see(const Color(0xFF7FB3A6)), lit = night > 0.3;
    Path box(double x0, double y0, double x1, double y1) => Path()..addRect(Rect.fromLTRB(o.dx + x0, o.dy + y0, o.dx + x1, o.dy + y1));
    if (lit) glow(plain, o + const Offset(0, -70), 150, const Color(0xFFFFD27A), 0.7 * night);
    // the minaret, in three turns with their balconies
    for (final (x0, x1, y0, y1) in const [(62.0, 92.0, -150.0, 20.0), (65.0, 89.0, -214.0, -156.0), (69.0, 85.0, -252.0, -220.0)]) {
      _washed(c, plain, box(x0, y0, x1, y1), stone, 0.5);
      plain.drawPath(box(x0 + (x1 - x0) * 0.66, y0, x1, y1), Paint()..color = side.withValues(alpha: 0.75));
    }
    for (final (x0, x1, y) in const [(57.0, 97.0, -152.0), (61.0, 93.0, -216.0)]) {
      c.drawPath(box(x0, y - 7, x1, y), fillP(side));
      if (lit) {
        for (var x = x0 + 4; x < x1; x += 8) {
          glow(plain, o + Offset(x, y - 9), 7, const Color(0xFFFFE08A), 1.4);
        }
      }
    }
    for (final y in const [-196.0, -128.0, -96.0]) {
      plain.drawPath(_arched((u, z) => o + Offset(77 + u, y - z), -4, -10, 4, 10), Paint()..color = lit ? const Color(0xFFFFDE8A) : see(const Color(0xFF8A6A4E)));
    }
    c.drawPath(
        Path()
          ..moveTo(o.dx + 69, o.dy - 252)
          ..quadraticBezierTo(o.dx + 62, o.dy - 272, o.dx + 77, o.dy - 286)
          ..quadraticBezierTo(o.dx + 92, o.dy - 272, o.dx + 85, o.dy - 252)
          ..close(),
        fillP(dome));
    // the hall, and its dome
    _washed(c, plain, box(-88, -62, 62, 24), stone, 0.5);
    for (var i = 0; i < 9; i++) {
      c.drawPath(box(-88 + i * 17.0, -71, -88 + i * 17.0 + 9, -62), fillP(stone));
    }
    c.drawPath(box(-52, -84, 26, -66), fillP(side));
    c.drawPath(
        Path()
          ..moveTo(o.dx - 50, o.dy - 84)
          ..cubicTo(o.dx - 66, o.dy - 124, o.dx - 32, o.dy - 148, o.dx - 13, o.dy - 166)
          ..cubicTo(o.dx + 6, o.dy - 148, o.dx + 40, o.dy - 124, o.dx + 24, o.dy - 84)
          ..close(),
        fillP(dome));
    for (final dx in const [-22.0, -4.0]) {
      plain.drawPath(
          Path()
            ..moveTo(o.dx + dx * 1.35 - 0, o.dy - 86)
            ..quadraticBezierTo(o.dx + dx * 2.0 + 10, o.dy - 126, o.dx - 13, o.dy - 160),
          strokeP(see(const Color(0xFF5E9488)), 1.8));
    }
    for (final (x, y) in const [(-13.0, -166.0), (77.0, -286.0)]) {
      final f = o + Offset(x, y);
      plain.drawLine(f, f + const Offset(0, -12), strokeP(_gold, 2));
      plain.drawPath(Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: f + const Offset(0, -18), radius: 6)), Path()..addOval(Rect.fromCircle(center: f + const Offset(2.4, -19.6), radius: 4.8))), Paint()..color = _gold);
    }
    for (final x in const [-66.0, -38.0, -10.0, 18.0, 44.0]) {
      final hole = _arched((u, z) => o + Offset(x + u, 10 - z), -9, 0, 9, 50);
      if (lit) glow(plain, o + Offset(x, -14), 20, const Color(0xFFFFD27A), 1);
      c.drawPath(hole, fillP(lit ? const Color(0xFFFFDE8A) : see(const Color(0xFFB98A62))));
    }
  }

  @override
  bool shouldRepaint(WholeHousePainter old) => old.night != night || old.look != look || old.at != at || old.s != s;
}
