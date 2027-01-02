part of 'room.dart';

// What the family's ages are drawn with: the roof, the grandparents' wall, the
// rounds that need no reading, and the page the family's tree grows on.

/// Up on the roof at home: a place for whoever wants to be near the others and
/// by themselves. Drawn 390 wide; what's wider shows more on both sides.
class RoofPainter extends CustomPainter {
  final DayLight light;
  final double night;
  const RoofPainter(this.light, this.night);

  /// Where someone sits on the mattress, and how large.
  static const at = Offset(-112, 236), k = 1.68;
  static Offset place(double x, double y, [double z = 0]) => at + roomAt(x, y, z) * k;

  @override
  void paint(Canvas plain, Size size) {
    final c = _pen(plain), w = size.width;
    Color see(Color d) => Color.lerp(d, Color.alphaBlend(const Color(0x66404A86), d), night)!;
    final sky = Rect.fromLTRB(0, 0, w, 520);
    plain.drawRect(sky, Paint()..shader = ui.Gradient.linear(Offset.zero, const Offset(0, 430), [Color.lerp(light.skyTop, const Color(0xFF39487E), night * 0.4)!, Color.lerp(light.skyLow, const Color(0xFF8A86AE), night * 0.5)!]));
    c.drawRect(sky, fillP(light.skyTop.withValues(alpha: 0.18)));
    if (night > 0.4) {
      for (final (x, y, r) in const [(36.0, 92.0, 4.0), (104.0, 148.0, 3.0), (150.0, 62.0, 3.4), (212.0, 124.0, 3.0), (326.0, 158.0, 3.0), (364.0, 84.0, 4.0), (62.0, 210.0, 2.6), (262.0, 206.0, 2.6)]) {
        sparkle(plain, Offset(x, y), r * night, const Color(0xFFFFF1C4));
      }
      const o = Offset(286, 92);
      glow(plain, o, 84, const Color(0xFFFFF0C0), 0.55 * night);
      plain.drawPath(Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: o, radius: 25)), Path()..addOval(Rect.fromCircle(center: o + const Offset(-11, -6), radius: 22))), Paint()..color = const Color(0xFFFFE9A6).withValues(alpha: night));
    } else {
      final cloud = Path()
        ..addOval(Rect.fromCenter(center: const Offset(286, 120), width: 92, height: 28))
        ..addOval(Rect.fromCenter(center: const Offset(268, 108), width: 46, height: 34))
        ..addOval(Rect.fromCenter(center: const Offset(302, 106), width: 52, height: 36));
      plain.drawPath(cloud, Paint()..color = const Color(0xD9FFFDF6));
    }
    // the neighbours: flat roofs, a dome and two minarets, a window lit here and there
    void house(double x, double top, double wide, Color col, {int windows = 2, int lit = 0}) {
      _washed(c, plain, _poly([Offset(x, top), Offset(x + wide, top), Offset(x + wide, 470), Offset(x, 470)]), see(col), 0.7);
      c.drawRect(Rect.fromLTWH(x - 3, top - 5, wide + 6, 6), fillP(see(_tint(col, 0.4))));
      for (var i = 0; i < windows; i++) {
        final on = night > 0.3 && i == lit, r = Rect.fromLTWH(x + 12 + i * 26, top + 17, 13, 20);
        if (on) glow(plain, r.center, 30, const Color(0xFFFFC65A), 0.9 * night);
        c.drawPath(Path()..addRRect(RRect.fromRectAndCorners(r, topLeft: const Radius.circular(7), topRight: const Radius.circular(7))), fillP(on ? const Color(0xFFFFE08A) : see(const Color(0xFF6E8FA0))));
      }
    }

    void minaret(double x, double top) {
      final m = see(const Color(0xFFEAD2A4));
      c
        ..drawPath(_poly([Offset(x - 7, 470), Offset(x - 5.5, top + 44), Offset(x + 5.5, top + 44), Offset(x + 7, 470)]), fillP(m))
        ..drawRect(Rect.fromLTRB(x - 10, top + 38, x + 10, top + 45), fillP(see(_shade(const Color(0xFFEAD2A4), 0.15))))
        ..drawPath(_poly([Offset(x - 5, top + 38), Offset(x - 4.4, top + 18), Offset(x + 4.4, top + 18), Offset(x + 5, top + 38)]), fillP(m))
        ..drawPath(_swoop(Offset(x - 6, top + 18), [(Offset(x - 5, top + 7), Offset(x, top)), (Offset(x + 5, top + 7), Offset(x + 6, top + 18))], close: true), fillP(see(_teal)));
      if (night > 0.3) glow(plain, Offset(x, top + 30), 22, const Color(0xFFA8F0C0), 0.9 * night);
    }

    minaret(w * 0.5 - 12, 236);
    c.drawPath(_swoop(Offset(w * 0.5 + 4, 372), [(Offset(w * 0.5 + 6, 322), Offset(w * 0.5 + 42, 314)), (Offset(w * 0.5 + 80, 322), Offset(w * 0.5 + 80, 372))], close: true), fillP(see(const Color(0xFF7FB0A4))));
    house(w * 0.5 - 2, 370, 88, const Color(0xFFEFD9AE), windows: 3, lit: 1);
    house(-20, 352, 92, const Color(0xFFE2B98A), lit: 1);
    house(64, 384, 72, const Color(0xFFF0DDB8));
    house(w - 104, 356, 74, const Color(0xFFD9A98A), lit: 0);
    house(w - 42, 378, 80, const Color(0xFFEFD9AE));
    countryPalm(c, Offset(w - 84, 470), 168, 0.9, lean: 7, at: see);

    plain
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(k);
    const h = 1.25;
    final floor = _poly([roomAt(0, 0), roomAt(26, 0), roomAt(26, 26), roomAt(0, 26)]);
    _washed(c, plain, floor, see(const Color(0xFFE0B98A)));
    _flecks(plain, floor, 9, 220);
    for (final (p, col) in [(_alongY(0, 0, 0, 24, h), const Color(0xFFD2A06C)), (_alongX(0, 0, 0, 24, h), const Color(0xFFE6BF88))]) {
      _washed(c, plain, p, see(col));
    }
    c.drawPath(_poly([roomAt(0, 0, h), roomAt(0, 24, h), roomAt(-0.6, 24, h), roomAt(-0.6, -0.6, h), roomAt(24, -0.6, h), roomAt(24, 0, h)]), fillP(see(const Color(0xFFF6E2B8))));
    // its points, like a row of brides along the edge
    for (var i = 0; i < 18; i++) {
      for (final q in [(double u, double z) => roomAt(-0.3, u, z), (double u, double z) => roomAt(u, -0.3, z)]) {
        final u = 0.5 + i * 1.15;
        c.drawPath(_poly([q(u, h), q(u + 0.72, h), q(u + 0.72, h + 0.3), q(u + 0.36, h + 0.85), q(u, h + 0.3)]), fillP(see(const Color(0xFFF1D9AE))));
      }
    }
    pigeonTower(c, plain, roomAt(1.7, 7.1) + const Offset(0, 4), 46, 96, at: see);
    // the washing line
    final a = roomAt(4.2, 0.9), b = roomAt(10.2, 0.9), up = const Offset(0, -56);
    for (final o in [a, b]) {
      c.drawLine(o, o + up, strokeP(see(_mudwood), 3));
    }
    c.drawPath(_swoop(a + up, [(Offset.lerp(a, b, 0.5)! + up + const Offset(0, 9), b + up)]), strokeP(see(_dark), 1.2));
    for (final (t, wide, l, col) in const [(0.1, 15.0, 30.0, _cream), (0.33, 13.0, 24.0, _teal), (0.55, 16.0, 30.0, Color(0xFFE8C27A))]) {
      final o = Offset.lerp(a, b, t)! + up + Offset(0, 4 + t * 3), e = Offset.lerp(a, b, t + wide / 102)! + up + Offset(0, 4 + t * 3);
      c.drawPath(_swoop(o, [(Offset.lerp(o, e, 0.5)! + const Offset(0, 2), e), (e + Offset(2, l / 2), e + Offset(0, l)), (Offset.lerp(o, e, 0.5)! + Offset(0, l + 3), o + Offset(0, l)), (o + Offset(-2, l / 2), o)], close: true), fillP(see(col)));
    }
    // a mattress on a mat, a lantern, and a few books
    c
      ..drawPath(_flat(2.9, 2.7, 9.3, 8.3), fillP(see(_straw)))
      ..drawPath(_flat(3.15, 2.95, 9.05, 8.05), strokeP(see(_kilim), 2));
    _box(c, 3.5, 3.4, 0, 8.4, 6.4, 0.5, see(const Color(0xFF5B7FA6)), top: see(const Color(0xFF8FB0C8)));
    for (var i = 0; i < 6; i++) {
      c.drawLine(roomAt(3.9 + i * 0.8, 3.4, 0.5), roomAt(3.9 + i * 0.8, 6.4, 0.5), strokeP(see(_cream), 1.6));
    }
    final l = roomAt(8.9, 7.4);
    _box(c, 3.6, 6.9, 0, 4.9, 7.9, 0.2, see(_red));
    _box(c, 3.7, 6.95, 0.2, 4.8, 7.8, 0.38, see(_teal));
    glow(plain, roomAt(6.2, 5.2, 1.4), 150, const Color(0xFFFFB45A), 0.95 * night);
    glow(plain, l + const Offset(0, -14), 70, const Color(0xFFFFC65A), 1.3 * night);
    _stormLamp(c, l + const Offset(0, -40), 0.95, on: night > 0.15);
    plain.restore();
  }

  @override
  bool shouldRepaint(RoofPainter old) => old.night != night || old.light.skyTop != light.skyTop || old.light.skyLow != light.skyLow;
}

/// A plain country wall with lamplight on it, for the family's faces. [low] is
/// where the painted band at its foot begins.
class FacesWallPainter extends CustomPainter {
  final double low, night;
  const FacesWallPainter({this.low = 9999, this.night = 0});
  @override
  void paint(Canvas plain, Size s) {
    final c = _pen(plain), all = Path()..addRect((Offset.zero & s).inflate(9));
    Color see(Color d) => Color.lerp(d, Color.alphaBlend(const Color(0x4D5A4A86), d), night)!;
    _washed(c, plain, all, see(const Color(0xFFE9C38E)), 0.75);
    _flecks(plain, all, 5, 150);
    for (var i = 0; i * 35.0 < s.width + 20; i++) {
      final x = 6 + i * 35.0;
      plain.drawPath(_poly([Offset(x - 12, 0), Offset(x + 12, 0), Offset(x, 20)]), Paint()..color = see(i.isEven ? _kilim : const Color(0xFFF6E2B8)));
    }
    if (low < s.height) {
      final band = Path()..addRect(Rect.fromLTRB(-9, low, s.width + 9, s.height + 9));
      _washed(c, plain, band, see(_wash), 0.7);
      plain.drawLine(Offset(-9, low), Offset(s.width + 9, low), strokeP(see(_kilim), 2.4));
    }
    glow(plain, Offset(s.width / 2, s.height * 0.3), s.width * 0.85, const Color(0xFFFFE6A8), 1.1);
  }

  @override
  bool shouldRepaint(FacesWallPainter old) => old.low != low || old.night != night;
}

/// Something to press that needs no reading: a brass round with a sign on it.
enum BigSign { play, stop, mic, yes, later, key, none }

class BigRoundPainter extends CustomPainter {
  final BigSign sign;
  final Color color;
  final double lit; // a ring of light around it, 0 to 1
  const BigRoundPainter(this.sign, {this.color = _teal, this.lit = 0});
  static const teal = _teal, red = _kilim, green = _green, sand = Color(0xFFB79A6A);

  @override
  void paint(Canvas plain, Size s) {
    final c = _pen(plain), m = s.center(Offset.zero), r = s.width / 2 - 4, k = r / 50;
    if (lit > 0) plain.drawCircle(m, r + 3 * lit, Paint()..color = const Color(0xFFFFE08A).withValues(alpha: 0.75 * lit)..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 + 5 * lit));
    plain.drawCircle(m + Offset(0, 4 * k), r, Paint()
      ..color = const Color(0x59352A20)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * k));
    c
      ..drawCircle(m, r, fillP(_brass))
      ..drawCircle(m, r * 0.84, fillP(_cream))
      ..drawCircle(m, r * 0.77, fillP(sign == BigSign.none ? const Color(0xFFFFF6E0) : color));
    if (sign == BigSign.none) return;
    plain.drawCircle(m, r * 0.76, Paint()..color = color.withValues(alpha: 0.5));
    const white = Color(0xFFFFFBF0);
    final fill = Paint()..color = white, pen = strokeP(white, 3.8 * k);
    Offset o(double x, double y) => m + Offset(x, y) * k;
    switch (sign) {
      case BigSign.play:
        plain.drawPath(_swoop(o(-11, -19), [(o(-12, -24), o(-7, -22)), (o(10, -11), o(21, -3)), (o(24, 0), o(21, 3)), (o(10, 12), o(-7, 22)), (o(-12, 24), o(-11, 19))], close: true), fill);
      case BigSign.stop:
        plain.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: m, width: 32 * k, height: 32 * k), Radius.circular(6 * k)), fill);
      case BigSign.mic:
        plain
          ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: o(0, -8), width: 17 * k, height: 32 * k), Radius.circular(8.5 * k)), fill)
          ..drawArc(Rect.fromCenter(center: o(0, -5), width: 32 * k, height: 34 * k), 0.15, math.pi - 0.3, false, pen)
          ..drawLine(o(0, 12), o(0, 21), pen)
          ..drawLine(o(-9, 22), o(9, 22), pen);
      case BigSign.yes:
        plain.drawPath(Path()..moveTo(o(-17, 2).dx, o(-17, 2).dy)..lineTo(o(-5, 14).dx, o(-5, 14).dy)..lineTo(o(19, -14).dx, o(19, -14).dy), strokeP(white, 8 * k));
      case BigSign.later: // a little bird's way back
        plain
          ..drawArc(Rect.fromCircle(center: o(0, 2), radius: 15 * k), -2.5, 4.3, false, strokeP(white, 5.5 * k))
          ..drawPath(_poly([o(-22, -9), o(-4, -12), o(-12, 5)]), fill);
      case BigSign.key:
        plain
          ..drawCircle(o(-10, 0), 9 * k, strokeP(white, 5 * k))
          ..drawLine(o(0, 0), o(22, 0), strokeP(white, 5 * k))
          ..drawLine(o(14, 0), o(14, 9), strokeP(white, 5 * k))
          ..drawLine(o(21, 0), o(21, 8), strokeP(white, 5 * k));
      case BigSign.none:
        break;
    }
  }

  @override
  bool shouldRepaint(BigRoundPainter old) => old.sign != sign || old.color != color || old.lit != lit;
}

/// A small lamp that stays on beside someone who has died.
class KeptLampPainter extends CustomPainter {
  const KeptLampPainter();
  @override
  void paint(Canvas plain, Size s) => _stormLamp(_pen(plain), Offset(s.width / 2, 0), s.height / 44, on: true);
  @override
  bool shouldRepaint(KeptLampPainter old) => false;
}

/// A page of the notebook with the branches of a family on it. The crowns are
/// two houses; a branch goes from a couple down to each of their children.
typedef Branch = ({Offset from, Offset to, double wide});

class TreePaperPainter extends CustomPainter {
  final List<(Rect, Color)> crowns;
  final List<Branch> branches;
  final bool dark;
  const TreePaperPainter({required this.crowns, required this.branches, this.dark = false});
  static const his = Color(0xFF3F8A82), hers = Color(0xFFC07A2A), ours = Color(0xFF9A6B46);

  @override
  void paint(Canvas plain, Size s) {
    final c = CrayonCanvas(plain, paper: dark ? const Color(0xFF2B2A33) : const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    plain.drawRect(Offset.zero & s, Paint()..color = dark ? const Color(0xFF2B2A33) : const Color(0xFFFFF9EA));
    for (var y = 96.0; y < s.height; y += 34) {
      plain.drawLine(Offset(0, y), Offset(s.width, y), Paint()
        ..color = dark ? const Color(0x1FBFCBE0) : const Color(0x2E7D9AC0)
        ..strokeWidth = 1);
    }
    for (final (i, (box, col)) in crowns.indexed) {
      // leaves heaped over the whole house, wide enough to hold everyone in it
      final r = math.Random(3 + i);
      var p = Path();
      const step = 62.0;
      for (var y = box.top + 30; y <= box.bottom - 24; y += step) {
        for (var x = box.left + 34; x <= box.right - 22; x += step) {
          p = Path.combine(PathOperation.union, p, Path()..addOval(Rect.fromCircle(center: Offset(x + r.nextDouble() * 14 - 7, y + r.nextDouble() * 12 - 6), radius: 50 + r.nextDouble() * 9)));
        }
      }
      plain.drawPath(p, Paint()..color = col.withValues(alpha: dark ? 0.2 : 0.4));
      plain
        ..save()
        ..clipPath(p);
      for (var n = 0; n < box.width * box.height / 900; n++) {
        final q = Offset(box.left - 14 + r.nextDouble() * (box.width + 28), box.top - 14 + r.nextDouble() * (box.height + 28)), t = -2.4 + r.nextDouble() * 1.8;
        final end = q + Offset(math.cos(t), math.sin(t)) * 9, nn = Offset(-math.sin(t), math.cos(t)) * 3.4, m = Offset.lerp(q, end, 0.45)!;
        plain.drawPath(_swoop(q, [(m + nn * 1.5, end), (m - nn * 1.5, q)], close: true), Paint()..color = _shade(col, 0.1).withValues(alpha: dark ? 0.25 : 0.42));
      }
      plain.restore();
    }
    for (final b in branches) {
      final m = Offset((b.from.dx + b.to.dx) / 2, (b.from.dy + b.to.dy) / 2), p = Path()
        ..moveTo(b.from.dx, b.from.dy)
        ..quadraticBezierTo(b.from.dx, m.dy, m.dx, m.dy)
        ..quadraticBezierTo(b.to.dx, m.dy, b.to.dx, b.to.dy);
      c.drawPath(p, strokeP(dark ? const Color(0xFFB98A63) : ours, b.wide));
    }
  }

  @override
  bool shouldRepaint(TreePaperPainter old) => old.dark != dark || old.branches != branches || old.crowns != crowns;
}
