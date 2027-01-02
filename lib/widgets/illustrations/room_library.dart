part of 'room.dart';

// The library: a room of its own for what is read and watched. The shelves
// fill one wall and the screens the other, and it holds more as its owner does.

const _wallBlue = Color(0xFFA6C3C9), _wallPale = Color(0xFFC9DEDD), shelfWood = Color(0xFFB57C4C), shelfDark = Color(0xFF7E5236);
const caseFrom = 0.7, caseTo = 8.9, caseDeep = 0.95;
const bookWide = 1.82, bookHigh = 2.42;

/// A thing in the library, as it's drawn.
@immutable
class LibThing {
  final String id, title;
  final LibType type;
  final int color;
  final bool done;
  const LibThing(this.id, this.title, this.type, this.color, this.done);
  LibThing.of(LibItem b) : this(b.id, b.title, b.type, b.color, b.finished);

  static const _inks = [Color(0xFF2563EB), Color(0xFF0F766E), Color(0xFF9333EA), Color(0xFFD9467A), Color(0xFFE59A12), Color(0xFF16A34A), Color(0xFF5B5FD6), Color(0xFF9C6B3C)];
  bool get watched => const {LibType.video, LibType.playlist, LibType.series, LibType.podcast}.contains(type);

  /// The colour it has in the notebook, calmer on a wall of them.
  Color get ink => _mix(_mix(_inks[color % _inks.length], const Color(0xFFF1E3CC), 0.16), const Color(0xFF6A5340), 0.32);
  int get style => id.codeUnits.fold(0, (a, b) => a + b);
  int get scene => switch (type) { LibType.podcast => 3, LibType.video => 0, _ => color.isOdd ? 1 : 2 };

  @override
  bool operator ==(Object other) => other is LibThing && other.id == id && other.title == title && other.type == type && other.color == color && other.done == done;
  @override
  int get hashCode => Object.hash(id, title, type, color, done);
}

/// Where everything in the library stands.
@immutable
class LibPlaces {
  /// 0 on the first days, 1 after a while, 2 when the walls are full. It is
  /// never taken back.
  final int grown;
  final List<(LibThing, double, double)> covers, spines; // along the wall, and how high
  final List<(LibThing, double, double, double)> screens; // standing at x, y, z
  final LibThing? big;
  const LibPlaces._(this.grown, this.covers, this.spines, this.screens, this.big);

  static int grownFor(int things) => things <= 3 ? 0 : (things <= 12 ? 1 : 2);

  factory LibPlaces.of(List<LibThing> all, int grown) {
    final books = [for (final b in all) if (!b.watched && !b.done) b, for (final b in all) if (!b.watched && b.done) b];
    final films = [for (final b in all) if (b.watched && !b.done) b, for (final b in all) if (b.watched && b.done) b];
    final slots = switch (grown) {
      0 => [for (var k = 0; k < 2; k++) (3.42 + k * 1.86, 0.36)],
      1 => [for (var k = 0; k < 4; k++) (0.92 + k * 1.98, 2.48)],
      _ => [for (var k = 0; k < 8; k++) (0.92 + (k % 4) * 1.98, k < 4 ? 5.43 : 2.48)],
    };
    (double, double) spine(int k) => grown == 0 ? (3.5 + k * 0.385, 3.25) : (k < 20 ? (0.95 + k * 0.385, 0.32) : (1.4 + (k - 20) * 0.385, grown == 1 ? 5.35 : 8.3));
    final rest = books.skip(slots.length).take(38).toList(), big = grown == 2 ? films.firstOrNull : null, small = films.skip(big == null ? 0 : 1).toList();
    final stands = switch (grown) {
      0 => const [(2.62, 0.5, 1.36)],
      1 => const [(0.75, 0.35, 1.5), (2.75, 0.35, 1.5), (4.72, 0.35, 1.5)],
      _ => const [(0.65, 0.35, 1.5), (2.67, 0.35, 1.5), (4.69, 0.35, 1.5)],
    };
    return LibPlaces._(
      grown,
      [for (final (k, b) in books.take(slots.length).indexed) (b, slots[k].$1, slots[k].$2)],
      [for (final (k, b) in rest.indexed) (b, spine(k).$1, spine(k).$2)],
      [for (final (k, b) in small.take(stands.length).indexed) (b, stands[k].$1, stands[k].$2, stands[k].$3)],
      big,
    );
  }

  /// What is at [at], if anything that opens is.
  LibThing? touched(Offset at) {
    if (big != null && _rm.alongX(0, 1.85, 3.95, 6.35, 7.35).contains(at)) return big;
    for (final (b, x, y, z) in screens.reversed) {
      if (Rect.fromPoints(roomAt(x, y, z + 1.9), roomAt(x + 1.9, y, z) + const Offset(0, 4)).inflate(3).contains(at)) return b;
    }
    for (final (b, y, z) in [...covers, for (final s in spines) s]) {
      final cover = covers.any((c) => c.$1 == b);
      if (_rm.alongY(0.85, y, z, y + (cover ? bookWide : 0.37), z + (cover ? bookHigh : 1.4)).contains(at)) return b;
    }
    return null;
  }

  /// Where the eye goes to look at [id].
  Offset? lookAt(String? id) {
    if (big?.id == id && id != null) return const Offset(240, 112);
    for (final (b, x, _, z) in screens) {
      if (b.id == id) return roomAt(x + 0.95, 0.4, z + 0.5);
    }
    for (final (b, y, z) in covers) {
      if (b.id == id) return roomAt(0.85, y + 0.91, z + 0.9);
    }
    for (final (b, y, z) in spines) {
      if (b.id == id) return roomAt(0.85, y, z + 1);
    }
    return null;
  }

  Offset get seat => grown == 2 ? roomAt(5.6, 6.7, 0.75) : roomAt(5.6, 6.6);
  static final door = roomAt(8.2, 0.5), doorTag = roomAt(8.2, 0, 2.9);

  /// The names stand over what they name.
  Offset get booksTag => roomAt(0.7, grown == 0 ? 5.2 : 6.4, const [4.2, 6.3, 9.3][grown]);
  Offset get filmsTag => grown == 2 ? roomAt(4.3, 0, 8.9) : roomAt(grown == 0 ? 3.6 : 3.6, 0.4, 4.6);
  static final arch = Rect.fromPoints(roomAt(6.9, 0, 6), roomAt(9.5, 0, 0));
}

/// The library, still: all but whoever sits in it.
class LibraryPainter extends CustomPainter {
  final Ambience around;
  final LibPlaces places;
  final List<LibThing> things;
  final String? picked;
  const LibraryPainter({required this.around, required this.places, required this.things, this.picked});

  @override
  void paint(Canvas canvas, Size size) {
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), g = places.grown, night = around.light.stars;
    _libshell(canvas, c, around.look);
    if (g == 2) _libcarpet(canvas, c);
    if (g == 1) _smallMat(c);
    switch (g) {
      case 0:
        _libcase(canvas, c, 3.2, 7.3, const [(0.3, 3.05)]);
      case 1:
        _libcase(canvas, c, caseFrom, caseTo, const [(0.3, 2.2), (2.45, 5.15)]);
      default:
        _libcase(canvas, c, caseFrom, caseTo, const [(0.3, 2.2), (2.45, 5.15), (5.4, 8.1)]);
    }
    void at(Offset o, void Function() draw) {
      canvas
        ..save()
        ..translate(o.dx, o.dy);
      draw();
      canvas.restore();
    }

    // a place kept for the next one
    if (g == 0) {
      for (var k = places.covers.length; k < 2; k++) {
        final y = 3.42 + k * 1.86;
        c.drawPath(_rm.alongY(0.85, y + 0.1, 0.45, y + bookWide - 0.1, 2.6), strokeP(const Color(0xB3FFF6E3), 1.3));
      }
    }
    for (final (b, y, z) in places.covers.reversed) {
      at(roomAt(0.69, y, z), () {
        if (b.id == picked) glow(canvas, _lp(0.16, 0.9, 1.2), 40, const Color(0xFFFFD27A), 1.6);
        _libstanding(canvas, c, b);
        if (b.done) _tickMark(canvas, _lp(0.16, 0.24, 0.24));
      });
    }
    for (final (i, (b, y, z)) in places.spines.indexed) {
      at(roomAt(0.42, y, z), () => _libspine(canvas, c, b, i));
    }
    g == 0 ? at(roomAt(2.4, 0.2), () => _libstool(canvas, c)) : _libcabinet(canvas, c);
    if (places.big case final b?) _libbig(canvas, c, b);
    for (final (b, x, y, z) in places.screens) {
      at(roomAt(x, y, z), () {
        if (b.id == picked) glow(canvas, _lp(0.95, 0.4, 1), 40, const Color(0xFFFFD27A), 1.6);
        _libmini(canvas, c, b);
      });
    }
    if (g == 2) {
      at(roomAt(5.6, 6.6), () => _libseat(canvas, c));
      at(roomAt(9.9, 2.4), () => _libplant(canvas, c));
      at(roomAt(3.5, 8.2), () => _libpile(canvas, c));
      _lowTable(canvas, c, 7.9, 8.5);
    } else {
      final seat = roomAt(5.6, 6.6);
      c
        ..drawOval(_disc(seat + const Offset(0, 3), 1.05), fillP(_shade(_kilim)))
        ..drawOval(_disc(seat, 1.05), fillP(_kilim))
        ..drawOval(_disc(seat, 0.75), strokeP(_gold, 1.2));
      countryRose(canvas, seat, 5, _cream);
      if (g == 1) {
        at(roomAt(9.9, 2.4), () => _libplant(canvas, c));
        _lowTable(canvas, c, 8.0, 7.0);
      }
    }
    final lamp = roomAt(1.0, 0.25, 8.3);
    if (night > 0.02) {
      canvas.drawPath(
          _poly(_reefEdge),
          Paint()
            ..blendMode = BlendMode.multiply
            ..color = _mix(Colors.white, const Color(0xFFB4B2D6), night));
      canvas
        ..save()
        ..clipPath(_poly(_reefEdge));
      glow(canvas, lamp + const Offset(0, 26), 120, const Color(0xFFFFC65A), 1.3 * night);
      glow(canvas, roomAt(8.2, 0, 2), 46, const Color(0xFFFFB45A), 1.2 * night);
      canvas.restore();
    }
    _stormLamp(c, lamp, 1, on: night > 0.4);
  }

  /// A round table at knee height: a glass of tea, and a book left open.
  void _lowTable(Canvas plain, CrayonCanvas c, double x, double y) {
    final foot = roomAt(x, y), top = roomAt(x, y, 0.95), dark = _shade(shelfWood, 0.2);
    c
      ..drawOval(_disc(foot + const Offset(0, 1), 1.0), Paint()..color = const Color(0x2E3B2012))
      ..drawPath(_poly([foot + const Offset(-13, 2), top + const Offset(-17, 2), top + const Offset(-12, 5), foot + const Offset(-9, 4)]), fillP(dark))
      ..drawPath(_poly([foot + const Offset(13, 2), top + const Offset(17, 2), top + const Offset(12, 5), foot + const Offset(9, 4)]), fillP(dark))
      ..drawOval(_disc(top + const Offset(0, 3), 1.15), fillP(dark))
      ..drawOval(_disc(top, 1.15), fillP(shelfWood))
      ..drawOval(_disc(top, 0.95), strokeP(_gold, 1));
    final b = top + const Offset(-6, -1.5);
    for (final s in const [-1.0, 1.0]) {
      c.drawPath(_swoop(b, [(b + Offset(5 * s, -5), b + Offset(10 * s, -2.5)), (b + Offset(11 * s, 1), b + Offset(10 * s, 3)), (b + Offset(5 * s, 1), b + const Offset(0, 5))], close: true), fillP(_cream));
    }
    final g = top + const Offset(12, -1);
    c
      ..drawOval(Rect.fromCenter(center: g + const Offset(0, 2), width: 11, height: 5), fillP(_cream))
      ..drawPath(_poly([g + const Offset(-3.4, -7), g + const Offset(3.4, -7), g + const Offset(2.5, 2), g + const Offset(-2.5, 2)]), fillP(const Color(0xFFB5602F)))
      ..drawOval(Rect.fromCenter(center: g + const Offset(0, -7), width: 6.8, height: 2.6), fillP(const Color(0xFFD98A4A)));
  }

  void _smallMat(Canvas c) {
    const sea = Color(0xFF4F86AD);
    c
      ..drawPath(_flat(3.5, 4.9, 7.7, 8.3), fillP(sea))
      ..drawPath(_flat(3.75, 5.15, 7.45, 8.05), strokeP(_cream, 1.6));
    for (final x in const [4.4, 6.8]) {
      c.drawPath(_poly([roomAt(x - 0.45, 6.6), roomAt(x, 6.15), roomAt(x + 0.45, 6.6), roomAt(x, 7.05)]), fillP(_cream));
    }
  }

  void _tickMark(Canvas plain, Offset o) {
    final tick = Path()
      ..moveTo(o.dx - 2.8, o.dy)
      ..lineTo(o.dx - 0.8, o.dy + 2.4)
      ..lineTo(o.dx + 3.4, o.dy - 2.8);
    plain
      ..drawCircle(o, 4.7, Paint()..color = const Color(0xF2FFFAEC))
      ..drawPath(tick, strokeP(const Color(0xFF2F6B55), 2.2));
  }

  @override
  bool shouldRepaint(LibraryPainter old) => old.around != around || old.picked != picked || old.places.grown != places.grown || !listEquals(old.things, things);
}

/// The library's walls and floor going on past it.
class LibraryBeyond extends CustomPainter {
  final double night;
  final RoomLook look;
  const LibraryBeyond(this.night, this.look);
  @override
  void paint(Canvas plain, Size size) {
    plain.translate(roomSize.width, roomSize.height);
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    plain.clipPath(Path.combine(PathOperation.difference, Path()..addRect(const Rect.fromLTRB(-360, -352, 720, 704)), _poly([roomAt(0, 10), roomAt(0, 10, 8), roomAt(0, 0, 8), roomAt(10, 0, 8), roomAt(10, 0), roomAt(10, 10)])));
    plain.saveLayer(null, Paint()); // its edge is softened once, so no seam shows
    _libwalls(plain, c, look);
    if (night > 0.02) {
      plain.drawRect(const Rect.fromLTRB(-360, -352, 720, 704), Paint()
        ..blendMode = BlendMode.multiply
        ..color = _mix(Colors.white, const Color(0xFFB4B2D6), night));
      glow(plain, roomAt(1.0, 0.25, 8.3) + const Offset(0, 26), 120, const Color(0xFFFFC65A), 1.3 * night);
    }
    plain.restore();
  }

  @override
  bool shouldRepaint(LibraryBeyond old) => old.night != night || old.look != look;
}

void _libwalls(Canvas plain, CrayonCanvas c, RoomLook look) => countryShell(plain, c, country: look == RoomLook.reef, left: _wallBlue, right: _wallPale, floor: roomColors(look).boards, wash: look == RoomLook.reef ? const Color(0xFFE2C48E) : const Color(0xFFF7EBD2));

/// A brass storm lamp hanging from its handle at [top].
void _stormLamp(CrayonCanvas c, Offset top, double k, {required bool on}) {
  final plain = c.plain
    ..save()
    ..translate(top.dx, top.dy)
    ..scale(k);
  const brass = Color(0xFFC9973F), deep = Color(0xFF9A6A2C);
  if (on) glow(plain, const Offset(0, 24), 42, const Color(0xFFFFC24A), 1.5);
  c
    ..drawPath(_swoop(const Offset(-9, 20), [(const Offset(-11, 1), const Offset(0, 0)), (const Offset(11, 1), const Offset(9, 20))]), strokeP(deep, 1.5))
    ..drawPath(_poly(const [Offset(-3.5, 6), Offset(3.5, 6), Offset(6, 12), Offset(-6, 12)]), fillP(brass))
    ..drawPath(_swoop(const Offset(-5, 12), [(const Offset(-10, 22), const Offset(-5, 33)), (const Offset(0, 35), const Offset(5, 33)), (const Offset(10, 22), const Offset(5, 12))], close: true), fillP(on ? const Color(0xFFFFF0A8) : const Color(0xFFDDE8E2)))
    ..drawPath(_swoop(const Offset(0, 31), [(const Offset(-4.5, 25), const Offset(0, 18)), (const Offset(4.5, 25), const Offset(0, 31))], close: true), fillP(on ? const Color(0xFFF29B3A) : const Color(0xFFB9AFA0)))
    ..drawLine(const Offset(-9, 16), const Offset(-9, 34), strokeP(brass, 2.4))
    ..drawLine(const Offset(9, 16), const Offset(9, 34), strokeP(brass, 2.4))
    ..drawPath(_poly(const [Offset(-9, 33), Offset(9, 33), Offset(11, 42), Offset(-11, 42)]), fillP(brass));
  plain.restore();
}

/// A corner view with its own origin.
class _Iso {
  final Offset Function(double x, double y, [double z]) at;
  const _Iso(this.at);
  Path flat(double x0, double y0, double x1, double y1, [double z = 0]) => _poly([at(x0, y0, z), at(x1, y0, z), at(x1, y1, z), at(x0, y1, z)]);
  Path alongX(double y, double x0, double z0, double x1, double z1) => _poly([at(x0, y, z0), at(x1, y, z0), at(x1, y, z1), at(x0, y, z1)]);
  Path alongY(double x, double y0, double z0, double y1, double z1) => _poly([at(x, y0, z0), at(x, y1, z0), at(x, y1, z1), at(x, y0, z1)]);
  void box(Canvas c, double x0, double y0, double z0, double x1, double y1, double z1, Color color, {Color? top, Color? side}) => c
    ..drawPath(alongX(y1, x0, z0, x1, z1), fillP(color))
    ..drawPath(alongY(x1, y0, z0, y1, z1), fillP(side ?? _shade(color, 0.16)))
    ..drawPath(flat(x0, y0, x1, y1, z1), fillP(top ?? _tint(color)));
  Path archX(double y, double x0, double z0, double x1, double z1) => _arched((u, z) => at(u, y, z), x0, z0, x1, z1);
}

const _rm = _Iso(roomAt);

// ------------------------------------------------------------------ text on things

void _libword(Canvas plain, String s, Offset mid, double size, Color col, {double wide = 200, String font = 'Aref Ruqaa', int lines = 3, double tall = 1.3, double high = 1000}) {
  TextPainter make(double z) => TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: font, fontWeight: FontWeight.w700, fontSize: z, height: tall, color: col)), textDirection: TextDirection.rtl, textAlign: TextAlign.center, maxLines: lines)
    ..layout(maxWidth: wide);
  var z = size, p = make(z);
  // every word whole on its line
  bool broken(double z) => (lines == 1 ? [s] : s.split(' ')).any((w) => (TextPainter(text: TextSpan(text: w, style: TextStyle(fontFamily: font, fontWeight: FontWeight.w700, fontSize: z)), textDirection: TextDirection.rtl)..layout()).width > wide);
  while (z > 3 && (broken(z) || p.height > high)) {
    z -= 0.25;
    p = make(z);
  }
  p.paint(plain, mid - Offset(p.width / 2, p.height / 2));
}

/// Draws on a wall that runs along y (seen from its right) as on a page.
void _libonY(Canvas plain, Offset topLeft, void Function() draw) {
  plain
    ..save()
    ..transform((Matrix4.identity()..setEntry(1, 0, -8.7 / 17)..setEntry(0, 3, topLeft.dx)..setEntry(1, 3, topLeft.dy)).storage);
  draw();
  plain.restore();
}

/// The same on a wall that runs along x.
void _libonX(Canvas plain, Offset topLeft, void Function() draw) {
  plain
    ..save()
    ..transform((Matrix4.identity()..setEntry(1, 0, 8.7 / 17)..setEntry(0, 3, topLeft.dx)..setEntry(1, 3, topLeft.dy)).storage);
  draw();
  plain.restore();
}

Offset _lp(double x, double y, [double z = 0]) => roomAt(x, y, z) - roomAt(0, 0);
const _at0 = _Iso(_lp);

// --------------------------------------------------------------------- books

/// A cover drawn for a book: its name large, and one quiet mark.
void bookFace(Canvas plain, CrayonCanvas c, LibThing b, Size s) {
  final i = b.style, col = b.ink, k = s.width / 31, r = Offset.zero & s, pale = _tint(col, 0.55);
  c.drawPath(Path()..addRect(r), fillP(col));
  plain.drawRect(r, Paint()..color = col.withValues(alpha: 0.45));
  void frame(double by, Color f, double w) => plain.drawRect(r.deflate(by * k), strokeP(f, w * k));
  const gilt = Color(0xFFEBC66C);
  switch (b.type == LibType.course ? 2 : const [1, 0, 3, 4][i % 4]) {
    case 0: // a pasted plate
      frame(2, gilt, 0.7);
      final plate = Rect.fromLTWH(3.4 * k, s.height * 0.2, s.width - 6.8 * k, s.height * 0.44);
      c.drawPath(Path()..addRect(plate), fillP(_cream));
      plain.drawRect(plate, Paint()..color = _cream);
      plain.drawRect(plate.deflate(1.1 * k), strokeP(const Color(0xFFB98A3C), 0.5 * k));
      _libword(plain, b.title, plate.center, 11 * k, const Color(0xFF3B2A22), wide: plate.width - 3 * k, high: plate.height - 1.5 * k);
      c.drawCircle(Offset(s.width / 2, s.height * 0.81), 2.6 * k, fillP(gilt));
    case 1:
      frame(2, pale, 0.7);
      _libword(plain, b.title, Offset(s.width / 2, s.height * 0.38), 11.5 * k, _cream, wide: s.width - 8 * k);
      for (var j = 0; j < 3; j++) {
        c.drawCircle(Offset(s.width / 2 + (j - 1) * 5 * k, s.height * 0.82 - j * 1.6 * k), (1.2 + j * 0.5) * k, fillP(gilt));
      }
    case 2: // a band across
      final band = Rect.fromLTWH(0, s.height * 0.18, s.width, s.height * 0.56);
      c.drawPath(Path()..addRect(band), fillP(_shade(col, 0.22)));
      plain
        ..drawRect(band, Paint()..color = _shade(col, 0.22).withValues(alpha: 0.5))
        ..drawLine(band.topLeft, band.topRight, strokeP(gilt, 0.8 * k))
        ..drawLine(band.bottomLeft, band.bottomRight, strokeP(gilt, 0.8 * k));
      _libword(plain, b.title, band.center, 10.5 * k, _cream, wide: s.width - 9 * k, high: band.height + 2 * k);
      if (b.type == LibType.course) {
        for (var j = 0; j < 4; j++) {
          plain.drawArc(Rect.fromCenter(center: Offset(s.width, (6 + j * 9.6) * k), width: 6 * k, height: 3.4 * k), 1.6, 4.4, false, strokeP(const Color(0xFFD9DDE0), 1.1 * k));
        }
      }
    case 3: // an arch
      final a = Path()
        ..moveTo(3 * k, s.height - 3 * k)
        ..lineTo(3 * k, s.height * 0.3)
        ..quadraticBezierTo(4 * k, s.height * 0.1, s.width / 2, s.height * 0.06)
        ..quadraticBezierTo(s.width - 4 * k, s.height * 0.1, s.width - 3 * k, s.height * 0.3)
        ..lineTo(s.width - 3 * k, s.height - 3 * k)
        ..close();
      plain
        ..drawPath(a, Paint()..color = _shade(col, 0.16))
        ..drawPath(a, strokeP(gilt, 0.8 * k));
      _libword(plain, b.title, Offset(s.width / 2, s.height * 0.52), 11 * k, _cream, wide: s.width - 10 * k);
      sparkle(plain, Offset(s.width / 2, s.height * 0.22), 3 * k, gilt);
    case 4:
      frame(1.8, _cream, 0.6);
      _libword(plain, b.title, Offset(s.width / 2, s.height * 0.33), 11 * k, col.computeLuminance() > 0.3 ? const Color(0xFF3B2A22) : _cream, wide: s.width - 8 * k);
      final o = Offset(s.width / 2, s.height * 0.78);
      c
        ..drawPath(_swoop(o + Offset(-8 * k, 3 * k), [(o + Offset(0, -12 * k), o + Offset(8 * k, 3 * k))], close: true), fillP(pale))
        ..drawCircle(o + Offset(5 * k, -5 * k), 1.9 * k, fillP(gilt));
  }
  plain.drawRect(Rect.fromLTWH(s.width - 1.6 * k, 0, 1.6 * k, s.height), Paint()..color = const Color(0x33201510));
}

void _libstanding(Canvas plain, CrayonCanvas c, LibThing b) {
  _at0.box(c, 0, 0, 0, 0.16, bookWide, bookHigh, const Color(0xFFF3E7CC), side: b.ink, top: const Color(0xFFF8EFD9));
  _libonY(plain, _lp(0.16, bookWide, bookHigh), () => bookFace(plain, c, b, const Size(bookWide * 17, bookHigh * 17)));
}

/// What is finished stands by its back, with a _gold line or two.
void _libspine(Canvas plain, CrayonCanvas c, LibThing b, int i) {
  final h = 1.26 + (i * 5 % 4) * 0.08, col = _shade(b.ink, 0.06);
  _at0.box(c, 0, 0, 0, 0.5, 0.36, h, _shade(col, 0.1), side: col, top: const Color(0xFFF8EFD9));
  for (final z in [0.22, h - 0.3, if (i.isEven) h - 0.48]) {
    plain.drawLine(_lp(0.51, 0.04, z), _lp(0.51, 0.32, z), strokeP(const Color(0xFFEBC66C), 1.1));
  }
}

/// Open shelves against the left wall.
void _libcase(Canvas plain, CrayonCanvas c, double y0, double y1, List<(double, double)> rows) {
  final high = rows.last.$2 + 0.18;
  plain.drawPath(_rm.flat(0, y0 - 0.1, caseDeep + 0.5, y1 + 0.2).shift(const Offset(2, 3)), Paint()
    ..color = const Color(0x30352A40)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));
  _rm.box(c, 0, y0, 0, caseDeep, y1, high, _shade(shelfWood, 0.05), side: shelfWood, top: _tint(shelfWood, 0.3));
  for (final (a, b) in rows) {
    // the hollow, its floor, and the _shade at its top
    final hole = _rm.alongY(caseDeep, y0 + 0.16, a, y1 - 0.16, b);
    c.drawPath(hole, fillP(shelfDark));
    plain
      ..save()
      ..clipPath(hole);
    c
      ..drawPath(_rm.flat(0.1, y0, caseDeep, y1, a), fillP(_tint(shelfWood, 0.1)))
      ..drawPath(_rm.alongX(y0 + 0.16, 0, a, caseDeep, b), fillP(_shade(shelfWood, 0.3)));
    plain.drawPath(_rm.alongY(caseDeep, y0, b - 0.35, y1, b), Paint()..color = const Color(0x33241510));
    plain.restore();
  }
}

// ------------------------------------------------------------------- screens

/// What is on a screen: a small landscape of its own, and its name under it.
void screenFace(Canvas plain, CrayonCanvas c, LibThing b, Size s, {bool name = true, bool play = true, double go = 0}) {
  final i = b.scene, k = s.width / 32, r = Offset.zero & s, low = name ? s.height * 0.7 : s.height;
  const skies = [Color(0xFF5F9C82), Color(0xFF7AA9C4), Color(0xFF2F3E68), Color(0xFFD9738A)];
  c.drawPath(Path()..addRect(r), fillP(skies[i]));
  plain
    ..save()
    ..clipRect(r);
  plain.drawRect(r, Paint()..color = skies[i].withValues(alpha: 0.55));
  switch (i) {
    case 0: // a path that climbs to the sun
      plain.drawCircle(Offset(24.5 * k, (6 - go * 1.5) * k), 3.4 * k, Paint()..color = const Color(0xFFFFDC8A));
      c
        ..drawPath(_poly([Offset(0, low), Offset(10 * k, 6 * k), Offset(20 * k, low)]), fillP(const Color(0xFF4F8A6E)))
        ..drawPath(_poly([Offset(12 * k, low), Offset(23 * k, 9 * k), Offset(34 * k, low)]), fillP(const Color(0xFF427A60)));
      plain.drawPath(_swoop(Offset(6 * k, low), [(Offset(13 * k, low - 3 * k), Offset(9 * k, 11 * k))]), strokeP(const Color(0xFFF3DCA8), 1.5 * k));
    case 1: // an open book under an arch
      c.drawPath(_swoop(Offset(8 * k, low), [(Offset(8 * k, 2 * k), Offset(16 * k, 2 * k)), (Offset(24 * k, 2 * k), Offset(24 * k, low))], close: true), fillP(const Color(0xFFF6E6BF)));
      final o = Offset(16 * k, low - 3.5 * k);
      c
        ..drawPath(_swoop(o, [(o + Offset(-4 * k, -4 * k), o + Offset(-7 * k, -2.5 * k)), (o + Offset(-7 * k, 0), o + Offset(-6.6 * k, 2 * k)), (o + Offset(-4 * k, 0.5 * k), o + Offset(0, 2.6 * k))], close: true), fillP(Colors.white))
        ..drawPath(_swoop(o, [(o + Offset(4 * k, -4 * k), o + Offset(7 * k, -2.5 * k)), (o + Offset(7 * k, 0), o + Offset(6.6 * k, 2 * k)), (o + Offset(4 * k, 0.5 * k), o + Offset(0, 2.6 * k))], close: true), fillP(Colors.white));
    case 2: // planets
      c
        ..drawCircle(Offset(20 * k, 8 * k), 4.6 * k, fillP(const Color(0xFFE6A34F)))
        ..drawOval(Rect.fromCenter(center: Offset(20 * k, 8 * k), width: 15 * k, height: 3.6 * k), strokeP(const Color(0xFFF6DFA8), 1.1 * k))
        ..drawCircle(Offset(7.5 * k, 11 * k), 2.2 * k, fillP(const Color(0xFF8FC0C9)));
      for (final (x, y) in const [(4.0, 3.5), (12.0, 4.0), (28.5, 3.0), (27.5, 13.0), (13.0, 12.5)]) {
        plain.drawCircle(Offset(x * k, y * k), 0.6 * k, Paint()..color = const Color(0xFFFFF3C4));
      }
    case 3: // a cassette's two wheels
      final box = RRect.fromRectAndRadius(Rect.fromLTWH(5 * k, 3.4 * k, 22 * k, low - 6 * k), Radius.circular(3 * k));
      plain.drawRRect(box, Paint()..color = const Color(0xFF5A3040));
      for (final x in const [11.0, 21.0]) {
        c.drawCircle(Offset(x * k, 3.4 * k + (low - 6 * k) / 2), 2.6 * k, fillP(_cream));
      }
  }
  if (play) {
    final o = Offset(16 * k, low * 0.52);
    plain
      ..drawCircle(o, 3.9 * k, Paint()..color = const Color(0xD9FFFAEC))
      ..drawPath(_poly([o + Offset(-1.3 * k, -2 * k), o + Offset(2.1 * k, 0), o + Offset(-1.3 * k, 2 * k)]), Paint()..color = _kilim);
  }
  if (name) {
    plain.drawRect(Rect.fromLTRB(0, low, s.width, s.height), Paint()..color = const Color(0xFFFFF6E3));
    _libword(plain, b.title, Offset(s.width / 2, (low + s.height) / 2), 6.8 * k, const Color(0xFF3B2A22), wide: s.width - 2 * k, lines: 1, font: 'Marhey', tall: 1.1);
  }
  plain.restore();
}

/// A small wooden set standing on its foot; a list is three of them deep.
void _libmini(Canvas plain, CrayonCanvas c, LibThing b) {
  final i = b.scene, many = b.type == LibType.playlist || b.type == LibType.series;
  const w = 1.9, h = 1.62, z = 0.22;
  const body = [Color(0xFF6B4A38), Color(0xFF5A4A44), Color(0xFF4A4A58), Color(0xFF7A3F4C)];
  if (many) {
    for (final by in const [0.34, 0.17]) {
      _at0.box(c, by, 0.0 - by, z + by * 0.9, w + by, 0.3 - by, z + h + by * 0.9, _shade(body[i], 0.1 + by * 0.4));
    }
  }
  _at0.box(c, 0.55, 0.05, 0, 1.35, 0.5, z, _dark);
  _at0.box(c, 0, 0.1, z, w, 0.45, z + h, body[i]);
  _libonX(plain, _lp(0.1, 0.45, z + h - 0.1), () => screenFace(plain, c, b, const Size((w - 0.2) * 17, (h - 0.2) * 17)));
}

void _libstool(Canvas plain, CrayonCanvas c) {
  for (final (x, y) in const [(0.1, 0.1), (2.0, 0.1), (0.1, 1.1), (2.0, 1.1)]) {
    _at0.box(c, x, y, 0, x + 0.18, y + 0.18, 1.1, _dark);
  }
  _at0.box(c, 0, 0, 1.1, 2.3, 1.35, 1.35, _wood);
}

void _libcabinet(Canvas plain, CrayonCanvas c) {
  const x0 = 0.5, x1 = 6.6, y1 = 1.25, h = 1.5, body = Color(0xFF4F9A93);
  _rm.box(c, x0, 0, 0.2, x1, y1, h, body, top: const Color(0xFFD9A873));
  for (var i = 0; i < 3; i++) {
    final a = x0 + 0.15 + i * 2.0;
    c
      ..drawPath(_rm.alongX(y1, a, 0.38, a + 1.8, h - 0.2), fillP(_tint(body, 0.2)))
      ..drawCircle(roomAt(a + 0.9, y1, 0.85), 1.6, fillP(_gold));
  }
  for (final x in const [x0 + 0.1, x1 - 0.3]) {
    _rm.box(c, x, y1 - 0.25, 0, x + 0.2, y1, 0.2, _dark);
  }
}

/// The large screen on the wall; what's on now. Page 0 waits, the rest play.
void _libbig(Canvas plain, CrayonCanvas c, LibThing b) {
  const x0 = 1.85, x1 = 6.35, z0 = 3.95, z1 = 7.35;
  plain.drawPath(_rm.alongX(0, x0 - 0.1, z0 - 0.25, x1 + 0.2, z1).shift(const Offset(3, 4)), Paint()
    ..color = const Color(0x33352A40)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
  _rm.box(c, x0, 0, z0, x1, 0.22, z1, const Color(0xFF6B4A38));
  _libonX(plain, roomAt(x0 + 0.18, 0.22, z1 - 0.18), () {
    screenFace(plain, c, b, const Size((x1 - x0 - 0.36) * 17, (z1 - z0 - 0.36) * 17));
  });
}

// ------------------------------------------------------------------ the room

const _doorA = 7.15, _doorB = 9.25, _doorHigh = 4.9;

void _libshell(Canvas plain, CrayonCanvas c, RoomLook look) {
  plain
    ..save()
    ..clipPath(_poly(_reefEdge));
  _libwalls(plain, c, look);
  plain.restore();
  // where the lamp hangs
  c.drawLine(roomAt(1.0, 0, 8.45), roomAt(1.0, 0.3, 8.35), strokeP(_dark, 3));
  // the way back to the front room, and a glimpse of it
  c
    ..drawPath(_rm.archX(0, _doorA - 0.45, 0, _doorB + 0.45, _doorHigh + 0.5), fillP(const Color(0xFFF1D09E)))
    ..drawPath(_rm.archX(0, _doorA - 0.18, 0, _doorB + 0.18, _doorHigh + 0.22), fillP(_cream));
  final hole = _rm.archX(0, _doorA, 0, _doorB, _doorHigh);
  c.drawPath(hole, fillP(const Color(0xFFE5B985)));
  plain
    ..save()
    ..clipPath(hole)
    ..drawRect(hole.getBounds(), Paint()..shader = const RadialGradient(radius: 0.8, colors: [Color(0xFFFFE6A8), Color(0xFFE2AE74)]).createShader(hole.getBounds()));
  c
    ..drawPath(_rm.alongX(0, 7, 0, 9.4, 1.3), fillP(const Color(0xFFD9986A)))
    ..drawPath(_rm.alongX(0, 7.9, 0.5, 9.4, 1.6), fillP(const Color(0xFFB23A38)))
    ..drawPath(_rm.alongX(0, 8.2, 1.6, 8.75, 2.35), fillP(_cream));
  countryRose(plain, roomAt(8.45, 0, 1.0), 2.2, _cream);
  countryRose(plain, roomAt(8.95, 0, 1.15), 2.2, _cream);
  c.drawLine(roomAt(7.6, 0, 4.9), roomAt(7.6, 0, 4.1), strokeP(_dark, 1));
  c.drawCircle(roomAt(7.6, 0, 3.8), 3.4, fillP(const Color(0xFFFFD98A)));
  plain.restore();
  for (var i = 0; i < 9; i++) {
    final a = i / 8 * math.pi, m = (_doorA + _doorB) / 2, r = (_doorB - _doorA) / 2 + 0.3;
    plain.drawCircle(roomAt(m - math.cos(a) * r, 0, _doorHigh - r * 0.95 + math.sin(a) * r * 1.04), 1.6, Paint()..color = const [_kilim, _gold, _teal][i % 3]);
  }
}

void _libcarpet(Canvas plain, CrayonCanvas c) {
  const x0 = 3.6, x1 = 9.2, y0 = 4.8, y1 = 10.0;
  c
    ..drawPath(_rm.flat(x0, y0, x1, y1), fillP(const Color(0xFFB4463A)))
    ..drawPath(_rm.flat(x0 + 0.28, y0 + 0.28, x1 - 0.28, y1 - 0.28), strokeP(_gold, 1.8))
    ..drawPath(_rm.flat(x0 + 0.55, y0 + 0.55, x1 - 0.55, y1 - 0.55), fillP(const Color(0xFF2F6F72)));
  c.drawPath(_rm.flat(x0 + 0.95, y0 + 0.95, x1 - 0.95, y1 - 0.95), strokeP(const Color(0xFFE9D3A0), 1.6));
  for (var y = y0 + 0.1; y < y1; y += 0.26) {
    c
      ..drawLine(roomAt(x1, y), roomAt(x1 + 0.24, y), strokeP(_cream, 1.4))
      ..drawLine(roomAt(x0, y), roomAt(x0 - 0.24, y), strokeP(_cream, 1.4));
  }
}

/// A reading couch, turned to whoever comes in: its middle at (0, 0).
void _libseat(Canvas plain, CrayonCanvas c) {
  const cover = Color(0xFF5E8F6A);
  _at0.box(c, -1.55, -1.0, 0, 1.55, -0.68, 1.75, _shade(cover, 0.1), top: _tint(cover, 0.25));
  for (var i = 0; i < 2; i++) {
    final x = -1.45 + i * 1.5, a = _lp(x, -0.55, 0.75), b = _lp(x + 1.4, -0.55, 0.75), d = _lp(x + 1.38, -0.7, 1.85), e = _lp(x + 0.02, -0.7, 1.85);
    c.drawPath(_swoop(a, [(Offset.lerp(a, b, 0.5)! + const Offset(0, 2), b), (Offset.lerp(b, d, 0.5)! + const Offset(2.4, 0), d), (Offset.lerp(d, e, 0.5)! + const Offset(0, -2), e), (Offset.lerp(e, a, 0.5)! + const Offset(-2.4, 0), a)], close: true), fillP(i == 0 ? _cream : const Color(0xFFE2AC48)));
    countryRose(plain, Offset.lerp(a, d, 0.5)!, 3.4, i == 0 ? const Color(0xFFD2574E) : _cream);
  }
  _at0.box(c, -1.55, -0.62, 0.1, 1.55, 0.95, 0.75, cover, top: _tint(cover, 0.22));
  for (final (x, y) in const [(-1.1, 0.0), (0.0, 0.55), (1.1, 0.0)]) {
    countryRose(plain, _lp(x, y, 0.75), 3, _cream);
  }
  for (final x in const [-1.0, 0.0, 1.0]) {
    countryRose(plain, _lp(x, 0.95, 0.42), 2.7, const Color(0xFFF3E3B4));
  }
}

void _libplant(Canvas plain, CrayonCanvas c) {
  plain.drawOval(const Rect.fromLTRB(-14, -2, 16, 7), Paint()..color = const Color(0x33352A40));
  for (final (a, l, col) in const [(-2.5, 34.0, Color(0xFF4E8357)), (-0.6, 34.0, Color(0xFF4E8357)), (-2.05, 42.0, Color(0xFF6FA05C)), (-1.1, 42.0, Color(0xFF6FA05C)), (-1.57, 46.0, Color(0xFF8CBF70))]) {
    final e = const Offset(0, -18) + Offset(math.cos(a) * l, math.sin(a) * l), n = Offset(-math.sin(a), math.cos(a)) * l * 0.2, m = const Offset(0, -18) + (e - const Offset(0, -18)) * 0.55;
    c
      ..drawPath(_swoop(const Offset(0, -18), [(m - n, e), (m + n, const Offset(0, -18))], close: true), fillP(col))
      ..drawLine(const Offset(0, -18), Offset.lerp(const Offset(0, -18), e, 0.85)!, strokeP(_shade(col, 0.28), 1));
  }
  c
    ..drawPath(_poly(const [Offset(-11, -19), Offset(11, -19), Offset(8, 3), Offset(-8, 3)]), fillP(_clay))
    ..drawPath(_poly(const [Offset(-12.5, -22), Offset(12.5, -22), Offset(12, -16), Offset(-12, -16)]), fillP(_tint(_clay, 0.15)));
}

/// Three books left by the seat, on their sides.
void _libpile(Canvas plain, CrayonCanvas c) {
  for (final (i, (dx, dy)) in const [(0.0, 0.0), (0.08, -0.05), (-0.06, 0.06)].indexed) {
    _at0.box(c, -0.5 + dx, -0.4 + dy, i * 0.3, 0.55 + dx, 0.42 + dy, i * 0.3 + 0.28, const [Color(0xFF27496B), Color(0xFFC98A34), Color(0xFF9C4038)][i]);
  }
}

