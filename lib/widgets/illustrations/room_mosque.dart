part of 'room.dart';

// The mosque the circle sits in: an open arcade on the courtyard at the left,
// the wall of the qibla at the right, and a carpet in rows across the floor.

enum MosqueArch { round, pointed, horseshoe }

/// A mosque to sit in, drawn after the real one: its arches, its stone, its
/// carpet, and what's seen over its courtyard.
enum Mosque {
  azhar(MosqueArch.pointed, left: Color(0xFFE3C79A), right: Color(0xFFF0DDB6), stone: Color(0xFFF6E9CC), stripe: Color(0xFFC98D66), dado: Color(0xFFCDB48C), carpet: Color(0xFFAF4B41), weave: Color(0xFFE8C47C), column: Color(0xFFEFE6D4), wood: Color(0xFF8C5A38)),
  nabawi(MosqueArch.round, left: Color(0xFFE9DEC8), right: Color(0xFFF5EEDF), stone: Color(0xFFFBF6EA), stripe: Color(0xFF8F8A85), dado: Color(0xFFD5C5A3), carpet: Color(0xFF93404A), weave: Color(0xFFE3BE72), column: Color(0xFFF8F3E8), wood: Color(0xFFB58A45)),
  qarawiyyin(MosqueArch.horseshoe, left: Color(0xFFEDE6D6), right: Color(0xFFF8F3E6), stone: Color(0xFFFFFBF0), stripe: Color(0xFFE9DDC4), dado: Color(0xFF3F8A78), carpet: Color(0xFFD2AC66), weave: Color(0xFFA3603C), column: Color(0xFFFBF6EA), wood: Color(0xFF8A5634)),
  ahmad(MosqueArch.pointed, left: Color(0xFFD3DEDF), right: Color(0xFFE9EEE8), stone: Color(0xFFF8F1E2), stripe: Color(0xFFC0655A), dado: Color(0xFF4C7FA8), carpet: Color(0xFFB44E48), weave: Color(0xFFEBCB8A), column: Color(0xFFEDE8DC), wood: Color(0xFFA77B4E));

  final MosqueArch arch;
  final Color left, right, stone, stripe, dado, carpet, weave, column, wood;
  const Mosque(this.arch, {required this.left, required this.right, required this.stone, required this.stripe, required this.dado, required this.carpet, required this.weave, required this.column, required this.wood});

  Color get niche => switch (this) { azhar => const Color(0xFF7C9F96), nabawi => const Color(0xFF6B9A7E), _ => dado };
}

class MosquePainter extends CustomPainter {
  final Mosque mosque;
  final double night;
  final Rect view; // the part of the hall in sight, in the room's measure
  const MosquePainter({required this.mosque, required this.night, required this.view});

  static const _k = -1.4; // the two walls stand here
  static const _bays = [-0.75, 2.15, 5.05, 7.95];
  Offset _l(double y, double z) => roomAt(_k, y, z);
  Offset _r(double x, double z) => roomAt(x, _k, z);

  /// The curve of an arch over an opening from [a] to [b], springing at [z].
  List<(double, double)> _curve(double a, double b, double z, {double out = 0}) {
    final r = (b - a) / 2, m = (a + b) / 2;
    const n = 18;
    switch (mosque.arch) {
      case MosqueArch.round:
        return [for (var i = 0; i <= n; i++) (m - math.cos(i / n * math.pi) * (r + out), z + math.sin(i / n * math.pi) * (r + out))];
      case MosqueArch.pointed:
        final big = r * 1.36, c = big - r, top = math.acos(c / big);
        return [
          for (var i = 0; i <= n ~/ 2; i++) (m + c - math.cos(i / (n / 2) * top) * (big + out), z + math.sin(i / (n / 2) * top) * (big + out)),
          for (var i = n ~/ 2 - (out > 0 ? 1 : 1); i >= 0; i--) (m - c + math.cos(i / (n / 2) * top) * (big + out), z + math.sin(i / (n / 2) * top) * (big + out)),
        ];
      case MosqueArch.horseshoe:
        const low = 0.5;
        final big = r / math.cos(low), up = z + big * math.sin(low);
        return [for (var i = 0; i <= n; i++) () {
          final t = math.pi + low - i / n * (math.pi + 2 * low);
          return (m + math.cos(t) * (big + out), up + math.sin(t) * (big + out));
        }()];
    }
  }

  Path _hole(Offset Function(double, double) p, double a, double b, double spring, {double low = 0}) => _poly([p(a, low), for (final (u, z) in _curve(a, b, spring)) p(u, z), p(b, low)]);

  /// The stones of an arch, one light and one dark.
  void _stones(CrayonCanvas c, Offset Function(double, double) p, double a, double b, double spring, double deep) {
    final inside = _curve(a, b, spring), outside = _curve(a, b, spring, out: deep), n = inside.length - 1;
    for (var i = 0; i < n; i++) {
      c.drawPath(_poly([p(inside[i].$1, inside[i].$2), p(inside[i + 1].$1, inside[i + 1].$2), p(outside[i + 1].$1, outside[i + 1].$2), p(outside[i].$1, outside[i].$2)]), fillP(i.isEven ? mosque.stone : mosque.stripe));
    }
  }

  void _column(CrayonCanvas c, Offset foot, double high, double wide, {Color? color}) {
    final col = color ?? mosque.column;
    Offset p(double x, double y) => foot + Offset(x * wide, -y);
    c
      ..drawPath(_poly([p(-0.95, 0), p(0, 4), p(0.95, 0), p(0.95, 5), p(-0.95, 5)]), fillP(_shade(mosque.stone, 0.12)))
      ..drawPath(_poly([p(-0.5, 4), p(0.5, 4), p(0.44, high - 11), p(-0.44, high - 11)]), fillP(col))
      ..drawLine(p(0.22, 7), p(0.2, high - 13), strokeP(_shade(col, 0.16), 1.5));
    c
      ..drawPath(_swoop(p(-0.45, high - 11), [(p(-0.5, high - 5), p(-0.95, high - 2)), (p(0, high - 1), p(0.95, high - 2)), (p(0.5, high - 5), p(0.45, high - 11))], close: true), fillP(mosque == Mosque.nabawi ? _brass : _tint(_gold, 0.35)))
      ..drawPath(_poly([p(-1.05, high - 2.6), p(1.05, high - 2.6), p(1.05, high + 1), p(-1.05, high + 1)]), fillP(mosque.stone));
  }

  @override
  void paint(Canvas plain, Size size) {
    plain
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(-view.left, -view.top)
      ..saveLayer(view, Paint());
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    void plane(Path p, Color col) {
      c.drawPath(p, fillP(col));
      plain.drawPath(p, Paint()..color = col.withValues(alpha: 0.62));
    }

    plane(_poly([_l(_k, 0), _l(10, 0), _l(10, 20), _l(_k, 20)]), mosque.left);
    plane(_poly([_r(_k, 0), _r(10, 0), _r(10, 20), _r(_k, 20)]), mosque.right);
    _carpet(plain, c, plane);
    _arcade(plain, c);
    _high(plain, c);
    _qibla(plain, c, plane);
    c.drawLine(roomAt(_k, _k), roomAt(_k, _k, 20), strokeP(const Color(0x88805038), 1.1));
    _minbar(plain, c);
    if (night > 0.02) {
      plain.drawRect(view, Paint()
        ..blendMode = BlendMode.multiply
        ..color = _mix(Colors.white, const Color(0xFFA9A7CF), night));
    }
    _ring(plain, c);
    plain
      ..restore()
      ..restore();
  }

  void _carpet(Canvas plain, CrayonCanvas c, void Function(Path, Color) plane) {
    plane(_flat(_k, _k, 27, 27), _tint(mosque.stone, 0.1));
    plane(_flat(_k + 0.75, _k + 0.5, 27, 27), mosque.carpet);
    final thread = mosque.weave.withValues(alpha: 0.36), soft = mosque.weave.withValues(alpha: 0.24);
    const row = 2.1, wide = 1.55;
    for (var i = 0; i < 13; i++) {
      final y = _k + 0.5 + i * row;
      plain.drawPath(_flat(_k + 0.75, y + row - 0.14, 27, y + row), Paint()..color = _mix(mosque.carpet, mosque.weave, 0.42));
      for (var j = 0; j < 17; j++) {
        final x = _k + 0.75 + j * wide, at = roomAt(x + wide / 2, y + row / 2);
        if (!view.inflate(30).contains(at)) continue;
        // a place to stand, its arch towards the qibla
        final a = x + 0.24, b = x + wide - 0.24, r = (b - a) / 2;
        c.drawPath(
            Path()..addPolygon([roomAt(a, y + row - 0.4), for (var t = 0; t <= 8; t++) roomAt(a + r - math.cos(t / 8 * math.pi) * r, y + 0.95 - math.sin(t / 8 * math.pi) * 0.5 - (t == 4 ? 0.16 : 0)), roomAt(b, y + row - 0.4)], false),
            strokeP(j.isEven ? thread : soft, 1));
        plain.drawPath(_poly([roomAt(x + wide / 2, y + 0.95), roomAt(x + wide / 2 + 0.14, y + 1.15), roomAt(x + wide / 2, y + 1.35), roomAt(x + wide / 2 - 0.14, y + 1.15)]), Paint()..color = thread);
      }
    }
    // the day lying across it from the courtyard
    if (night < 0.5) {
      for (var i = 0; i + 1 < _bays.length; i++) {
        final a = _bays[i] + 0.35, b = _bays[i + 1] - 0.35;
        final on = _poly([roomAt(_k, a), roomAt(_k, b), roomAt(_k + 4.6, b + 1.5), for (var t = 1; t < 8; t++) roomAt(_k + 4.6 + math.sin(t / 8 * math.pi) * 1.5, b + 1.5 - t / 8 * (b - a)), roomAt(_k + 4.6, a + 1.5)]);
        plain.drawPath(on, Paint()
          ..color = const Color(0xFFFFEDB8).withValues(alpha: 0.34 * (1 - night * 2))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6));
      }
    }
  }

  void _arcade(Canvas plain, CrayonCanvas c) {
    const spring = 3.75;
    for (var i = 0; i + 1 < _bays.length; i++) {
      final a = _bays[i] + 0.33, b = _bays[i + 1] - 0.33;
      c.drawPath(_poly([for (final (u, z) in _curve(a, b, spring, out: 0.72)) _l(u, z)]), fillP(_shade(mosque.left, 0.06)));
      final hole = _hole(_l, a, b, spring);
      c.drawPath(hole, fillP(_mix(const Color(0xFFBFE0E6), const Color(0xFF2A3763), night)));
      plain
        ..save()
        ..clipPath(hole);
      _court(plain, c, i, a, b);
      plain.restore();
      _stones(c, _l, a, b, spring, 0.5);
    }
    for (final y in _bays) {
      _column(c, roomAt(_k + 0.18, y), spring * 17 + 2, 8.4);
    }
    // beams of wood from column to column
    if (mosque == Mosque.azhar) {
      for (var i = 0; i + 1 < _bays.length; i++) {
        c.drawLine(_l(_bays[i] + 0.3, spring + 0.1), _l(_bays[i + 1] - 0.3, spring + 0.1), strokeP(mosque.wood, 2.4));
      }
    }
  }

  /// What's seen through the arches: the courtyard, and over it what the
  /// mosque is known by.
  void _court(Canvas plain, CrayonCanvas c, int bay, double a, double b) {
    Color see(Color x) => _mix(x, _shade(_mix(x, const Color(0xFF4A5490), 0.55), 0.3), night);
    final m = (a + b) / 2;
    c.drawPath(_poly([_l(a, 0), _l(b, 0), _l(b, 1.1), _l(a, 1.1)]), fillP(see(_tint(mosque.stone, 0.05))));
    for (var u = a; u < b; u += 0.6) {
      plain.drawLine(_l(u, 0), _l(u + 0.25, 0.95), strokeP(see(_shade(mosque.stone, 0.2)).withValues(alpha: 0.6), 0.8));
    }
    Offset at(double u, double z) => _l(u, z);
    void dome(Offset o, double w, Color col) {
      c
        ..drawPath(_poly([o + Offset(-w * 0.5, 0), o + Offset(w * 0.5, 0), o + Offset(w * 0.5, -w * 0.28), o + Offset(-w * 0.5, -w * 0.28)]), fillP(see(mosque.stone)))
        ..drawPath(_swoop(o + Offset(-w * 0.5, -w * 0.26), [(o + Offset(-w * 0.62, -w * 0.78), o + Offset(0, -w * 1.02)), (o + Offset(w * 0.62, -w * 0.78), o + Offset(w * 0.5, -w * 0.26))], close: true), fillP(see(col)))
        ..drawLine(o + Offset(0, -w * 1.0), o + Offset(0, -w * 1.24), strokeP(see(_brass), 1.6))
        ..drawCircle(o + Offset(0, -w * 1.26), 1.3, fillP(see(_brass)));
    }

    void minaret(Offset o, double high, double w, {bool two = false, bool pencil = false, bool square = false}) {
      Offset p(double x, double y) => o + Offset(x * w, -y * high);
      final stone = see(_mix(mosque.stone, mosque.left, 0.5));
      if (square) {
        c
          ..drawPath(_poly([p(-0.7, 0), p(0.7, 0), p(0.7, 0.72), p(-0.7, 0.72)]), fillP(stone))
          ..drawPath(_poly([p(-0.4, 0.72), p(0.4, 0.72), p(0.4, 0.9), p(-0.4, 0.9)]), fillP(stone))
          ..drawPath(_poly([p(-0.7, 0.64), p(0.7, 0.64), p(0.7, 0.7), p(-0.7, 0.7)]), fillP(see(mosque.dado)))
          ..drawPath(_poly([p(-0.25, 0.42), p(0.25, 0.42), p(0.25, 0.56), p(0, 0.6), p(-0.25, 0.56)]), fillP(see(_dark)));
        dome(p(0, 0.88), w * 0.7, mosque.stone);
        return;
      }
      c
        ..drawPath(_poly([p(-0.5, 0), p(0.5, 0), p(0.45, 0.5), p(-0.45, 0.5)]), fillP(stone))
        ..drawPath(_poly([p(-0.7, 0.5), p(0.7, 0.5), p(0.55, 0.45), p(-0.55, 0.45)]), fillP(see(mosque.stripe)))
        ..drawPath(_poly([p(-0.36, 0.5), p(0.36, 0.5), p(0.32, 0.76), p(-0.32, 0.76)]), fillP(stone))
        ..drawPath(_poly([p(-0.55, 0.76), p(0.55, 0.76), p(0.4, 0.72), p(-0.4, 0.72)]), fillP(see(mosque.stripe)));
      if (pencil) {
        c.drawPath(_poly([p(-0.34, 0.76), p(0.34, 0.76), p(0, 1.05)]), fillP(see(const Color(0xFF6E8796))));
      } else if (two) {
        for (final s in const [-0.3, 0.3]) {
          c
            ..drawLine(p(s, 0.76), p(s, 0.86), strokeP(stone, 2.6))
            ..drawOval(Rect.fromCenter(center: p(s, 0.9), width: w * 0.42, height: w * 0.62), fillP(stone));
        }
      } else {
        c
          ..drawPath(_poly([p(-0.22, 0.76), p(0.22, 0.76), p(0.2, 0.9), p(-0.2, 0.9)]), fillP(stone))
          ..drawOval(Rect.fromCenter(center: p(0, 0.95), width: w * 0.5, height: w * 0.66), fillP(stone));
      }
    }

    switch (mosque) {
      case Mosque.azhar:
        if (bay == 1) {
          minaret(at(m - 0.1, 1.7), 62, 15, two: true);
        } else {
          dome(at(m, 1.8), 27, const Color(0xFFD9BE93));
        }
      case Mosque.nabawi:
        if (bay == 1) {
          dome(at(m, 1.8), 34, const Color(0xFF4E9468));
        } else {
          minaret(at(m + (bay == 0 ? 0.1 : -0.3), 1.7), 66, 13);
        }
      case Mosque.qarawiyyin:
        if (bay == 1) {
          minaret(at(m, 1.7), 62, 17, square: true);
        } else {
          c.drawPath(_poly([at(m - 0.9, 1.9), at(m + 0.9, 1.9), at(m, 3.1)]), fillP(see(const Color(0xFF3F8A68))));
        }
      case Mosque.ahmad:
        if (bay == 1) {
          dome(at(m - 0.45, 1.7), 24, const Color(0xFF8FA6B1));
          dome(at(m + 0.1, 1.8), 34, const Color(0xFF8FA6B1));
        } else {
          minaret(at(m, 1.7), 70, 10, pencil: true);
        }
    }
    // the far side of the courtyard, with arches of its own
    c.drawPath(_poly([_l(a, 0.95), _l(b, 0.95), _l(b, 1.95), _l(a, 1.95)]), fillP(see(_mix(mosque.left, mosque.stone, 0.4))));
    for (var u = a + 0.08; u < b; u += 0.56) {
      final h = [for (var t = 0; t <= 8; t++) _l(u + 0.2 - math.cos(t / 8 * math.pi) * 0.2, 1.5 + math.sin(t / 8 * math.pi) * 0.26)];
      c.drawPath(_poly([_l(u, 0.97), ...h, _l(u + 0.4, 0.97)]), fillP(see(_shade(mosque.left, 0.34))));
    }
    c.drawLine(_l(a, 2.0), _l(b, 2.0), strokeP(see(mosque == Mosque.qarawiyyin ? const Color(0xFF3F8A68) : mosque.stripe), 2));
    if (night > 0.4) {
      for (final (u, z) in const [(-0.6, 4.6), (0.5, 5.0), (0.1, 4.2)]) {
        sparkle(plain, _l(m + u, z), 2.4, const Color(0xFFFFF1C4));
      }
    }
  }

  /// A carved band along both walls, and small windows of coloured glass.
  void _high(Canvas plain, CrayonCanvas c) {
    const lo = 7.05, hi = 7.85;
    for (final (p, from) in [(_l, _k), (_r, _k)]) {
      c.drawPath(_poly([p(from, lo), p(10, lo), p(10, hi), p(from, hi)]), fillP(_mix(mosque.stone, mosque.dado, 0.3)));
      for (var u = from + 0.35; u < 9.5; u += 0.7) {
        const z = (lo + hi) / 2;
        plain
          ..drawPath(_poly([p(u - 0.27, z), p(u, z + 0.29), p(u + 0.27, z), p(u, z - 0.29)]), Paint()..color = mosque.dado)
          ..drawPath(_poly([p(u - 0.11, z), p(u, z + 0.12), p(u + 0.11, z), p(u, z - 0.12)]), Paint()..color = mosque.stone);
      }
      c
        ..drawLine(p(from, lo), p(10, lo), strokeP(_shade(mosque.dado, 0.15), 1.4))
        ..drawLine(p(from, hi), p(10, hi), strokeP(_shade(mosque.dado, 0.15), 1.4));
      for (final u in const [0.7, 3.6, 6.5]) {
        final glass = _arched(p, u - 0.5, 8.9, u + 0.5, 10.9);
        c
          ..drawPath(_arched(p, u - 0.68, 8.7, u + 0.68, 11.15), fillP(mosque.stone))
          ..drawPath(glass, fillP(_mix(const Color(0xFFF1D489), const Color(0xFF48538A), night * 0.8)));
        plain
          ..save()
          ..clipPath(glass);
        for (final (i, (dx, z)) in const [(-0.24, 9.3), (0.24, 9.3), (0.0, 9.75), (-0.24, 10.2), (0.24, 10.2), (0.0, 10.6)].indexed) {
          plain.drawPath(_poly([p(u + dx - 0.19, z), p(u + dx, z + 0.22), p(u + dx + 0.19, z), p(u + dx, z - 0.22)]), Paint()..color = _mix(const [Color(0xFFC9604F), Color(0xFF4F8F86), Color(0xFF4C7FA8)][i % 3], const Color(0xFF2D3560), night * 0.5));
        }
        plain.restore();
      }
    }
  }

  void _qibla(Canvas plain, CrayonCanvas c, void Function(Path, Color) plane) {
    // the wall's lower part, in marble or tiles
    const top = 1.9;
    plane(_poly([_r(_k, 0), _r(10, 0), _r(10, top), _r(_k, top)]), mosque.dado);
    for (var u = _k + 0.5, i = 0; u < 9.6; u += 1, i++) {
      if (mosque == Mosque.qarawiyyin || mosque == Mosque.ahmad) {
        for (final z in const [0.5, 1.35]) {
          final o = (u, z);
          plain.drawPath(_poly([for (var t = 0; t < 16; t++) _r(o.$1 + math.cos(t * math.pi / 8) * (t.isEven ? 0.38 : 0.22), o.$2 + math.sin(t * math.pi / 8) * (t.isEven ? 0.38 : 0.22))]), Paint()..color = _mix(mosque.stone, mosque.dado, 0.15));
          plain.drawCircle(_r(o.$1, o.$2), 2, Paint()..color = i.isEven ? const Color(0xFFD9923F) : const Color(0xFF2F5F87));
        }
      } else {
        c.drawPath(_poly([_r(u - 0.4, 0.22), _r(u + 0.4, 0.22), _r(u + 0.4, top - 0.25), _r(u - 0.4, top - 0.25)]), fillP(_tint(mosque.dado, i.isEven ? 0.38 : 0.2)));
      }
    }
    c.drawLine(_r(_k, top), _r(10, top), strokeP(_shade(mosque.dado, 0.25), 1.8));
    // the mihrab
    const a = 0.0, b = 1.95, spring = 3.5, fa = -0.72, fb = 2.67, ft = 6.5;
    plane(_poly([_r(fa, 0), _r(fb, 0), _r(fb, ft), _r(fa, ft)]), _mix(mosque.stone, mosque.right, 0.2));
    c
      ..drawPath(_poly([_r(fa + 0.16, 0), _r(fb - 0.16, 0), _r(fb - 0.16, ft - 0.16), _r(fa + 0.16, ft - 0.16)]), strokeP(mosque.dado, 2))
      ..drawPath(_poly([_r(fa, 0), _r(fb, 0), _r(fb, ft), _r(fa, ft)]), strokeP(_shade(mosque.stone, 0.4), 1.4));
    _stones(c, _r, a, b, spring, 0.5);
    final hole = _hole(_r, a, b, spring);
    c.drawPath(hole, fillP(_shade(_mix(mosque.niche, mosque.carpet, 0.2), 0.34)));
    plain
      ..save()
      ..clipPath(hole);
    // it's hollow: the far side catches the light, and its roof is a shell
    final back = hole.shift(const Offset(8, -3));
    c.drawPath(back, fillP(_tint(mosque.niche, 0.2)));
    final heart = _r((a + b) / 2, spring) + const Offset(6, -2);
    for (var t = 0; t <= 8; t++) {
      final e = _r((a + b) / 2 - math.cos(t / 8 * math.pi) * 1.1, spring + math.sin(t / 8 * math.pi) * 1.75) + const Offset(7, -3);
      c.drawLine(heart, e, strokeP(mosque.stone, 2.2));
    }
    c
      ..drawLine(_r(a, spring) + const Offset(6, -2), _r(b, spring) + const Offset(8, -2), strokeP(_brass, 2.2))
      ..drawLine(_r((a + b) / 2, 0.5) + const Offset(7, -2), _r((a + b) / 2, spring - 0.3) + const Offset(7, -2), strokeP(_tint(mosque.niche, 0.55), 1.4));
    plain.restore();
    for (final u in const [a - 0.16, b + 0.16]) {
      _column(c, roomAt(u, _k + 0.1), spring * 17 + 1, 5.6, color: mosque == Mosque.qarawiyyin ? mosque.column : _mix(mosque.dado, mosque.column, 0.5));
    }
    // small roses in the corners over the arch
    for (final u in const [-0.25, 2.2]) {
      final o = _r(u, 5.95);
      c
        ..drawCircle(o, 4.4, fillP(mosque.dado))
        ..drawCircle(o, 1.9, fillP(_gold));
    }
  }

  /// The pulpit: its steps go up to the wall of the qibla.
  void _minbar(Canvas plain, CrayonCanvas c) {
    const a = 3.95, b = 4.8, front = 0.55, back = -0.55, rise = 2.9;
    final wood = mosque.wood, light = _tint(wood, 0.28);
    const n = 6;
    double yOf(int i) => front - i * (front - back) / n;
    double zOf(int i) => i * rise / n;
    // the seat at the top, and its little dome
    for (final x in const [a, b]) {
      c.drawLine(roomAt(x, _k + 0.15, rise), roomAt(x, _k + 0.15, rise + 2.3), strokeP(wood, 3));
    }
    for (var i = n - 1; i >= 0; i--) {
      c
        ..drawPath(_flat(a, yOf(i + 1), b, yOf(i), zOf(i + 1)), fillP(i.isEven ? mosque.carpet : _tint(mosque.carpet, 0.12)))
        ..drawPath(_poly([roomAt(a, yOf(i), zOf(i)), roomAt(b, yOf(i), zOf(i)), roomAt(b, yOf(i), zOf(i + 1)), roomAt(a, yOf(i), zOf(i + 1))]), fillP(light));
    }
    c.drawPath(_flat(a, _k + 0.1, b, back, rise), fillP(mosque.carpet));
    // its side, in turned wood
    final side = _poly([roomAt(b, front), roomAt(b, front, 1.1), roomAt(b, back, rise + 1.0), roomAt(b, _k + 0.1, rise + 1.0), roomAt(b, _k + 0.1)]);
    c.drawPath(side, fillP(wood));
    c.drawPath(_poly([roomAt(b, front - 0.18, 0.25), roomAt(b, front - 0.18, 0.95), roomAt(b, back + 0.04, rise + 0.5), roomAt(b, back + 0.04, 0.25)]), fillP(light));
    c.drawPath(_poly([roomAt(b, back - 0.14, 0.25), roomAt(b, back - 0.14, rise + 0.6), roomAt(b, _k + 0.24, rise + 0.6), roomAt(b, _k + 0.24, 0.25)]), fillP(light));
    plain
      ..save()
      ..clipPath(_poly([roomAt(b, front - 0.18, 0.25), roomAt(b, front - 0.18, 0.95), roomAt(b, back + 0.04, rise + 0.5), roomAt(b, back + 0.04, 0.25)]));
    for (var y = -0.4; y < 0.5; y += 0.36) {
      for (var z = 0.55; z < 3.6; z += 0.55) {
        final o = roomAt(b, y, z);
        plain.drawPath(_poly([o + const Offset(0, -3.6), o + const Offset(2.7, 0), o + const Offset(0, 3.6), o + const Offset(-2.7, 0)]), Paint()..color = _shade(wood, 0.1));
      }
    }
    plain.restore();
    // the gate at the foot of it
    for (final x in const [a, b]) {
      c.drawLine(roomAt(x, front), roomAt(x, front, 2.9), strokeP(wood, 3.4));
    }
    c.drawPath(_poly([roomAt(a - 0.1, front, 2.5), for (var t = 0; t <= 8; t++) roomAt((a + b) / 2 - math.cos(t / 8 * math.pi) * 0.38, front, 2.5 + math.sin(t / 8 * math.pi) * 0.42), roomAt(b + 0.1, front, 2.5), roomAt(b + 0.1, front, 3.3), roomAt(a - 0.1, front, 3.3)]), fillP(light));
    c.drawLine(roomAt(a - 0.18, front, 3.36), roomAt(b + 0.18, front, 3.36), strokeP(wood, 2.8));
    // the canopy over the seat
    for (final x in const [a, b]) {
      c.drawLine(roomAt(x, back, x == a ? rise : rise + 0.9), roomAt(x, back, rise + 2.3), strokeP(wood, 3));
    }
    _box(c, a - 0.1, _k + 0.05, rise + 2.3, b + 0.1, back + 0.1, rise + 2.62, wood, top: light);
    final o = roomAt((a + b) / 2, (_k + back) / 2, rise + 2.62) + const Offset(0, 2);
    final cap = mosque == Mosque.ahmad ? const Color(0xFF6E8796) : mosque == Mosque.nabawi || mosque == Mosque.qarawiyyin ? const Color(0xFF4E8F6C) : const Color(0xFFD9BE93);
    c
      ..drawPath(_swoop(o + const Offset(-9, 0), [(o + const Offset(-12, -11), o + const Offset(0, -21)), (o + const Offset(12, -11), o + const Offset(9, 0)), (o + const Offset(0, 4), o + const Offset(-9, 0))], close: true), fillP(cap))
      ..drawLine(o + const Offset(0, -20), o + const Offset(0, -28), strokeP(_brass, 1.7))
      ..drawCircle(o + const Offset(0, -29), 1.7, fillP(_brass));
  }

  /// The ring of lamps over the circle.
  void _ring(Canvas plain, CrayonCanvas c) {
    const o = Offset(177, 34);
    final on = night > 0.4;
    if (on) glow(plain, o + const Offset(0, 8), 120, const Color(0xFFFFC65A), 1.3);
    const hub = Offset(177, -6);
    c.drawLine(Offset(177, view.top), hub, strokeP(_dark, 1.5));
    for (var y = view.top + 3; y < hub.dy - 4; y += 8) {
      c.drawOval(Rect.fromCenter(center: Offset(177, y), width: 3.4, height: 5.4), strokeP(_brass, 1.2));
    }
    const rx = 40.0, ry = 11.0;
    Offset on_(double t) => o + Offset(math.cos(t) * rx, math.sin(t) * ry);
    for (final t in const [0.0, 0.5, 1.0, 1.5]) {
      c.drawLine(hub, on_(t * math.pi + 0.4), strokeP(_dark, 1.1));
    }
    c.drawCircle(hub, 3.4, fillP(_brass));
    void lamp(double t) {
      final p = on_(t) + const Offset(0, 4);
      if (on) glow(plain, p + const Offset(0, 5), 15, const Color(0xFFFFE08A), 1.6);
      c.drawPath(_swoop(p + const Offset(-3.6, 0), [(p + const Offset(-1.6, 3), p + const Offset(-4.4, 7)), (p + const Offset(0, 15), p + const Offset(4.4, 7)), (p + const Offset(1.6, 3), p + const Offset(3.6, 0))], close: true), fillP(on ? const Color(0xFFFFE9A6) : const Color(0xFFE6EFE6)));
      c.drawLine(p + const Offset(-4, 7.4), p + const Offset(4, 7.4), strokeP(mosque.dado, 1.3));
    }

    for (var i = 0; i < 4; i++) {
      lamp(math.pi * (1.15 + i * 0.7 / 3));
    }
    c
      ..drawOval(Rect.fromCenter(center: o, width: rx * 2, height: ry * 2), strokeP(_shade(_brass, 0.25), 5))
      ..drawOval(Rect.fromCenter(center: o - const Offset(0, 0.8), width: rx * 2, height: ry * 2), strokeP(_brass, 3.4));
    for (var i = 0; i < 6; i++) {
      lamp(math.pi * (0.02 + i * 0.96 / 5));
    }
  }

  @override
  bool shouldRepaint(MosquePainter old) => old.mosque != mosque || old.night != night || old.view != view;
}
