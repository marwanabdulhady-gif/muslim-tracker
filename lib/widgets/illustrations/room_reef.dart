part of 'room.dart';

// The country house of Egypt, over the same room: every thing keeps its place,
// its size and what it opens, and only its drawing changes.

const _teal = Color(0xFF4F9A93), _straw = Color(0xFFDDB873), _kilim = Color(0xFFB4463A), _tile = Color(0xFFD9986A), _wash = Color(0xFF9CCABB), _mudwood = Color(0xFFC08A57);

/// The room's own edge, a hair past it so no seam shows against [RoomBeyond].
final _reefEdge = [roomAt(0, 10.06, -0.04), roomAt(0, 10.06, 8.05), roomAt(0, 0, 8.05), roomAt(10.06, 0, 8.05), roomAt(10.06, 0, -0.04), roomAt(10.06, 10.06)];

Path _arched(Offset Function(double u, double z) p, double a, double low, double b, double high) {
  final r = (b - a) / 2, spring = high - r * 1.05;
  return _poly([p(a, low), for (var i = 0; i <= 14; i++) p(a + r - math.cos(i / 14 * math.pi) * r, spring + math.sin(i / 14 * math.pi) * (high - spring)), p(b, low)]);
}

Path _swoop(Offset a, List<(Offset, Offset)> to, {bool close = false}) {
  final p = Path()..moveTo(a.dx, a.dy);
  for (final (c, e) in to) {
    p.quadraticBezierTo(c.dx, c.dy, e.dx, e.dy);
  }
  if (close) p.close();
  return p;
}

/// Bits of straw in the mud.
void _flecks(Canvas plain, Path on, int seed, int many) {
  final r = math.Random(seed), b = on.getBounds();
  plain.save();
  plain.clipPath(on);
  for (var i = 0; i < many; i++) {
    final o = Offset(b.left + r.nextDouble() * b.width, b.top + r.nextDouble() * b.height);
    plain.drawLine(o, o + Offset.fromDirection(r.nextDouble() * math.pi, 2.4 + r.nextDouble() * 2), Paint()
      ..color = const Color(0x55A06A34)
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round);
  }
  plain.restore();
}

/// A flower as it's printed on a country cover.
void countryRose(Canvas plain, Offset o, double r, Color petal) {
  for (var i = 0; i < 5; i++) {
    plain.drawCircle(o + Offset.fromDirection(i * 2 * math.pi / 5 - 1.2, r * 0.62), r * 0.52, Paint()..color = petal);
  }
  plain.drawCircle(o, r * 0.36, Paint()..color = _gold);
  for (final a in const [0.5, 2.7]) {
    plain.drawOval(Rect.fromCenter(center: o + Offset.fromDirection(a, r * 1.35), width: r * 0.95, height: r * 0.5), Paint()..color = const Color(0xFF5E8F58));
  }
}

void _frond(Canvas c, Offset o, double dir, double len, Color col) {
  final end = o + Offset(math.cos(dir) * len, math.sin(dir) * len + len * 0.42), mid = o + Offset(math.cos(dir) * len * 0.55, math.sin(dir) * len * 0.72 - len * 0.1);
  Offset q(double t) => o * ((1 - t) * (1 - t)) + mid * (2 * t * (1 - t)) + end * (t * t);
  final up = <Offset>[], down = <Offset>[];
  for (var i = 0; i <= 9; i++) {
    final t = i / 9, a = q(t), b = q(math.min(1, t + 0.02)), d = (b - a).distance == 0 ? const Offset(1, 0) : (b - a) / (b - a).distance, n = Offset(-d.dy, d.dx), w = math.sin(math.pi * (0.12 + t * 0.86)) * len * 0.15;
    up.add(a - n * w * (i.isEven ? 1 : 0.55));
    down.add(a + n * w * (i.isEven ? 1.1 : 0.6));
  }
  c
    ..drawPath(_poly([o, ...up, end, ...down.reversed]), fillP(col))
    ..drawPath(Path()..moveTo(o.dx, o.dy)..quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy), strokeP(_shade(col, 0.28), 1.1));
}

/// A palm standing at [foot]; [at] gives each colour the light it's seen in.
void countryPalm(Canvas c, Offset foot, double high, double k, {double lean = 6, double sway = 0, bool dates = false, Color Function(Color)? at}) {
  final see = at ?? (Color x) => x, top = foot + Offset(lean + sway, -high);
  Offset q(double t) => Offset(foot.dx + (lean + sway) * t * t, foot.dy - high * t);
  c.drawPath(_poly([for (var i = 0; i <= 8; i++) q(i / 8) + Offset(-(5.2 - i * 0.28) * k, 0), for (var i = 8; i >= 0; i--) q(i / 8) + Offset((5.2 - i * 0.28) * k, 0)]), fillP(see(const Color(0xFFA9764A))));
  for (var i = 1; i < high / (26 * k); i++) {
    final o = q(i * 26 * k / high);
    c.drawPath(_swoop(o + Offset(-4.4 * k, -1.5 * k), [(o + Offset(0, 2.5 * k), o + Offset(4.4 * k, -1.5 * k))]), strokeP(see(const Color(0xFF7A5233)), 1.1));
  }
  for (final (a, l, col) in const [(-2.75, 44.0, Color(0xFF4E8357)), (-0.4, 44.0, Color(0xFF4E8357)), (-3.3, 38.0, Color(0xFF6FA05C)), (0.16, 38.0, Color(0xFF6FA05C)), (-2.2, 42.0, Color(0xFF7FB068)), (-0.95, 42.0, Color(0xFF7FB068)), (-1.57, 36.0, Color(0xFF98C077))]) {
    _frond(c, top, a, l * k, see(col));
  }
  if (!dates) return;
  for (final s in const [-1.0, 1.0]) {
    c.drawPath(_swoop(top, [(top + Offset(s * 8 * k, 2 * k), top + Offset(s * 9 * k, 13 * k))]), strokeP(see(_gold), 1.6));
    for (var i = 0; i < 5; i++) {
      c.drawCircle(top + Offset(s * (7.5 + (i % 2) * 3.4) * k, (9 + i * 2.3) * k), 2 * k, fillP(see(const Color(0xFFC26A33))));
    }
  }
}

/// برج حمام: the pigeons' tower, [wide] at its foot.
void pigeonTower(Canvas c, Canvas plain, Offset foot, double wide, double high, {Color Function(Color)? at}) {
  final see = at ?? (Color x) => x;
  Offset p(double u, double v) => foot + Offset(u * wide, -v * high);
  c.drawPath(
      Path()
        ..moveTo(p(-0.5, 0).dx, p(-0.5, 0).dy)
        ..lineTo(p(-0.34, 0.68).dx, p(-0.34, 0.68).dy)
        ..quadraticBezierTo(p(-0.26, 0.96).dx, p(-0.26, 0.96).dy, p(0, 1).dx, p(0, 1).dy)
        ..quadraticBezierTo(p(0.26, 0.96).dx, p(0.26, 0.96).dy, p(0.34, 0.68).dx, p(0.34, 0.68).dy)
        ..lineTo(p(0.5, 0).dx, p(0.5, 0).dy)
        ..close(),
      fillP(see(const Color(0xFFE2B880))));
  for (var row = 0; row < 4; row++) {
    for (var i = -1; i <= 1; i++) {
      if (row == 3 && i != 0) continue;
      plain.drawCircle(p(i * (0.24 - row * 0.03), 0.3 + row * 0.17), math.max(1.0, wide * 0.05), Paint()..color = see(const Color(0xFF8A5B38)));
    }
  }
}

/// The walls and the floor as far as the eye goes, for [RoomBeyond] and the room.
void countryShell(Canvas plain, CrayonCanvas c, {bool country = true, Color? left, Color? right, Color? floor, Color wash = _wash}) {
  final own = roomColors(RoomLook.reef), colors = (left: left ?? own.left, right: right ?? own.right, boards: floor ?? own.boards);
  final l = _poly([roomAt(0, 0), roomAt(0, 17), roomAt(0, 17, 27), roomAt(0, 0, 27)]), r = _poly([roomAt(0, 0), roomAt(17, 0), roomAt(17, 0, 27), roomAt(0, 0, 27)]), f = _poly([roomAt(0, 0), roomAt(26, 0), roomAt(26, 26), roomAt(0, 26)]);
  for (final (p, col) in [(l, colors.left), (r, colors.right), (f, colors.boards)]) {
    c.drawPath(p, fillP(col));
    plain.drawPath(p, Paint()..color = col.withValues(alpha: 0.6));
  }
  if (country) {
    _flecks(plain, l, 3, 260);
    _flecks(plain, r, 5, 260);
  }
  for (final (x, y) in [if (country) ...const [(1, 3), (4, 1), (5, 6), (2, 6), (7, 4), (6, 2), (3, 5), (8, 7), (9, 3), (6, 9), (10, 6), (3, 9)]]) {
    plain.drawPath(_flat(x * 1.25, y * 1.25, (x + 1) * 1.25, (y + 1) * 1.25), Paint()..color = const Color(0x47BF7650));
  }
  final pen = strokeP(const Color(0x5E935334), 0.9);
  for (var v = 1.25; v < 26; v += 1.25) {
    c.drawLine(roomAt(0, v), roomAt(26, v), pen);
    if (country) c.drawLine(roomAt(v, 0), roomAt(v, 26), pen);
  }
  // limewash to the height of a hand, with a painted line over it
  const high = 2.05;
  for (final p in [_alongY(0, 0, 0, 17, high), _alongX(0, 0, 0, 17, high)]) {
    c.drawPath(p, fillP(wash));
    plain.drawPath(p, Paint()..color = wash.withValues(alpha: 0.5));
  }
  for (var i = 0; country && i < 27; i++) {
    final a = 0.15 + i * 0.625;
    for (final p in [(double u, double z) => roomAt(0, u, z), (double u, double z) => roomAt(u, 0, z)]) {
      plain.drawPath(_poly([p(a, high), p(a + 0.47, high), p(a + 0.235, high + 0.42)]), Paint()..color = i.isEven ? _kilim : const Color(0xFFD9923F));
    }
  }
  c
    ..drawLine(roomAt(0, 0, high), roomAt(0, 17, high), strokeP(country ? _shade(_kilim, 0.1) : _wood, 1.8))
    ..drawLine(roomAt(0, 0, high), roomAt(17, 0, high), strokeP(country ? _shade(_kilim, 0.1) : _wood, 1.8))
    ..drawLine(roomAt(0, 0, high), roomAt(0, 0, 26), strokeP(const Color(0x88805038), 1.1));
}

extension _Reef on RoomPainter {
  void _reefNiche(Canvas c, Canvas plain) {
    Offset p(double y, double z) => roomAt(0, y, z);
    final left = roomColors(RoomLook.reef).left;
    c
      ..drawPath(_arched(p, 5.35, 0.1, 9.05, 5.2), fillP(_mix(left, _kilim, 0.28)))
      ..drawPath(_arched(p, 5.65, 0.25, 8.75, 4.9), fillP(_cream));
    final hole = _arched(p, 6.05, 0.35, 8.35, 4.5);
    c.drawPath(hole, fillP(_shade(_teal, 0.28)));
    plain.save();
    plain.clipPath(hole);
    c.drawPath(hole.shift(const Offset(7, -4)), fillP(const Color(0xFFA9D2C6)));
    for (final (y, z) in const [(6.6, 1.3), (7.8, 1.3), (6.6, 2.5), (7.8, 2.5)]) {
      sparkle(c, roomAt(0, y - 0.15, z), 4.4, const Color(0xFF4F8F86));
    }
    // the same lamp hangs in it
    final lamp = roomAt(0, 7.0, 2.35);
    c
      ..drawLine(roomAt(0, 7.0, 4.4), lamp, strokeP(_dark, 1))
      ..drawPath(_poly([lamp + const Offset(-4, 0), lamp + const Offset(4, 0), lamp + const Offset(3, 5), lamp + const Offset(6, 10), lamp + const Offset(2.5, 16), lamp + const Offset(-2.5, 16), lamp + const Offset(-6, 10), lamp + const Offset(-3, 5)]), fillP(_gold));
    plain.restore();
    for (var i = 0; i < 9; i++) {
      final a = i / 8 * math.pi, y = 7.2 - math.cos(a) * 1.35, z = 3.15 + math.sin(a) * 1.55;
      plain.drawCircle(roomAt(0, y, z), 1.7, Paint()..color = i.isEven ? _kilim : _teal);
    }
  }

  /// Fields and a canal, a pigeon tower and a palm.
  void _reefFields(Canvas c, Canvas plain, double x0, double x1, double z0) {
    Color see(Color x) => _mix(_mix(x, light.skyLow, 0.12), const Color(0xFF27345F), light.stars * 0.55);
    if (garden == null) {
      c
        ..drawPath(_alongX(0, x0 - 0.2, z0 - 0.3, x1 + 0.3, 4.85), fillP(see(const Color(0xFF9CC46A))))
        ..drawPath(_alongX(0, x0 - 0.2, z0 - 0.3, x1 + 0.3, 4.15), fillP(see(const Color(0xFF7FB068))))
        ..drawPath(_poly([roomAt(x0 - 0.2, 0, 4.3), roomAt(x1 + 0.3, 0, 4.56), roomAt(x1 + 0.3, 0, 4.36), roomAt(x0 - 0.2, 0, 4.05)]), fillP(see(const Color(0xFF8CC6DC))));
    }
    final up = garden == null ? 0.0 : 0.45;
    pigeonTower(c, plain, roomAt(1.9, 0, 4.55 + up), 15, 27, at: see);
    countryPalm(c, roomAt(3.2, 0, 4.5 + up), 21, 0.36, lean: 1, at: see);
  }

  /// Blue shutters folded back against the wall, where the curtains hang.
  void _reefShutters(Canvas c, double x0, double x1, double z0, double z1) {
    void leaf(double a, double b) {
      Path bit(double u, double low, double v, double high) => _alongX(0.06, a + (b - a) * u, low, a + (b - a) * v, high);
      c.drawPath(bit(0, z0 - 0.15, 1, z1 + 0.15), fillP(_teal));
      for (final (lo, hi) in [(z0 + 0.12, z0 + 1.45), (z0 + 1.75, z1 - 0.12)]) {
        c.drawPath(bit(0.14, lo, 0.86, hi), fillP(_tint(_teal, 0.22)));
        for (var z = lo + 0.24; z < hi - 0.1; z += 0.27) {
          c.drawLine(roomAt(a + (b - a) * 0.22, 0.06, z), roomAt(a + (b - a) * 0.78, 0.06, z), strokeP(_shade(_teal, 0.25), 1.1));
        }
      }
      c.drawCircle(roomAt(a + (b - a) * (a < x0 ? 0.08 : 0.92), 0.06, 5.3), 1.3, fillP(_gold));
    }

    leaf(x0 - 1.0, x0 - 0.16);
    leaf(x1 + 0.16, x1 + 0.72);
    c.drawPath(_alongX(0.3, x0 - 0.45, z0 - 0.42, x1 + 0.45, z0 - 0.2), fillP(_wood));
  }

  /// A woven round mat of palm leaf, in rings.
  void _reefRound(Canvas c, Offset mid) {
    c
      ..drawOval(_disc(mid, 1.75), fillP(_straw))
      ..drawOval(_disc(mid, 1.5), fillP(_kilim))
      ..drawOval(_disc(mid, 1.28), fillP(_cream))
      ..drawOval(_disc(mid, 0.92), fillP(_straw))
      ..drawOval(_disc(mid, 0.5), fillP(_teal))
      ..drawOval(_disc(mid, 0.26), fillP(_cream));
    for (var i = 0; i < 20; i++) {
      final a = i * math.pi / 10, dir = Offset(math.cos(a) * 24, math.sin(a) * 12.3);
      c.drawLine(mid + dir * 1.53, mid + dir * 1.72, strokeP(const Color(0xFFA57C3C), 1));
      if (i.isEven) c.drawPath(_poly([mid + dir * 1.24, mid + Offset(math.cos(a + 0.16) * 24, math.sin(a + 0.16) * 12.3) * 1.0, mid + Offset(math.cos(a - 0.16) * 24, math.sin(a - 0.16) * 12.3) * 1.0]), fillP(i % 4 == 0 ? _kilim : _teal));
    }
  }

  /// A clay hearth with its embers, where the heater stands in winter.
  void _reefHearth(Canvas c, Canvas plain, Offset at) {
    glow(plain, at + const Offset(0, -12), 30, const Color(0xFFFF9A4A), 1.1);
    c
      ..drawPath(_swoop(at + const Offset(-10, 3), [(at + const Offset(-17, -6), at + const Offset(-15, -15)), (at + const Offset(0, -9), at + const Offset(15, -15)), (at + const Offset(17, -6), at + const Offset(10, 3)), (at + const Offset(0, 7), at + const Offset(-10, 3))], close: true), fillP(_clay))
      ..drawPath(_arched((u, z) => at + Offset(u, -z), -5, -3.5, 5, 5), fillP(const Color(0xFF6B3A28)))
      ..drawOval(Rect.fromCenter(center: at + const Offset(0, -15), width: 30, height: 12), fillP(_shade(_clay)))
      ..drawOval(Rect.fromCenter(center: at + const Offset(0, -15), width: 23, height: 8.4), fillP(const Color(0xFF4A3038)));
    for (final (x, y, col) in const [(-6.0, -15.0, Color(0xFFFF8A3C)), (0.0, -13.6, Color(0xFFFFB54A)), (6.0, -15.2, Color(0xFFFF8A3C)), (1.0, -17.0, Color(0xFFE8622E)), (-3.0, -17.0, Color(0xFFFFB54A))]) {
      c.drawOval(Rect.fromCenter(center: at + Offset(x, y), width: 6, height: 3.8), fillP(col));
    }
  }

  void _kerosene(Canvas c, Offset f) => c
    ..drawOval(Rect.fromCenter(center: f, width: 13, height: 6.5), fillP(const Color(0xFF9A6A2C)))
    ..drawPath(_poly([f + const Offset(-5, -2), f + const Offset(5, -2), f + const Offset(3, -9), f + const Offset(-3, -9)]), fillP(_gold))
    ..drawPath(_swoop(f + const Offset(-3, -9), [(f + const Offset(-8, -17), f + const Offset(-3, -25)), (f + const Offset(0, -27), f + const Offset(3, -25)), (f + const Offset(8, -17), f + const Offset(3, -9))], close: true), fillP(const Color(0xFFDDEBE6)))
    ..drawPath(_swoop(f + const Offset(0, -11), [(f + const Offset(-3, -15), f + const Offset(0, -19)), (f + const Offset(3, -15), f + const Offset(0, -11))], close: true), fillP(const Color(0xFFF2A84A)));

  /// A crocheted cloth falling over the counter's edge, in points.
  void _crochet(Canvas c, double x0, double x1, double y) {
    const n = 7;
    final w = (x1 - x0) / n;
    for (var i = 0; i < n; i++) {
      final a = x0 + i * w;
      c.drawPath(_poly([roomAt(a, y, 2.75), roomAt(a + w, y, 2.75), roomAt(a + w, y, 2.6), roomAt(a + w / 2, y, 2.2), roomAt(a, y, 2.6)]), fillP(_cream));
      (c as CrayonCanvas).plain.drawCircle(roomAt(a + w / 2, y, 2.55), 1.1, Paint()..color = const Color(0xFFD9B58C));
    }
  }

  /// A chair's back of palm ribs.
  void _palmBack(Canvas c, double x0, double x1, double y, double h) {
    for (final x in [x0 + 0.06, x1 - 0.06]) {
      c.drawLine(roomAt(x, y, h), roomAt(x, y, h + 1.5), strokeP(const Color(0xFFC79A54), 3));
    }
    for (final z in const [0.45, 0.82, 1.2, 1.5]) {
      c.drawLine(roomAt(x0, y, h + z), roomAt(x1, y, h + z), strokeP(const Color(0xFFD9B068), 2.6));
    }
  }

  /// The seat's flowered cover, with a fringe at its foot.
  void _flowers(Canvas c) {
    final plain = (c as CrayonCanvas).plain;
    for (final (x, y) in const [(8.2, 0.95), (8.95, 1.5), (9.55, 0.9), (8.15, 1.9), (9.55, 1.95)]) {
      countryRose(plain, roomAt(x, y, 0.9), 3, _cream);
    }
    for (final x in const [8.1, 8.85, 9.55]) {
      countryRose(plain, roomAt(x, 2.3, 0.5), 2.7, const Color(0xFFF3C9B4));
    }
    for (var i = 0; i < 9; i++) {
      final o = roomAt(7.82 + i * 0.25, 2.3, 0.04);
      c.drawLine(o, o + const Offset(0, 3), strokeP(_cream, 1.3));
    }
  }

  /// الطبلية, on the mat in the middle: beans, white cheese, ta'meya, bread and
  /// greens. The days that bring a table of their own have that one instead,
  /// and on a fast the food waits under its cloth.
  void _tabliya(Canvas c, Offset mid) {
    if (around.feast.ramadan || around.feast.sharing || around.season == SeasonalEvent.eidFitr) return;
    final o = mid + const Offset(0, -7), low = _shade(_mudwood, 0.28);
    for (final x in const [-20.0, 0.0, 20.0]) {
      c.drawLine(o + Offset(x * 0.8, 3 + (x == 0 ? 7 : 0)), o + Offset(x * 0.92, 10 + (x == 0 ? 4 : 0)), strokeP(low, 4));
    }
    c
      ..drawOval(Rect.fromCenter(center: o, width: 62, height: 26), fillP(low))
      ..drawOval(Rect.fromCenter(center: o + const Offset(0, -3), width: 62, height: 26), fillP(const Color(0xFFC9935D)));
    if (around.fasting) {
      final m = o + const Offset(0, -5);
      c.drawPath(_swoop(m + const Offset(-20, 4), [(m + const Offset(-15, -12), m + const Offset(0, -12)), (m + const Offset(15, -12), m + const Offset(20, 4)), (m + const Offset(0, 12), m + const Offset(-20, 4))], close: true), fillP(_cream));
      for (final d in const [Offset(-8, -1), Offset(2, -6), Offset(9, 1)]) {
        countryRose((c as CrayonCanvas).plain, m + d, 2.6, const Color(0xFFD2574E));
      }
      return;
    }
    void dish(Offset at, double w, Color rim, Color food) => c
      ..drawOval(Rect.fromCenter(center: o + at, width: w, height: w * 0.48), fillP(rim))
      ..drawOval(Rect.fromCenter(center: o + at + const Offset(0, -0.8), width: w * 0.7, height: w * 0.3), fillP(food));
    dish(const Offset(-13, -7), 20, _cream, const Color(0xFF9A5A32));
    dish(const Offset(9, -9.5), 17, const Color(0xFF5B8FB0), _cream);
    for (final (x, y) in const [(6.0, -11.0), (10.5, -11.4), (8.5, -9.0)]) {
      c.drawOval(Rect.fromCenter(center: o + Offset(x, y), width: 5, height: 3.6), fillP(Colors.white));
    }
    for (final (x, y) in const [(-2.0, 1.5), (4.0, 3.4)]) {
      c.drawOval(Rect.fromCenter(center: o + Offset(x, y), width: 15, height: 7), fillP(const Color(0xFFE6B978)));
    }
    for (final (x, y, col) in const [(18.0, -1.0, Color(0xFF5E9457)), (21.5, -3.5, Color(0xFF7FB96A)), (15.5, -3.0, Color(0xFF7FB96A))]) {
      c.drawOval(Rect.fromCenter(center: o + Offset(x, y), width: 8, height: 5), fillP(col));
    }
  }

  /// An old television at the back of the counter; of an evening it's on.
  void _television(Canvas c) {
    const x0 = 5.0, x1 = 6.2, y0 = 0.15, y1 = 0.8, z0 = 2.75, z1 = 4.1, body = Color(0xFF8A5638);
    final plain = (c as CrayonCanvas).plain, ant = roomAt(5.6, 0.45, z1), on = light.stars > 0.4;
    c
      ..drawLine(ant, ant + const Offset(-7, -12), strokeP(const Color(0xFF8D8A96), 1.3))
      ..drawLine(ant, ant + const Offset(8, -13), strokeP(const Color(0xFF8D8A96), 1.3));
    _box(c, x0, y0, z0 + 0.06, x1, y1, z1, body);
    c.drawOval(Rect.fromCenter(center: ant, width: 6, height: 3.4), fillP(_dark));
    final glass = _alongX(y1, x0 + 0.12, z0 + 0.25, x1 - 0.34, z1 - 0.14);
    Offset p(double x, double z) => roomAt(x, y1, z);
    c.drawPath(glass, fillP(on ? const Color(0xFF9BD0E2) : const Color(0xFF7E8F92)));
    plain
      ..save()
      ..clipPath(glass);
    if (on) {
      plain
        ..drawPath(_alongX(y1, 5.0, 2.8, 6.2, 3.32), Paint()..color = const Color(0xFF8ABB68))
        ..drawCircle(p(5.66, 3.7), 2.6, Paint()..color = const Color(0xFFFFD04A))
        ..drawPath(_poly([p(5.22, 3.5), p(5.5, 3.56), p(5.34, 3.84)]), Paint()..color = Colors.white)
        ..drawPath(_poly([p(5.16, 3.48), p(5.58, 3.58), p(5.36, 3.38)]), Paint()..color = Colors.white);
    } else {
      plain.drawLine(p(5.22, 3.55), p(5.46, 3.78), strokeP(Colors.white.withValues(alpha: 0.7), 2.2));
    }
    plain.restore();
    for (final z in const [0.34, 0.66]) {
      c.drawCircle(p(x1 - 0.17, z1 - z), 1.5, fillP(_gold));
    }
    for (final z in const [0.38, 0.54]) {
      plain.drawLine(p(x1 - 0.27, z0 + z), p(x1 - 0.07, z0 + z), strokeP(_shade(body, 0.4), 1));
    }
  }

  /// The wireless, on top of the bookcase, its dial lit of an evening.
  void _wireless(Canvas c) {
    const x0 = 0.1, x1 = 1.17, y0 = 3.75, y1 = 4.4, z0 = 4.9, z1 = 5.8;
    final plain = (c as CrayonCanvas).plain;
    _box(c, x0, y0, z0, x1, y1, z1, const Color(0xFFB87848));
    c
      ..drawPath(_alongX(y1, x0 + 0.09, z0 + 0.38, x1 - 0.09, z1 - 0.1), fillP(const Color(0xFFEBD3A0)))
      ..drawPath(_alongX(y1, x0 + 0.26, z0 + 0.1, x1 - 0.26, z0 + 0.29), fillP(light.stars > 0.4 ? const Color(0xFFFFE27A) : const Color(0xFF6E5A48)));
    for (final x in const [x0 + 0.13, x1 - 0.13]) {
      c.drawCircle(roomAt(x, y1, z0 + 0.19), 1.4, fillP(_gold));
    }
    for (var i = 1; i < 5; i++) {
      final x = x0 + 0.08 + i * 0.18;
      plain.drawLine(roomAt(x, y1, z0 + 0.43), roomAt(x, y1, z1 - 0.15), strokeP(const Color(0xFFC79F62), 0.9));
    }
  }

  /// A picture of the Nile, in the place a drawing of the user's own takes.
  void _nile(Canvas c) {
    const a = 5.2, b = 7.35, low = 5.0, high = 6.55;
    final plain = (c as CrayonCanvas).plain;
    for (final u in const [a + 0.3, b - 0.3]) {
      c.drawLine(roomAt(u, 0, high), roomAt((a + b) / 2, 0, high + 0.5), strokeP(_dark, 1));
    }
    c.drawPath(_alongX(0, a, low, b, high), fillP(_dark));
    final sky = _alongX(0, a + 0.13, low + 0.13, b - 0.13, high - 0.13);
    c.drawPath(sky, fillP(const Color(0xFFF3CF8A)));
    plain
      ..save()
      ..clipPath(sky)
      ..drawCircle(roomAt(a + 0.62, 0, high - 0.5), 3.8, Paint()..color = const Color(0xFFE2743C));
    c
      ..drawPath(_alongX(0, a, low, b, low + 0.66), fillP(const Color(0xFF6FA085)))
      ..drawPath(_alongX(0, a, low, b, low + 0.38), fillP(const Color(0xFF5E93B0)));
    countryPalm(c, roomAt(b - 0.6, 0, low + 0.5), 12, 0.25, lean: 1);
    countryPalm(c, roomAt(b - 0.95, 0, low + 0.5), 8, 0.2, lean: -1);
    final o = roomAt(a + 0.9, 0, low + 0.34);
    c
      ..drawPath(_poly([o + const Offset(0, -11), o + const Offset(6, -1), o + const Offset(0, -2)]), fillP(_cream))
      ..drawLine(o + const Offset(-5, -2), o + const Offset(6, 2), strokeP(_dark, 2));
    plain.restore();
  }

  /// Two glasses of tea beside the pot.
  void _tea(Canvas c, Offset g) => c
    ..drawPath(_poly([g + const Offset(-3.3, -9), g + const Offset(3.3, -9), g + const Offset(2.5, 0), g + const Offset(-2.5, 0)]), fillP(const Color(0xFFF2EFE4)))
    ..drawPath(_poly([g + const Offset(-3, -6.4), g + const Offset(3, -6.4), g + const Offset(2.4, -0.4), g + const Offset(-2.4, -0.4)]), fillP(const Color(0xFFB4532E)));

  /// The settee's wooden back and its cushions along the wall.
  void _setteeBack(Canvas c) {
    const h = 0.9;
    _box(c, 7.72, 0.04, h, 9.97, 0.16, 2.35, _mudwood);
    for (var i = 0; i < 3; i++) {
      final x = 7.78 + i * 0.73, a = roomAt(x, 0.5, h), b = roomAt(x + 0.68, 0.5, h), d = roomAt(x + 0.66, 0.3, h + 1.12), e = roomAt(x + 0.02, 0.3, h + 1.12);
      c.drawPath(_swoop(a, [(Offset.lerp(a, b, 0.5)! + const Offset(0, 2), b), (Offset.lerp(b, d, 0.5)! + const Offset(2.4, 0), d), (Offset.lerp(d, e, 0.5)! + const Offset(0, -2), e), (Offset.lerp(e, a, 0.5)! + const Offset(-2.4, 0), a)], close: true), fillP(i == 1 ? _leaf : _cream));
      countryRose((c as CrayonCanvas).plain, Offset.lerp(a, d, 0.5)!, 3.1, i == 1 ? _cream : const Color(0xFFD2574E));
    }
  }
}

/// A clay jar with a neck and a lid: the زير on its stand, or a قلة.
void countryJar(Canvas c, Offset foot, double k, Color col, {bool stand = false}) {
  Offset p(double x, double y) => foot + Offset(x, y) * k;
  if (stand) {
    for (final x in const [-9.0, 9.0]) {
      c.drawLine(p(x, 0), p(x * 0.8, -12), strokeP(_dark, 2.6 * k));
    }
    c.drawLine(p(-9.5, -9), p(9.5, -9), strokeP(_dark, 2.6 * k));
  }
  final u = stand ? -8.0 : 0.0;
  c
    ..drawPath(
        Path()
          ..moveTo(p(-4, u).dx, p(-4, u).dy)
          ..cubicTo(p(-15, u - 9).dx, p(-15, u - 9).dy, p(-13, u - 24).dx, p(-13, u - 24).dy, p(-5.5, u - 30).dx, p(-5.5, u - 30).dy)
          ..lineTo(p(-7, u - 34).dx, p(-7, u - 34).dy)
          ..lineTo(p(7, u - 34).dx, p(7, u - 34).dy)
          ..lineTo(p(5.5, u - 30).dx, p(5.5, u - 30).dy)
          ..cubicTo(p(13, u - 24).dx, p(13, u - 24).dy, p(15, u - 9).dx, p(15, u - 9).dy, p(4, u).dx, p(4, u).dy)
          ..close(),
        fillP(col))
    ..drawPath(_swoop(p(-11, u - 19), [(p(0, u - 15), p(11, u - 19))]), strokeP(_shade(col, 0.3), 1.2))
    ..drawOval(Rect.fromCenter(center: p(0, u - 35), width: 17 * k, height: 5.5 * k), fillP(_shade(_wood, 0.1)))
    ..drawCircle(p(0, u - 38), 1.9 * k, fillP(_dark));
}

/// The water jars, on the bare floor at the front.
class CountryJars extends CustomPainter {
  final double night;
  const CountryJars(this.night);
  static const place = Rect.fromLTWH(84, 276, 64, 70);

  @override
  void paint(Canvas plain, Size size) {
    Color see(Color x) => _mix(x, _shade(_mix(x, const Color(0xFF6C68A8), 0.35), 0.12), night);
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    const at = Offset(26, 59);
    plain.drawOval(Rect.fromCenter(center: at + const Offset(6, 1), width: 50, height: 12), Paint()..color = const Color(0x33401E10));
    countryJar(c, at, 1.0, see(const Color(0xFFE3B083)), stand: true);
    countryJar(c, at + const Offset(20, 4), 0.56, see(const Color(0xFFF0C79B)));
  }

  @override
  bool shouldRepaint(CountryJars old) => old.night != night;
}
