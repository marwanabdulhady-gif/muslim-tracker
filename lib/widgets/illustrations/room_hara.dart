part of 'room.dart';

// The house's front door, the small square outside it, and its notice board.
// They are drawn 390 wide; a wider size shows more on both sides.

void _wash2(CrayonCanvas c, Canvas plain, Path p, Color col, [double by = 0.6]) => _washed(c, plain, p, col, by);

CrayonCanvas _pen(Canvas plain) => CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);

/// The front of the house, as someone who was invited finds it.
class FrontDoorPainter extends CustomPainter {
  final double night;
  final double base; // where the step is
  const FrontDoorPainter({this.night = 0, this.base = 590});

  @override
  void paint(Canvas plain, Size s) {
    final c = _pen(plain), w = s.width, m = w / 2;
    Color see(Color d) => Color.lerp(d, Color.alphaBlend(const Color(0x99404A86), d), night)!;
    final sky = Rect.fromLTRB(0, 0, w, 190);
    plain.drawRect(sky, Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, 190), [Color.lerp(const Color(0xFFBFE0EA), const Color(0xFF39487E), night)!, Color.lerp(const Color(0xFFFFF0D2), const Color(0xFF8A86AE), night)!]));
    c.drawRect(sky, fillP(Color.lerp(const Color(0x55CFE6EA), const Color(0x444A578C), night)!));
    if (night > 0.5) {
      for (final (x, y, r) in const [(40.0, 60.0, 4.0), (110.0, 96.0, 3.0), (176.0, 48.0, 3.4), (300.0, 104.0, 3.0), (352.0, 58.0, 4.0)]) {
        sparkle(plain, Offset(x, y), r, const Color(0xFFFFF1C4));
      }
      const o = Offset(262, 74);
      glow(plain, o, 60, const Color(0xFFFFF0C0), 0.5);
      plain.drawPath(Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: o, radius: 20)), Path()..addOval(Rect.fromCircle(center: o + const Offset(-9, -5), radius: 17.5))), Paint()..color = const Color(0xFFFFE9A6));
    } else {
      glow(plain, const Offset(70, 84), 56, const Color(0xFFFFE08A), 0.9);
      c.drawCircle(const Offset(70, 84), 20, fillP(const Color(0xFFFFD36B)));
      final cloud = Path()
        ..addOval(Rect.fromCenter(center: const Offset(300, 90), width: 74, height: 24))
        ..addOval(Rect.fromCenter(center: const Offset(286, 80), width: 38, height: 28))
        ..addOval(Rect.fromCenter(center: const Offset(312, 78), width: 42, height: 30));
      plain.drawPath(cloud, Paint()..color = const Color(0xE6FFFDF6));
    }
    countryPalm(c, const Offset(28, 330), 196, 1.15, lean: -6, at: see);
    // the ground, then the wall with its painted edge
    _wash2(c, plain, Path()..addRect(Rect.fromLTRB(-9, base - 18, w + 9, s.height + 9)), see(const Color(0xFFE3BE8C)));
    _wash2(c, plain, _swoop(Offset(m - 74, base + 4), [(Offset(m - 84, base + 90), Offset(m - 150, s.height + 9)), (Offset(m, s.height + 14), Offset(m + 150, s.height + 9)), (Offset(m + 84, base + 90), Offset(m + 74, base + 4))], close: true), see(const Color(0xFFF0D6A8)), 0.5);
    const mud = Color(0xFFDDB07A);
    final wall = _poly([const Offset(-9, 172), Offset(w * 0.3, 168), Offset(w * 0.7, 171), Offset(w + 9, 167), Offset(w + 9, base), Offset(-9, base)]);
    _wash2(c, plain, wall, see(mud));
    _flecks(plain, wall, 7, 150);
    c.drawPath(_poly([const Offset(-9, 158), Offset(w + 9, 154), Offset(w + 9, 174), const Offset(-9, 178)]), fillP(see(const Color(0xFFF3DDB2))));
    for (var i = 0; i * 27.0 < w + 20; i++) {
      final x = 8 + i * 27.0;
      plain.drawPath(_poly([Offset(x - 9, 190), Offset(x + 9, 190), Offset(x, 204)]), Paint()..color = see(i.isEven ? _kilim : const Color(0xFFF6E2B8)));
    }
    _wash2(c, plain, Path()..addRect(Rect.fromLTRB(-9, base - 62, w + 9, base)), see(_wash), 0.5);
    plain.drawLine(Offset(-9, base - 63), Offset(w + 9, base - 63), strokeP(see(_kilim), 2));
    // the door in its arch
    Offset p(double u, double z) => Offset(m + u, base - z);
    c
      ..drawPath(_arched(p, -112, 0, 112, 318), fillP(see(const Color(0xFFF1D9AE))))
      ..drawPath(_arched(p, -96, 0, 96, 301), fillP(see(_cream)));
    for (var i = 0; i < 15; i++) {
      final t = i / 14 * math.pi, o = p(-math.cos(t) * 104, 191 + math.sin(t) * 118);
      plain.drawPath(_poly([o + const Offset(0, -6), o + const Offset(5, 0), o + const Offset(0, 6), o + const Offset(-5, 0)]), Paint()..color = see(const [_kilim, _gold, _teal][i % 3]));
    }
    final hole = _arched(p, -82, 0, 82, 286), lit = night > 0.3;
    final wood = see(_teal);
    c.drawPath(hole, fillP(wood));
    plain.drawPath(hole, Paint()..color = wood.withValues(alpha: 0.55));
    // the fan of glass over the two leaves
    final fan = Path.combine(PathOperation.intersect, hole, Path()..addRect(Rect.fromLTRB(m - 90, base - 300, m + 90, base - 206)));
    plain.drawPath(fan, Paint()..color = lit ? const Color(0xFFFFDE8A) : const Color(0xFFFFF1CC));
    if (lit) glow(plain, p(0, 240), 86, const Color(0xFFFFD27A), 0.9);
    plain
      ..save()
      ..clipPath(fan);
    for (var i = 1; i < 6; i++) {
      final a = i / 6 * math.pi;
      c.drawLine(p(0, 204), p(0, 204) + Offset(-math.cos(a) * 110, -math.sin(a) * 110), strokeP(see(_shade(_teal, 0.2)), 3));
    }
    c.drawArc(Rect.fromCircle(center: p(0, 204), radius: 34), math.pi, math.pi, true, fillP(see(_kilim)));
    plain.restore();
    c.drawLine(p(-82, 206), p(82, 206), strokeP(see(_shade(_teal, 0.3)), 6));
    c.drawLine(p(0, 0), p(0, 206), strokeP(see(_shade(_teal, 0.4)), 2.4));
    for (final x in const [-72.0, 10.0]) {
      for (final (lo, hi) in const [(14.0, 88.0), (102.0, 192.0)]) {
        final r = Rect.fromLTRB(m + x, base - hi, m + x + 62, base - lo);
        c.drawRect(r, fillP(see(_tint(_teal, 0.22))));
        final o = r.center;
        for (final k in const [20.0, 11.0]) {
          c.drawPath(_poly([o + Offset(0, -k * 1.25), o + Offset(k, 0), o + Offset(0, k * 1.25), o + Offset(-k, 0)]), fillP(see(k > 15 ? _teal : _gold)));
        }
      }
    }
    // the knocker, a brass hand
    final k = p(13, 97);
    c
      ..drawCircle(k + const Offset(0, -5), 6, fillP(see(_brass)))
      ..drawOval(Rect.fromCenter(center: k + const Offset(0, 8), width: 15, height: 20), strokeP(see(_brass), 3.6));
    c.drawCircle(p(-10, 97), 4, fillP(see(_brass)));
    // the step
    c
      ..drawRect(Rect.fromLTRB(m - 122, base - 4, m + 122, base + 12), fillP(see(const Color(0xFFF3DDB2))))
      ..drawRect(Rect.fromLTRB(m - 138, base + 12, m + 138, base + 30), fillP(see(const Color(0xFFE2BE88))));
    // a lamp on its hook, pots of basil and a water jar
    final h = Offset(w - 46, 318);
    c.drawLine(h + const Offset(24, -30), h + const Offset(0, -34), strokeP(see(_dark), 3));
    if (lit) glow(plain, h + const Offset(0, 10), 84, const Color(0xFFFFC65A), 1.3);
    plain
      ..save()
      ..translate(h.dx, h.dy - 36)
      ..scale(1.5);
    _stormLamp(_pen(plain), Offset.zero, 1, on: lit);
    plain.restore();
    for (final (x, y, r, f) in [(w - 46, base + 26, 1.0, true), (w - 14, base + 40, 0.8, false), (64.0, base + 30, 0.9, true)]) {
      final o = Offset(x, y);
      c.drawPath(_poly([o + Offset(-17 * r, -32 * r), o + Offset(17 * r, -32 * r), o + Offset(12 * r, 0), o + Offset(-12 * r, 0)]), fillP(see(_clay)));
      c.drawRect(Rect.fromLTRB(x - 19 * r, y - 38 * r, x + 19 * r, y - 30 * r), fillP(see(_tint(_clay, 0.15))));
      for (final (dx, dy, e) in const [(-13.0, -45.0, 12.0), (13.0, -46.0, 12.5), (0.0, -58.0, 14.0), (-7.0, -50.0, 11.0), (8.0, -52.0, 11.0)]) {
        c.drawCircle(o + Offset(dx * r, dy * r), e * r, fillP(see(dx == 0 ? const Color(0xFF7FB96A) : const Color(0xFF5E9457))));
      }
      if (f) {
        for (final (dx, dy) in const [(-12.0, -52.0), (4.0, -64.0), (14.0, -44.0)]) {
          countryRose(plain, o + Offset(dx * r, dy * r), 4 * r, see(const Color(0xFFE2857A)));
        }
      }
    }
    if (night > 0.02) {
      final below = Rect.fromLTRB(0, 150, w, s.height);
      plain.drawRect(below, Paint()
        ..blendMode = BlendMode.multiply
        ..color = _mix(Colors.white, const Color(0xFFE9E4F2), night));
      glow(plain, p(0, 236), 210, const Color(0xFFFFC65A), 0.8 * night);
      glow(plain, h + const Offset(0, 12), 110, const Color(0xFFFFC65A), 0.9 * night);
      plain.drawPath(fan, Paint()..color = const Color(0xFFFFE197));
      plain
        ..save()
        ..clipPath(fan);
      for (var i = 1; i < 6; i++) {
        final a = i / 6 * math.pi;
        c.drawLine(p(0, 204), p(0, 204) + Offset(-math.cos(a) * 110, -math.sin(a) * 110), strokeP(const Color(0xFF3D6F78), 3));
      }
      c.drawArc(Rect.fromCircle(center: p(0, 204), radius: 34), math.pi, math.pi, true, fillP(const Color(0xFFA8473F)));
      plain.restore();
      c.drawPath(_poly([p(-60, -30), p(60, -30), p(110, -120), p(-110, -120)]), Paint()..color = const Color(0x1FFFE08A));
    }
  }

  @override
  bool shouldRepaint(FrontDoorPainter old) => old.night != night || old.base != base;
}

/// The small square outside the house: the mosque on one side, and the clubs'
/// wall with its notice board on the other.
class HaraPainter extends CustomPainter {
  final double night;
  final int papers; // on the board
  final bool rug;
  final Ambience around;
  final double lift; // how far up the mat is, to clear a slip
  const HaraPainter({this.lift = 0, required this.around, this.night = 0, this.papers = 3, this.rug = true});

  static const ground = 424.0, mosque = Offset(124, 398), tray = Offset(196, 596);

  @override
  void paint(Canvas plain, Size full) {
    final side = (full.width - 390) / 2, s = Size(390 + side, full.height);
    plain.translate(side, 0);
    final c = _pen(plain), w = s.width, left = -side, lit = night > 0.3;
    Color see(Color d) => Color.lerp(d, Color.alphaBlend(const Color(0x99404A86), d), night)!;
    final sky = Rect.fromLTRB(left, 0, w, ground);
    plain.drawRect(sky, Paint()..shader = ui.Gradient.linear(const Offset(0, 30), const Offset(0, ground - 60), [Color.lerp(const Color(0xFFBFE0EA), const Color(0xFF39487E), night)!, Color.lerp(const Color(0xFFFFF0D2), const Color(0xFF8A86AE), night)!]));
    c.drawRect(sky, fillP(Color.lerp(const Color(0x55CFE6EA), const Color(0x444A578C), night)!));
    if (lit) {
      for (final (x, y, r) in const [(36.0, 70.0, 4.0), (92.0, 40.0, 3.0), (150.0, 92.0, 3.4), (286.0, 60.0, 3.0), (352.0, 130.0, 4.0), (262.0, 160.0, 3.0)]) {
        sparkle(plain, Offset(x, y), r, const Color(0xFFFFF1C4));
      }
      const o = Offset(322, 78);
      glow(plain, o, 60, const Color(0xFFFFF0C0), 0.5);
      plain.drawPath(Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: o, radius: 20)), Path()..addOval(Rect.fromCircle(center: o + const Offset(-9, -5), radius: 17.5))), Paint()..color = const Color(0xFFFFE9A6));
    } else {
      glow(plain, const Offset(318, 92), 62, const Color(0xFFFFE08A), 0.9);
      c.drawCircle(const Offset(318, 92), 21, fillP(const Color(0xFFFFD36B)));
      final cloud = Path()
        ..addOval(Rect.fromCenter(center: const Offset(66, 110), width: 78, height: 26))
        ..addOval(Rect.fromCenter(center: const Offset(50, 99), width: 40, height: 30))
        ..addOval(Rect.fromCenter(center: const Offset(80, 97), width: 44, height: 32));
      plain.drawPath(cloud, Paint()..color = const Color(0xE6FFFDF6));
    }
    _wash2(c, plain, _swoop(Offset(left - 9, 352), [(Offset(w * 0.3, 318), Offset(w * 0.55, 344)), (Offset(w * 0.8, 322), Offset(w + 9, 350)), (Offset(w + 9, 400), Offset(w + 9, 440)), (Offset(w / 2, 446), Offset(left - 9, 440))], close: true), see(const Color(0xFF93BE7C)));
    countryPalm(c, const Offset(14, 410), 150, 0.95, lean: -5, at: see);
    countryPalm(c, const Offset(258, 400), 176, 0.95, lean: 6, at: see);
    // the ground
    _wash2(c, plain, _swoop(Offset(left - 9, ground), [(Offset(w / 2, ground - 12), Offset(w + 9, ground)), (Offset(w + 9, 700), Offset(w + 9, s.height + 9)), (Offset(w / 2, s.height + 20), Offset(left - 9, s.height + 9))], close: true), see(const Color(0xFFE3BE8C)));
    // paths from your door to each
    _wash2(c, plain, _swoop(Offset(120, s.height + 9), [(const Offset(150, 690), const Offset(96, 560)), (const Offset(78, 490), const Offset(92, ground - 2)), (const Offset(116, ground - 4), const Offset(132, ground - 2)), (const Offset(140, 500), const Offset(196, 520)), (const Offset(280, 520), const Offset(300, ground + 22)), (const Offset(330, ground + 16), const Offset(352, ground + 24)), (const Offset(330, 560), const Offset(290, 610)), (const Offset(262, 690), Offset(286, s.height + 9))], close: true), see(const Color(0xFFF0D6A8)), 0.5);
    plain
      ..save()
      ..translate(mosque.dx, mosque.dy)
      ..scale(1.16);
    WholeHousePainter(night: night, look: RoomLook.reef, at: Offset.zero, s: 1)._mosque(plain, _pen(plain), Offset.zero, see);
    plain.restore();
    _clubs(plain, c, s, see, lit);
    _string(plain, c, see, lit);
    if (rug) {
      plain
        ..save()
        ..translate(0, -lift);
      _sitting(plain, _pen(plain), (d) => Color.lerp(d, see(d), 0.35)!, lit);
      plain.restore();
    }
    for (final (x, y, k) in const [(22.0, 470.0, 1.0), (366.0, 668.0, 1.1), (30.0, 700.0, 0.8)]) {
      for (final (dx, dy, e) in const [(-12.0, 0.0, 11.0), (12.0, 1.0, 12.0), (0.0, -9.0, 13.0)]) {
        c.drawCircle(Offset(x + dx * k, y + dy * k), e * k, fillP(see(const Color(0xFF7FAE69))));
      }
      plain
        ..drawCircle(Offset(x - 5 * k, y - 8 * k), 2.6, Paint()..color = see(const Color(0xFFE2857A)))
        ..drawCircle(Offset(x + 9 * k, y - 2 * k), 2.6, Paint()..color = see(const Color(0xFFFFF1C4)));
    }
    if (lit) {
      plain.drawRect(Rect.fromLTRB(left, ground, w, s.height), Paint()
        ..blendMode = BlendMode.multiply
        ..color = _mix(Colors.white, const Color(0xFFDFDAEE), night));
      glow(plain, tray + Offset(0, -8 - lift), 170, const Color(0xFFFFB45A), 0.9);
    }
  }

  /// A mud wall under an awning, with the board on it and a bench below.
  void _clubs(Canvas plain, CrayonCanvas c, Size s, Color Function(Color) see, bool lit) {
    const l = 254.0, t = 236.0, b = ground + 20;
    final wall = Path()..addRect(Rect.fromLTRB(l, t, s.width + 9, b));
    _wash2(c, plain, wall, see(const Color(0xFFD9A06C)));
    _flecks(plain, wall, 9, 40);
    c.drawRect(Rect.fromLTRB(l - 5, t - 12, s.width + 9, t + 2), fillP(see(const Color(0xFFF3DDB2))));
    // the awning
    for (var i = 0; l - 8 + i * 19.0 < s.width; i++) {
      final x = l - 8 + i * 19.0;
      c.drawPath(_swoop(Offset(x + 6, t + 8), [(Offset(x + 15, t + 7), Offset(x + 25, t + 8)), (Offset(x + 21, t + 22), Offset(x + 19, t + 36)), (Offset(x + 9.5, t + 46), Offset(x, t + 36)), (Offset(x + 2, t + 22), Offset(x + 6, t + 8))], close: true), fillP(see(i.isEven ? _kilim : _cream)));
    }
    // the board
    const f = Rect.fromLTRB(270, 292, 378, 386);
    if (lit) glow(plain, f.center, 90, const Color(0xFFFFD27A), 1.1);
    c
      ..drawRect(f, fillP(see(_dark)))
      ..drawRect(f.deflate(6), fillP(see(const Color(0xFFE7C591))));
    plain.drawRect(f.deflate(6), Paint()..color = see(const Color(0xFFE7C591)).withValues(alpha: 0.5));
    const at = [(283.0, 304.0, 26.0, 32.0, -0.05), (316.0, 306.0, 24.0, 29.0, 0.06), (346.0, 303.0, 23.0, 30.0, -0.03), (290.0, 343.0, 27.0, 30.0, 0.04)];
    const cols = [Color(0xFFFFFAEC), Color(0xFFF7D9C4), Color(0xFFD6E6D2), Color(0xFFFBE7B0)];
    for (final (i, (x, y, w, h, a)) in at.indexed) {
      if (i >= papers) break;
      plain
        ..save()
        ..translate(x + w / 2, y)
        ..rotate(a);
      c.drawRect(Rect.fromLTWH(-w / 2, 0, w, h), fillP(see(cols[i])));
      for (var k = 0; k < 3; k++) {
        plain.drawLine(Offset(-w / 2 + 5, 11 + k * 6.0), Offset(w / 2 - 5 - k * 3, 11 + k * 6.0), strokeP(see(const Color(0xFF8A7A62)), 1.5));
      }
      c.drawCircle(const Offset(0, 3), 2.6, fillP(see(_kilim)));
      plain.restore();
    }
    // one place left for yours, in pencil
    final free = papers == 0 ? const Rect.fromLTWH(307, 318, 34, 42) : const Rect.fromLTWH(331, 342, 29, 32);
    for (final (a, b) in [(free.topLeft, free.topRight), (free.topRight, free.bottomRight), (free.bottomRight, free.bottomLeft), (free.bottomLeft, free.topLeft)]) {
      for (var k = 0; k < 5; k++) {
        plain.drawLine(Offset.lerp(a, b, k / 5)!, Offset.lerp(a, b, (k + 0.55) / 5)!, strokeP(see(const Color(0xFF7A5A38)), 1.6));
      }
    }
    plain
      ..drawLine(free.center - const Offset(6, 0), free.center + const Offset(6, 0), strokeP(see(const Color(0xFF7A5A38)), 2))
      ..drawLine(free.center - const Offset(0, 6), free.center + const Offset(0, 6), strokeP(see(const Color(0xFF7A5A38)), 2));
    // the bench
    for (final x in const [274.0, 366.0]) {
      c.drawRect(Rect.fromLTWH(x, 424, 9, 24), fillP(see(_shade(_mudwood, 0.25))));
    }
    c.drawRect(const Rect.fromLTRB(262, 414, 386, 427), fillP(see(_mudwood)));
    for (final (x, col) in const [(288.0, _leaf), (344.0, Color(0xFF6F93B0))]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 411), width: 34, height: 11), fillP(see(col)));
    }
  }

  /// Small flags and lamps from the minaret to the clubs' roof.
  void _string(Canvas plain, CrayonCanvas c, Color Function(Color) see, bool lit) {
    const a = Offset(210, 226), b = Offset(258, 226);
    for (final (from, to, sag, n) in [(a, b, 12.0, 3), (const Offset(112, 214), a, 20.0, 0)]) {
      if (n == 0) continue;
      final mid = Offset.lerp(from, to, 0.5)! + Offset(0, sag);
      c.drawPath(_swoop(from, [(mid, to)]), strokeP(see(_dark), 1.2));
      for (var i = 0; i < n; i++) {
        final t = (i + 0.5) / n, o = from * ((1 - t) * (1 - t)) + mid * (2 * t * (1 - t)) + to * (t * t);
        if (i.isOdd) {
          if (lit) glow(plain, o + const Offset(0, 6), 16, const Color(0xFFFFD27A), 1.3);
          c.drawOval(Rect.fromCenter(center: o + const Offset(0, 6), width: 8, height: 11), fillP(lit ? const Color(0xFFFFE9A6) : const Color(0xFFF6CE72)));
        } else {
          c.drawPath(_poly([o + const Offset(-6, 0), o + const Offset(6, 0), o + const Offset(0, 12)]), fillP(see(const [_kilim, _teal, _gold, _leaf][(i ~/ 2) % 4])));
        }
      }
    }
  }

  static const seats = [Offset(104, 612), Offset(196, 656), Offset(288, 612), Offset(196, 560)];

  /// Where people sit outside: a mat, cushions and the tray.
  void _sitting(Canvas plain, CrayonCanvas c, Color Function(Color) see, bool lit) {
    final o = tray + const Offset(0, 8);
    c
      ..drawOval(Rect.fromCenter(center: o + const Offset(0, 4), width: 298, height: 148), fillP(see(_shade(_kilim, 0.2))))
      ..drawOval(Rect.fromCenter(center: o, width: 298, height: 148), fillP(see(_kilim)))
      ..drawOval(Rect.fromCenter(center: o, width: 272, height: 132), fillP(see(const Color(0xFFF1D9AE))))
      ..drawOval(Rect.fromCenter(center: o, width: 256, height: 122), fillP(see(_teal)))
      ..drawOval(Rect.fromCenter(center: o, width: 180, height: 84), strokeP(see(_gold), 1.8));
    for (var i = 0; i < 26; i++) {
      final t = i / 26 * 2 * math.pi, q = o + Offset(math.cos(t) * 142.5, math.sin(t) * 70);
      plain.drawPath(_poly([q + const Offset(0, -4), q + const Offset(4.6, 0), q + const Offset(0, 4), q + const Offset(-4.6, 0)]), Paint()..color = see(i.isEven ? _kilim : _gold));
    }
    for (final (i, q) in seats.indexed) {
      final col = const [_kilim, _leaf, Color(0xFF6F93B0), _gold][i];
      c
        ..drawOval(Rect.fromCenter(center: q + const Offset(0, 4), width: 66, height: 31), fillP(see(_shade(col))))
        ..drawOval(Rect.fromCenter(center: q, width: 66, height: 31), fillP(see(col)))
        ..drawOval(Rect.fromCenter(center: q, width: 48, height: 22), strokeP(see(_cream), 1.3));
      countryRose(plain, q, 5, see(_cream));
    }
    plain
      ..save()
      ..translate(tray.dx - MajlisPlaces.tray.dx * 1.0, tray.dy - MajlisPlaces.tray.dy);
    MajlisPainter(around: around)._tray(plain, _pen(plain));
    plain.restore();
  }

  @override
  bool shouldRepaint(HaraPainter old) => old.night != night || old.papers != papers || old.rug != rug || old.lift != lift || old.around != around;
}

/// The notice board close to.
class BoardPainter extends CustomPainter {
  final double night;
  const BoardPainter({this.night = 0});
  @override
  void paint(Canvas plain, Size s) {
    final c = _pen(plain), all = Offset.zero & s;
    _wash2(c, plain, Path()..addRect(all.inflate(9)), const Color(0xFFD9A06C));
    _flecks(plain, Path()..addRect(all), 5, 90);
    for (var i = 0; -14 + i * 54.0 < s.width; i++) {
      final x = -14 + i * 54.0;
      c.drawPath(_swoop(Offset(x + 8, -6), [(Offset(x + 27, -6), Offset(x + 60, -6)), (Offset(x + 57, 24), Offset(x + 54, 50)), (Offset(x + 27, 74), Offset(x, 50)), (Offset(x + 4, 24), Offset(x + 8, -6))], close: true), fillP(i.isEven ? _kilim : _cream));
    }
    final f = Rect.fromLTRB(12, 92, s.width - 12, s.height - 112);
    plain.drawRect(f.shift(const Offset(0, 7)), Paint()
      ..color = const Color(0x4D352A20)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    _wash2(c, plain, Path()..addRect(f), _dark, 0.4);
    final inside = Path()..addRect(f.deflate(11));
    _wash2(c, plain, inside, const Color(0xFFE9CB9A), 0.75);
    _flecks(plain, inside, 21, 120);
    for (final o in [f.topLeft + const Offset(6, 6), f.topRight + const Offset(-6, 6), f.bottomLeft + const Offset(6, -6), f.bottomRight + const Offset(-6, -6)]) {
      plain.drawCircle(o, 2.6, Paint()..color = _gold);
    }
    if (night > 0.02) {
      plain.drawRect(all, Paint()
        ..blendMode = BlendMode.multiply
        ..color = _mix(Colors.white, const Color(0xFF9C97BE), night));
      glow(plain, Offset(s.width / 2, s.height * 0.3), s.width * 0.8, const Color(0xFFFFC66A), 0.9 * night);
    }
  }

  @override
  bool shouldRepaint(BoardPainter old) => old.night != night;
}
