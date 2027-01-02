part of 'room.dart';

// The sitting room: where the family is. Low
// settees run along two walls round a carpet, with a tray of tea between them.

const _majLeft = Color(0xFFC3CB9F), _majRight = Color(0xFFDFE2C0), _majWash = Color(0xFFD9A98C);
const _brass = Color(0xFFD9A84A);

/// Where everyone and everything is in the sitting room.
abstract final class MajlisPlaces {
  static final you = roomAt(3.6, 8.1), spare = roomAt(8.5, 7.2), tray = roomAt(5.1, 4.9);

  /// The family's seats; the first two are on the settees.
  static final seats = [roomAt(1.15, 3.9, 0.98), roomAt(3.9, 1.15, 0.98), roomAt(7.7, 3.9), roomAt(1.15, 6.5, 0.98)];
  static final cup = tray + const Offset(23, -4), letter = tray + const Offset(-23, -4), mine = tray + const Offset(0, 8);
  static final door = roomAt(7.9, 0), doorHit = Rect.fromPoints(roomAt(6.9, 0, 5.2), roomAt(8.9, 0));
  static final wall = Rect.fromPoints(roomAt(0, 7.4, 6.4), roomAt(0, 2.2, 3.6));
}

/// The sitting room, still: all but those who sit in it.
class MajlisPainter extends CustomPainter {
  final Ambience around;
  final List<bool> taken; // of the family's seats
  final int khatmas; // read together to the end: a flower each on the wall
  final double next; // how much of the next one is read
  final bool cup, letter, mine; // what's been left on the tray
  const MajlisPainter({required this.around, this.taken = const [false, false, false, false], this.khatmas = 0, this.next = 0, this.cup = false, this.letter = false, this.mine = false});

  @override
  void paint(Canvas canvas, Size size) {
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), night = around.light.stars;
    canvas
      ..save()
      ..clipPath(_poly(_reefEdge));
    _majwalls(canvas, c, around.look);
    canvas.restore();
    _khatmaWall(canvas, c);
    _window(canvas, c, night);
    _door(canvas, c);
    _carpet(c);
    _benchY(canvas, c, 1.7, 7.7);
    _benchX(canvas, c, 1.7, 6.1);
    _cornerTable(canvas, c, night);
    // a place nobody is in is just a comfortable place
    _cushion(canvas, c, MajlisPlaces.seats[2], taken[2] ? _kilim : _teal);
    _cushion(canvas, c, MajlisPlaces.spare, _leaf);
    _tray(canvas, c);
    _cushion(canvas, c, MajlisPlaces.you, _kilim);
    if (night > 0.02) {
      canvas.drawPath(
          _poly(_reefEdge),
          Paint()
            ..blendMode = BlendMode.multiply
            ..color = _mix(Colors.white, const Color(0xFFB4B2D6), night));
      canvas
        ..save()
        ..clipPath(_poly(_reefEdge));
      glow(canvas, roomAt(0.9, 0.9, 3.4), 110, const Color(0xFFFFC65A), 1.5 * night);
      glow(canvas, MajlisPlaces.tray, 90, const Color(0xFFFFB45A), 0.7 * night);
      canvas.restore();
    }
  }

  /// Every khatma the family finished is a flower painted on the wall, and the
  /// one being read opens a petal at a time.
  void _khatmaWall(Canvas plain, CrayonCanvas c) {
    void flower(double y, double r, double z, int seed, double done) {
      Offset p(double a, double k) => roomAt(0, y - math.cos(a) * r * k, z + math.sin(a) * r * k);
      final inks = [_kilim, _teal, const Color(0xFFD9923F), const Color(0xFF5B7FA6)], a = inks[seed % 4], b = inks[(seed + 1) % 4];
      const n = 10;
      for (var i = 0; i < n; i++) {
        final m = i * 2 * math.pi / n + math.pi / 2, on = done >= (i + 1) / n - 0.001;
        final petal = _swoop(p(m, 0.28), [(p(m - 0.34, 0.72), p(m, 1)), (p(m + 0.34, 0.72), p(m, 0.28))], close: true);
        on ? c.drawPath(petal, fillP(i.isEven ? a : b)) : plain.drawPath(petal, strokeP(const Color(0x8F8A6A4E), 1));
      }
      if (done >= 1) {
        c.drawPath(_poly([for (var i = 0; i < 12; i++) p(i * math.pi / 6, 0.26)]), fillP(_gold));
        for (var i = 0; i < 14; i++) {
          plain.drawCircle(p(i * math.pi / 7, 1.2), 1.3, Paint()..color = i.isEven ? _kilim : const Color(0xFFD9923F));
        }
      }
    }

    for (var i = 0; i < math.min(khatmas, 3); i++) {
      flower(2.1 + i * 1.7, 0.8, 5.3, i, 1);
    }
    if (khatmas < 3) flower(2.1 + khatmas * 1.7, 0.8, 5.3, khatmas, next);
  }

  void _window(Canvas plain, CrayonCanvas c, double night) {
    const a = 2.5, b = 5.3, lo = 4.2, hi = 6.9;
    Offset p(double u, double z) => roomAt(u, 0, z);
    Color see(Color x) => _mix(x, const Color(0xFF27345F), night * 0.72);
    c.drawPath(_arched(p, a - 0.22, lo - 0.22, b + 0.22, hi + 0.25), fillP(_mudwood));
    final hole = _arched(p, a, lo, b, hi);
    c.drawPath(hole, fillP(see(const Color(0xFFA9D6E4))));
    plain
      ..save()
      ..clipPath(hole);
    plain.drawCircle(p(a + 0.85, hi - 0.85), 5, Paint()..color = night > 0.4 ? const Color(0xFFFFF1C4) : const Color(0xFFFFD873));
    c
      ..drawPath(_alongX(0, a, lo, b, lo + 0.9), fillP(see(const Color(0xFF9CC46A))))
      ..drawPath(_alongX(0, a, lo, b, lo + 0.5), fillP(see(const Color(0xFF7FB068))));
    countryPalm(c, p(b - 0.75, lo + 0.6), 25, 0.42, lean: 2, at: see);
    plain.restore();
    c
      ..drawLine(p((a + b) / 2, lo), p((a + b) / 2, hi), strokeP(_mudwood, 2.6))
      ..drawLine(p(a, lo + 1.15), p(b, lo + 1.15), strokeP(_mudwood, 2.6));
    _box(c, a - 0.35, 0, lo - 0.42, b + 0.35, 0.32, lo - 0.2, _mudwood);
    // basil on the sill
    final pot = roomAt(3.2, 0.2, lo - 0.2);
    c.drawPath(_poly([pot + const Offset(-4.4, -8), pot + const Offset(4.4, -8), pot + const Offset(3.4, 0), pot + const Offset(-3.4, 0)]), fillP(_clay));
    for (final (x, y, r) in const [(-3.5, -11.0, 3.6), (3.5, -11.4, 3.6), (0.0, -14.5, 4.2)]) {
      c.drawCircle(pot + Offset(x, y), r, fillP(x == 0 ? const Color(0xFF7FB96A) : const Color(0xFF5E9457)));
    }
  }

  /// The house's own door.
  void _door(Canvas plain, CrayonCanvas c) {
    const a = 6.95, b = 8.85, hi = 4.75;
    Offset p(double u, double z) => roomAt(u, 0, z);
    c
      ..drawPath(_arched(p, a - 0.42, 0, b + 0.42, hi + 0.45), fillP(const Color(0xFFF1D9AE)))
      ..drawPath(_arched(p, a - 0.16, 0, b + 0.16, hi + 0.18), fillP(_cream));
    final hole = _arched(p, a, 0, b, hi);
    c.drawPath(hole, fillP(_teal));
    c.drawLine(p((a + b) / 2, 0), p((a + b) / 2, hi), strokeP(_shade(_teal, 0.35), 1.6));
    for (final (u, v) in const [(a + 0.14, a + 0.82), (b - 0.82, b - 0.14)]) {
      for (final (lo, top) in const [(0.3, 1.6), (1.85, 3.2)]) {
        c.drawPath(_alongX(0, u, lo, v, top), fillP(_tint(_teal, 0.2)));
      }
    }
    c.drawCircle(p((a + b) / 2 + 0.2, 1.8), 1.8, fillP(_gold));
    for (var i = 0; i < 9; i++) {
      final t = i / 8 * math.pi, m = (a + b) / 2, r = (b - a) / 2 + 0.29;
      plain.drawCircle(p(m - math.cos(t) * r, hi - r * 0.95 + math.sin(t) * r * 1.04), 1.5, Paint()..color = const [_kilim, _gold, _teal][i % 3]);
    }
  }

  void _carpet(CrayonCanvas c) {
    const x0 = 2.5, x1 = 9.3, y0 = 2.5, y1 = 9.1;
    c
      ..drawPath(_flat(x0, y0, x1, y1), fillP(_kilim))
      ..drawPath(_flat(x0 + 0.3, y0 + 0.3, x1 - 0.3, y1 - 0.3), strokeP(_gold, 1.8))
      ..drawPath(_flat(x0 + 0.6, y0 + 0.6, x1 - 0.6, y1 - 0.6), fillP(const Color(0xFF8E3B36)));
    c.drawPath(_flat(x0 + 0.95, y0 + 0.95, x1 - 0.95, y1 - 0.95), strokeP(const Color(0xFFE9C98A), 1.3));
    for (var i = 0; i < 14; i++) {
      final u = x0 + 0.6 + i * (x1 - x0 - 1.2) / 14, w = (x1 - x0 - 1.2) / 14;
      c.drawPath(_poly([roomAt(u, y1 - 0.6), roomAt(u + w, y1 - 0.6), roomAt(u + w / 2, y1 - 0.9)]), fillP(i.isEven ? _gold : _teal));
    }
    for (var i = 0; i < 14; i++) {
      final u = y0 + 0.6 + i * (y1 - y0 - 1.2) / 14, w = (y1 - y0 - 1.2) / 14;
      c.drawPath(_poly([roomAt(x1 - 0.6, u), roomAt(x1 - 0.6, u + w), roomAt(x1 - 0.9, u + w / 2)]), fillP(i.isEven ? _gold : _teal));
    }
    for (var y = y0 + 0.12; y < y1; y += 0.28) {
      c
        ..drawLine(roomAt(x1, y), roomAt(x1 + 0.26, y), strokeP(_cream, 1.4))
        ..drawLine(roomAt(x0, y), roomAt(x0 - 0.26, y), strokeP(_cream, 1.4));
    }
  }

  static const _cover = Color(0xFF6C8FA6), _coverTop = Color(0xFF9DB7C6);

  void _backCushion(Canvas plain, CrayonCanvas c, Offset a, Offset b, Offset up, int i) {
    final d = b + up, e = a + up, col = const [_cream, Color(0xFFD98A5A), _cream, _leaf][i % 4];
    c.drawPath(_swoop(a, [(Offset.lerp(a, b, 0.5)! + const Offset(0, 2), b), (Offset.lerp(b, d, 0.5)! + const Offset(2, 0), d), (Offset.lerp(d, e, 0.5)! + const Offset(0, -2), e), (Offset.lerp(e, a, 0.5)! + const Offset(-2, 0), a)], close: true), fillP(col));
    countryRose(plain, Offset.lerp(a, d, 0.5)!, 3.1, i.isEven ? const Color(0xFFD2574E) : _cream);
  }

  void _benchX(Canvas plain, CrayonCanvas c, double a, double b) {
    _box(c, a, 0.1, 0, b, 1.75, 0.45, _mudwood);
    final n = ((b - a) / 1.1).floor(), w = (b - a) / n;
    for (var i = 0; i < n; i++) {
      _backCushion(plain, c, roomAt(a + i * w + 0.05, 0.45, 0.98), roomAt(a + (i + 1) * w - 0.05, 0.45, 0.98), const Offset(0, -19), i);
    }
    _box(c, a, 0.45, 0.45, b, 1.8, 0.98, _cover, top: _coverTop);
    for (var i = 0; i < n; i++) {
      countryRose(plain, roomAt(a + (i + 0.5) * w, 1.05 + (i % 2) * 0.35, 0.98), 2.7, _cream);
      countryRose(plain, roomAt(a + (i + 0.5) * w, 1.8, 0.72), 2.3, const Color(0xFFF3E3B4));
    }
  }

  void _benchY(Canvas plain, CrayonCanvas c, double a, double b) {
    _box(c, 0.1, a, 0, 1.75, b, 0.45, _mudwood);
    final n = ((b - a) / 1.1).floor(), w = (b - a) / n;
    for (var i = 0; i < n; i++) {
      _backCushion(plain, c, roomAt(0.45, a + (i + 1) * w - 0.05, 0.98), roomAt(0.45, a + i * w + 0.05, 0.98), const Offset(0, -19), i + 1);
    }
    _box(c, 0.45, a, 0.45, 1.8, b, 0.98, _cover, top: _coverTop);
    for (var i = 0; i < n; i++) {
      countryRose(plain, roomAt(1.05 + (i % 2) * 0.35, a + (i + 0.5) * w, 0.98), 2.7, _cream);
      countryRose(plain, roomAt(1.8, a + (i + 0.5) * w, 0.72), 2.3, const Color(0xFFF3E3B4));
    }
  }

  void _cornerTable(Canvas plain, CrayonCanvas c, double night) {
    _box(c, 0.3, 0.3, 0, 1.5, 1.5, 1.5, _mudwood);
    c.drawPath(_flat(0.2, 0.2, 1.6, 1.6, 1.52), fillP(_cream));
    _stormLamp(c, roomAt(0.9, 0.9, 1.52) + const Offset(0, -42), 1, on: night > 0.4);
  }

  void _cushion(Canvas plain, CrayonCanvas c, Offset o, Color col) {
    c
      ..drawOval(_disc(o + const Offset(0, 3), 0.98), fillP(_shade(col)))
      ..drawOval(_disc(o, 0.98), fillP(col))
      ..drawOval(_disc(o, 0.72), strokeP(_cream, 1.2));
    countryRose(plain, o, 4.4, _cream);
  }

  void _tray(Canvas plain, CrayonCanvas c) {
    final o = MajlisPlaces.tray;
    for (final s in const [-1.0, 0.0, 1.0]) {
      c.drawLine(o + Offset(s * 21, s == 0 ? 8 : 3), o + Offset(s * 24, s == 0 ? 17 : 11), strokeP(_shade(_mudwood, 0.3), 3.6));
    }
    c
      ..drawOval(_disc(o + const Offset(0, 2.5), 1.75), fillP(_shade(_brass, 0.3)))
      ..drawOval(_disc(o, 1.75), fillP(_brass))
      ..drawOval(_disc(o, 1.5), strokeP(const Color(0xFFF6DFA0), 1.4))
      ..drawOval(_disc(o, 0.55), strokeP(const Color(0xFFB58432), 1));
    // the pot is always there, for whoever comes
    final k = o + const Offset(0, -12), pot = const Color(0xFFC7D0D3);
    c
      ..drawLine(k + const Offset(-7, 2), k + const Offset(-14, -5), strokeP(pot, 3))
      ..drawArc(Rect.fromCenter(center: k + const Offset(8, 0), width: 9, height: 11), -math.pi / 2, math.pi, false, strokeP(_dark, 2))
      ..drawPath(_swoop(k + const Offset(-7, 7), [(k + const Offset(-12, -3), k + const Offset(-5, -9)), (k + const Offset(0, -11), k + const Offset(5, -9)), (k + const Offset(12, -3), k + const Offset(7, 7)), (k + const Offset(0, 9), k + const Offset(-7, 7))], close: true), fillP(pot))
      ..drawCircle(k + const Offset(0, -12), 1.7, fillP(_dark));
    void tea(Offset g) {
      c.drawOval(Rect.fromCenter(center: g + const Offset(0, 0.8), width: 12, height: 5), fillP(_cream));
      c
        ..drawPath(_poly([g + const Offset(-3.7, -10), g + const Offset(3.7, -10), g + const Offset(2.8, 0), g + const Offset(-2.8, 0)]), fillP(const Color(0xFFF2EFE4)))
        ..drawPath(_poly([g + const Offset(-3.4, -7.4), g + const Offset(3.4, -7.4), g + const Offset(2.7, -0.4), g + const Offset(-2.7, -0.4)]), fillP(const Color(0xFFB4532E)));
    }

    if (cup) {
      final g = MajlisPlaces.cup + const Offset(0, 7);
      glow(plain, g + const Offset(0, -6), 24, const Color(0xFFFFE08A), 1.2);
      plain
        ..save()
        ..translate(g.dx, g.dy)
        ..scale(1.3);
      tea(Offset.zero);
      plain.restore();
    }
    if (letter) {
      final l = Offset.zero;
      glow(plain, MajlisPlaces.letter + const Offset(0, 3), 24, const Color(0xFFFFE08A), 1.2);
      plain
        ..save()
        ..translate(MajlisPlaces.letter.dx, MajlisPlaces.letter.dy + 3)
        ..scale(1.3);
      final paper = _poly([l + const Offset(-8, -4), l + const Offset(6, -7.5), l + const Offset(9, 1), l + const Offset(-5, 5)]);
      c
        ..drawPath(paper, fillP(const Color(0xFFFFFAEC)))
        ..drawPath(_poly([l + const Offset(-8, -4), l + const Offset(6, -7.5), l + const Offset(1, -0.5)]), fillP(const Color(0xFFF3E3C2)))
        ..drawCircle(l + const Offset(0.6, -1), 2.1, fillP(_kilim));
      plain.restore();
    }
    if (mine) tea(MajlisPlaces.mine + const Offset(0, 5));
  }

  @override
  bool shouldRepaint(MajlisPainter old) => old.around != around || !listEquals(old.taken, taken) || old.khatmas != khatmas || old.next != next || old.cup != cup || old.letter != letter || old.mine != mine;
}

/// The sitting room's walls and floor going on past it.
class MajlisBeyond extends CustomPainter {
  final double night;
  final RoomLook look;
  const MajlisBeyond(this.night, this.look);
  @override
  void paint(Canvas plain, Size size) {
    plain.translate(roomSize.width, roomSize.height);
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    plain.clipPath(Path.combine(PathOperation.difference, Path()..addRect(const Rect.fromLTRB(-360, -352, 720, 704)), _poly([roomAt(0, 10), roomAt(0, 10, 8), roomAt(0, 0, 8), roomAt(10, 0, 8), roomAt(10, 0), roomAt(10, 10)])));
    plain.saveLayer(null, Paint());
    _majwalls(plain, c, look);
    if (night > 0.02) {
      plain.drawRect(const Rect.fromLTRB(-360, -352, 720, 704), Paint()
        ..blendMode = BlendMode.multiply
        ..color = _mix(Colors.white, const Color(0xFFB4B2D6), night));
      glow(plain, roomAt(0.9, 0.9, 3.4), 110, const Color(0xFFFFC65A), 1.5 * night);
    }
    plain.restore();
  }

  @override
  bool shouldRepaint(MajlisBeyond old) => old.night != night || old.look != look;
}

void _majwalls(Canvas plain, CrayonCanvas c, RoomLook look) => countryShell(plain, c, country: look == RoomLook.reef, left: _majLeft, right: _majRight, floor: roomColors(look).boards, wash: look == RoomLook.reef ? _majWash : const Color(0xFFF7EBD2));

/// The lamp of pierced brass over the tray, on its long chain.
class MajlisLamp extends CustomPainter {
  final double night;
  const MajlisLamp(this.night);
  static const place = Rect.fromLTWH(166, -178, 100, 200);

  @override
  void paint(Canvas plain, Size size) {
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), on = night > 0.4;
    Color see(Color x) => on ? x : _mix(x, Colors.white, 0.02);
    const m = Offset(50, 120);
    if (on) glow(plain, m, 62, const Color(0xFFFFC65A), 1.5);
    c.drawLine(const Offset(50, 0), const Offset(50, 84), strokeP(_dark, 1.6));
    for (var y = 6.0; y < 82; y += 9) {
      c.drawOval(Rect.fromCenter(center: Offset(50, y), width: 3.6, height: 6), strokeP(_brass, 1.3));
    }
    Offset p(double x, double y) => m + Offset(x, y);
    c
      ..drawPath(_swoop(p(-5, -36), [(p(-7, -28), p(-15, -25)), (p(0, -21), p(15, -25)), (p(7, -28), p(5, -36))], close: true), fillP(see(_brass)))
      ..drawPath(_swoop(p(-15, -25), [(p(-31, -8), p(-22, 12)), (p(-16, 24), p(0, 30)), (p(16, 24), p(22, 12)), (p(31, -8), p(15, -25)), (p(0, -20), p(-15, -25))], close: true), fillP(on ? const Color(0xFFFFDF8C) : see(const Color(0xFFE3BC66))))
      ..drawPath(_swoop(p(-25, -3), [(p(0, 5), p(25, -3)), (p(26, 2), p(25, 5)), (p(0, 13), p(-25, 5)), (p(-26, 1), p(-25, -3))], close: true), fillP(see(_brass)));
    for (final (x, y) in const [(-14.0, -12.0), (0.0, -10.0), (14.0, -12.0), (-12.0, 16.0), (0.0, 19.0), (12.0, 16.0)]) {
      c.drawPath(_poly([p(x, y - 4.6), p(x + 3.2, y), p(x, y + 4.6), p(x - 3.2, y)]), fillP(on ? const Color(0xFFFFF6CF) : const Color(0xFF9A6A2C)));
    }
    c
      ..drawCircle(p(0, 33), 3, fillP(_brass))
      ..drawLine(p(0, 36), p(0, 46), strokeP(_kilim, 3.4));
  }

  @override
  bool shouldRepaint(MajlisLamp old) => old.night != night;
}

/// High on the library's walls: a small window, and a cloth of stars.
class LibraryHigh extends CustomPainter {
  final double night;
  const LibraryHigh(this.night);
  static const place = Rect.fromLTWH(60, -130, 220, 150);

  @override
  void paint(Canvas plain, Size size) {
    plain.translate(-place.left, -place.top);
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    Color see(Color x) => _mix(x, _shade(_mix(x, const Color(0xFF6C68A8), 0.35), 0.12), night);
    Offset l(double y, double z) => roomAt(0, y, z);
    c
      ..drawPath(_arched(l, 3.3, 10.4, 5.6, 13.5), fillP(see(_mudwood)))
      ..drawPath(_arched(l, 3.55, 10.65, 5.35, 13.2), fillP(_mix(const Color(0xFFBFE1EA), const Color(0xFF2C3A68), night)));
    if (night > 0.4) {
      sparkle(plain, l(4.0, 12.4), 3.4, const Color(0xFFFFF1C4));
    } else {
      plain.drawOval(Rect.fromCenter(center: l(4.4, 11.9), width: 12, height: 5), Paint()..color = const Color(0xCCFFFFFF));
    }
    // turned wood across it
    plain
      ..save()
      ..clipPath(_arched(l, 3.55, 10.65, 5.35, 13.2));
    for (var i = 0; i < 4; i++) {
      c.drawLine(l(3.9 + i * 0.4, 10.6), l(3.9 + i * 0.4, 13.3), strokeP(see(_mudwood), 1.6));
    }
    for (var i = 0; i < 5; i++) {
      c.drawLine(l(3.5, 11.05 + i * 0.45), l(5.4, 11.05 + i * 0.45), strokeP(see(_mudwood), 1.6));
    }
    plain.restore();
    // the cloth, sewn in the tentmakers' stars
    Offset p(double x, double z) => roomAt(x, 0, z);
    const a = 2.6, b = 5.0, lo = 10.3, hi = 13.6;
    c.drawLine(p(a - 0.3, hi), p(b + 0.3, hi), strokeP(see(_dark), 3));
    c
      ..drawPath(_poly([p(a, lo), p(b, lo), p(b, hi), p(a, hi)]), fillP(see(const Color(0xFFB4463A))))
      ..drawPath(_poly([p(a + 0.2, lo + 0.2), p(b - 0.2, lo + 0.2), p(b - 0.2, hi - 0.2), p(a + 0.2, hi - 0.2)]), fillP(see(_cream)));
    void star(double x, double z, double r, Color one, Color two) {
      Offset q(double t, double k) => p(x + math.cos(t) * r * k, z + math.sin(t) * r * k);
      c
        ..drawPath(_poly([for (var i = 0; i < 16; i++) q(i * math.pi / 8, i.isEven ? 1 : 0.62)]), fillP(see(one)))
        ..drawPath(_poly([for (var i = 0; i < 16; i++) q(i * math.pi / 8 + math.pi / 8, i.isEven ? 0.6 : 0.36)]), fillP(see(two)));
    }

    star(3.8, 12.55, 0.78, const Color(0xFF2F6F72), const Color(0xFFE2AC48));
    star(3.8, 11.15, 0.6, const Color(0xFF3F6B96), const Color(0xFFD98A5A));
    for (var i = 0; i < 9; i++) {
      final o = p(a + 0.12 + i * 0.27, lo);
      c.drawLine(o, o + const Offset(0, 5), strokeP(see(_gold), 1.6));
    }
  }

  @override
  bool shouldRepaint(LibraryHigh old) => old.night != night;
}
