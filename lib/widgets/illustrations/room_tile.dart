part of 'room.dart';

/// «تحت البلاطة»: one tile of the floor sits a hair askew, and what was put by
/// is under it. Here is the tile in the room, its lifting, and the floor seen
/// from close with the two tins in the hole.

/// What the close view shows.
enum TileStage { shut, mine, ours }

/// The three things, as the drawing knows them.
enum TinKindLook { cash, gold, shares }

/// What is in the open tin; only that is drawn in it.
typedef TinLook = ({bool cash, bool gold, bool few, bool shares});
const emptyTin = (cash: false, gold: false, few: true, shares: false);

const _tx = 7.5, _ty = 5.0, _tw = 1.25; // its square on the floor, one of the country house's own

/// A feast's low table stands by the tile's corner: it opens then without being
/// seen going up, so that it never goes through the table.
bool roomTileClear(Ambience a) => !(a.feast.ramadan || a.feast.sharing || a.season == SeasonalEvent.eidFitr || a.season == SeasonalEvent.ramadan || a.season == SeasonalEvent.lastTenNights);

/// The place to touch.
final roomTile = roomAt(_tx + _tw / 2, _ty + _tw / 2);

typedef _Face = Offset Function(double u, double v);

/// An old patterned cement tile; [f] says where its square lies.
void _oldTile(Canvas c, Canvas plain, _Face f, {double ink = 1}) {
  const cream = Color(0xFFF3E3C3), teal = Color(0xFF5E9C93), red = Color(0xFFB4553F), gold = Color(0xFFDDA544), navy = Color(0xFF3E5A6E);
  Path poly(List<(double, double)> p) => _poly([for (final (u, v) in p) f(u, v)]);
  Path ring(double r, {int n = 28, double cu = 0.5, double cv = 0.5, double from = 0, double to = math.pi * 2}) => _poly([for (var i = 0; i <= n; i++) f(cu + math.cos(from + (to - from) * i / n) * r, cv + math.sin(from + (to - from) * i / n) * r)]);
  Paint flat(Color x) => Paint()..color = x;
  c.drawPath(poly(const [(0, 0), (1, 0), (1, 1), (0, 1)]), fillP(cream));
  plain.save();
  plain.clipPath(poly(const [(0, 0), (1, 0), (1, 1), (0, 1)]));
  for (final (cu, cv) in const [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]) {
    plain
      ..drawPath(ring(0.34, cu: cu, cv: cv), flat(teal.withValues(alpha: 0.9)))
      ..drawPath(ring(0.24, cu: cu, cv: cv), flat(cream))
      ..drawPath(ring(0.17, cu: cu, cv: cv), flat(red.withValues(alpha: 0.9)));
  }
  plain.restore();
  // a star of eight petals
  for (var i = 0; i < 8; i++) {
    final a = i * math.pi / 4, long = i.isEven ? 0.36 : 0.27, w = i.isEven ? 0.24 : 0.2;
    (double, double) at(double t, double s) => (0.5 + math.cos(a + s) * t, 0.5 + math.sin(a + s) * t);
    plain.drawPath(poly([(0.5, 0.5), at(long * 0.55, w), at(long, 0), at(long * 0.55, -w)]), flat((i.isEven ? navy : gold).withValues(alpha: 0.92)));
  }
  plain
    ..drawPath(ring(0.095), flat(cream))
    ..drawPath(ring(0.055), flat(red));
  // worn by feet
  for (final (u, v, r) in const [(0.3, 0.22, 0.05), (0.72, 0.63, 0.07), (0.42, 0.8, 0.045), (0.85, 0.35, 0.04)]) {
    plain.drawPath(ring(r, cu: u, cv: v, n: 10), flat(const Color(0x40FFF3DC)));
  }
  c.drawPath(poly(const [(0, 0), (1, 0), (1, 1), (0, 1)]), strokeP(const Color(0xFF6E4630), 1.5 * ink));
}

/// The tile in the room, [t] of the way up: shut, it sits a hair askew with a
/// dark line round it.
void _tileInRoom(Canvas c, Canvas plain, [double t = 0]) {
  if (t < 0.02) {
    plain.drawPath(_flat(_tx - 0.03, _ty - 0.03, _tx + _tw + 0.03, _ty + _tw + 0.05), Paint()..color = const Color(0x8A3E2417));
    _oldTile(c, plain, (u, v) => roomAt(_tx + 0.03 + u * (_tw - 0.05) + v * 0.015, _ty + 0.03 + v * (_tw - 0.05) - u * 0.02, 0.05));
    return;
  }
  // the hole, its two far sides and what's in it
  final hole = _flat(_tx, _ty, _tx + _tw, _ty + _tw);
  c.drawPath(hole, fillP(const Color(0xFF5A3A28)));
  plain
    ..save()
    ..clipPath(hole);
  c
    ..drawPath(_alongX(_ty, _tx, -0.8, _tx + _tw, 0), fillP(const Color(0xFF8A5C3E)))
    ..drawPath(_alongY(_tx, _ty, -0.8, _ty + _tw, 0), fillP(const Color(0xFF744A31)));
  plain.restore();
  plain
    ..save()
    ..clipPath(Path()..addPolygon([roomAt(_tx, _ty + _tw), roomAt(_tx, _ty + _tw) + const Offset(0, -60), roomAt(_tx + _tw, _ty) + const Offset(0, -60), roomAt(_tx + _tw, _ty), roomAt(_tx + _tw, _ty + _tw)], true));
  _box(c, _tx + 0.16, _ty + 0.5, -0.5, _tx + 0.66, _ty + 1.1, 0.05, const Color(0xFFB8413A));
  final o = roomAt(_tx + 0.86, _ty + 0.5, 0.05);
  c
    ..drawOval(_disc(o + const Offset(0, 4), 0.33), fillP(_shade(const Color(0xFF3F6F9E))))
    ..drawOval(_disc(o, 0.33), fillP(const Color(0xFF5B8FB8)))
    ..drawOval(_disc(o, 0.2), strokeP(_cream, 1));
  plain.restore();
  // the tile stands on its far side
  final a = t * 1.25;
  _oldTile(c, plain, (u, v) => roomAt(_tx + u * _tw, _ty + v * _tw * math.cos(a), v * _tw * math.sin(a)));
}

/// The tile going up, over the still room.
class TileLiftPainter extends CustomPainter {
  final double lift, night;
  const TileLiftPainter(this.lift, this.night);

  @override
  void paint(Canvas canvas, Size size) {
    if (lift < 0.02) return;
    canvas
      ..save()
      ..scale(size.width / roomSize.width)
      ..saveLayer(Rect.fromCenter(center: roomTile, width: 110, height: 130), Paint());
    _tileInRoom(CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), canvas, lift);
    // the room's own dusk, on this too
    if (night > 0.02) {
      canvas.drawRect(Rect.fromCenter(center: roomTile, width: 110, height: 130), Paint()
        ..blendMode = BlendMode.srcATop
        ..color = const Color(0xFF3A3768).withValues(alpha: 0.28 * night));
    }
    canvas
      ..restore()
      ..restore();
  }

  @override
  bool shouldRepaint(TileLiftPainter old) => old.lift != lift || old.night != night;
}

// ------------------------------------------------------------ seen from close

/// The floor from close, with the hole under the tile. Everything is set out in
/// a box [wide] wide and [deep] deep, from the top left; [unit] is how big that
/// is on the screen, smaller where the page leaves the floor little room.
class TileScenePainter extends CustomPainter {
  final RoomLook look;
  final TileStage stage;
  final double night, unit;
  final double lid; // 0 shut, 1 open
  final TinLook tin;
  final String label; // on the lid of the house's tin
  final TinKindLook? falls; // what was just put in, on its way down
  final double fell; // 0 to 1
  final bool blind; // the cat has its eyes shut
  const TileScenePainter({required this.look, required this.stage, required this.unit, this.night = 0, this.lid = 1, this.tin = emptyTin, this.label = '', this.falls, this.fell = 1, this.blind = false});

  static double fit(Size size, double edge) => math.min(size.width / wide, math.max(edge, 120) / deep);

  /// Where the cat can be stroked, and the names are written.
  static const cat = Rect.fromLTRB(0, 24, 64, 104), mineAt = Offset(66, 166), oursAt = Offset(178, 103);

  static const wide = 216.0, deep = 197.0, _k = 67.2, _h = 34.4;
  static const _o = Offset(109, 86);
  static Offset d(double x, double y, [double z = 0]) => _o + Offset((x - y) * _k, (x + y) * _h - z * _k);

  static Path _q(double x0, double y0, double x1, double y1, [double z = 0]) => _poly([d(x0, y0, z), d(x1, y0, z), d(x1, y1, z), d(x0, y1, z)]);
  static Path _ax(double y, double x0, double z0, double x1, double z1) => _poly([d(x0, y, z0), d(x1, y, z0), d(x1, y, z1), d(x0, y, z1)]);
  static Path _ay(double x, double y0, double z0, double y1, double z1) => _poly([d(x, y0, z0), d(x, y1, z0), d(x, y1, z1), d(x, y0, z1)]);
  static Rect _ring(Offset at, double r) => Rect.fromCenter(center: at, width: r * 190, height: r * 97.3);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(unit);
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    _floor(c, canvas);
    _rugEdge(c, canvas);
    canvas
      ..save()
      ..translate(226, -16)
      ..scale(-1, 1);
    _cat(c, canvas);
    canvas.restore();
    _hole(c, canvas);
    switch (stage) {
      case TileStage.mine:
        _mine(c, canvas);
      case TileStage.ours:
        final t = Curves.easeInOutCubic.transform(lid);
        if (t > 0.6) _roundLid(c, canvas, t);
        _ours(c, canvas);
        if (t <= 0.6) _roundLid(c, canvas, t);
      case TileStage.shut:
        _both(c, canvas);
    }
    _light(canvas, size / unit);
    canvas.restore();
  }

  void _floor(Canvas c, Canvas plain) {
    final reef = look == RoomLook.reef, base = roomColors(look).boards;
    const all = Rect.fromLTRB(-10, -10, 420, 420);
    plain.drawRect(all, Paint()..color = _mix(const Color(0xFFFFFBF2), base, 0.55));
    c.drawRect(all, fillP(base));
    plain.drawRect(all, Paint()..color = base.withValues(alpha: 0.55));
    final pen = strokeP(reef ? const Color(0x80935334) : const Color(0x73946038), 1.3);
    if (reef) {
      for (final (i, j) in const [(-1, 1), (1, -2), (2, 0), (-2, -1), (0, -1), (1, 1), (-3, 1), (-1, -2)]) {
        plain.drawPath(_q(i * 1.25, j * 1.25, (i + 1) * 1.25, (j + 1) * 1.25), Paint()..color = const Color(0x42BF7650));
      }
    }
    for (var i = -5; i < 7; i++) {
      c.drawLine(d(-6, i * 1.25), d(9, i * 1.25), pen);
      if (reef) c.drawLine(d(i * 1.25, -6), d(i * 1.25, 9), pen);
      if (!reef) {
        final x = (i * 2.9) % 4 - 1.6;
        c
          ..drawLine(d(x, i * 1.25), d(x, (i + 1) * 1.25), pen)
          ..drawLine(d(-6, (i + 0.5) * 1.25), d(9, (i + 0.5) * 1.25), pen);
      }
    }
  }

  /// The round rug of the room comes in at the top.
  void _rugEdge(Canvas c, Canvas plain) {
    const mid = Offset(66, -16);
    final reef = look == RoomLook.reef;
    final rings = reef ? [(1.0, _straw), (0.86, _kilim), (0.72, _cream), (0.5, _straw)] : [(1.0, roomColors(look).seat), (0.8, _cream), (0.6, _tint(_gold))];
    plain.drawOval(Rect.fromCenter(center: mid + const Offset(1, 4), width: 232, height: 118), Paint()
      ..color = const Color(0x38301810)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    for (final (r, col) in rings) {
      c.drawOval(Rect.fromCenter(center: mid, width: 228 * r, height: 116 * r), fillP(col));
    }
    for (var i = 1; i < 14; i++) {
      final a = i * math.pi / 14, dir = Offset(math.cos(a) * 114, math.sin(a) * 58);
      if (reef) {
        c.drawLine(mid + dir * 0.9, mid + dir * 0.985, strokeP(const Color(0xFFA57C3C), 1.2));
        final e = math.pi / 38;
        if (i.isOdd) c.drawPath(_poly([mid + dir * 0.71, mid + Offset(math.cos(a + e) * 114, math.sin(a + e) * 58) * 0.56, mid + Offset(math.cos(a - e) * 114, math.sin(a - e) * 58) * 0.56]), fillP(i % 4 == 1 ? _kilim : _teal));
      } else if (i.isOdd) {
        c.drawCircle(mid + dir * 0.7, 2.4, fillP(_green));
      }
    }
  }

  void _hole(Canvas c, Canvas plain) {
    // the tile, laid down beside it
    _Face lay(double z) => (u, v) => d(-1.1 + u * 1.2 - v * 0.1, 0.2 + v * 1.2 + u * 0.1, z);
    final low = lay(0), up = lay(0.085);
    plain.drawPath(_poly([low(0, 0), low(1, 0), low(1, 1), low(0, 1)]).shift(const Offset(2, 3.5)), Paint()
      ..color = const Color(0x55301810)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.4));
    c
      ..drawPath(_poly([low(0, 1), low(1, 1), up(1, 1), up(0, 1)]), fillP(const Color(0xFFC9A888)))
      ..drawPath(_poly([low(1, 0), low(1, 1), up(1, 1), up(1, 0)]), fillP(const Color(0xFFAF8C6E)));
    _oldTile(c, plain, up);

    const w = 1.25;
    final hole = _q(0, 0, w, w);
    c.drawPath(hole, fillP(const Color(0xFF5B3B29)));
    plain
      ..save()
      ..clipPath(hole);
    c
      ..drawPath(_ax(0, 0, -0.62, w, 0), fillP(const Color(0xFF9A6A48)))
      ..drawPath(_ay(0, 0, -0.62, w, 0), fillP(const Color(0xFF7E5338)))
      ..drawPath(_q(0, 0, w, w, -0.62), fillP(const Color(0xFF6B4730)));
    // the edge of the floor, in light
    plain
      ..drawPath(_ax(0, 0, -0.07, w, 0), Paint()..color = const Color(0xFFD7AC83))
      ..drawPath(_ay(0, 0, -0.07, w, 0), Paint()..color = const Color(0xFFBB8C66));
    plain.restore();
    c.drawPath(hole, strokeP(const Color(0xFF4A2C1C), 1.8));
    // crumbs of old plaster
    for (final (x, y, r) in const [(1.36, 0.5, 1.6), (1.4, 0.62, 1.1), (0.55, 1.36, 1.5), (0.7, 1.4, 1.0), (1.33, 0.9, 1.0)]) {
      plain.drawCircle(d(x, y), r, Paint()..color = const Color(0xFFF0DDBF));
    }
  }

  /// What is in the hole may stand out of it, and never through the floor.
  void _inHole(Canvas plain, VoidCallback draw) {
    plain
      ..save()
      ..clipPath(_poly([d(0, 1.25), d(0, 1.25) + const Offset(0, -200), d(1.25, 0) + const Offset(60, -200), d(1.25, 0) + const Offset(60, 0), d(1.25, 0), d(1.25, 1.25)]));
    draw();
    plain.restore();
  }

  static const _tinRed = Color(0xFFB5443B), _tinBlue = Color(0xFF4C7FA8);

  // ---------------------------------------------------------------- the tins

  void _shutBox(Canvas c, Canvas plain, double x0, double y0, double x1, double y1, double z0, double z1) {
    c
      ..drawPath(_ax(y1, x0, z0, x1, z1), fillP(_tinRed))
      ..drawPath(_ay(x1, y0, z0, y1, z1), fillP(_shade(_tinRed, 0.2)))
      ..drawPath(_q(x0, y0, x1, y1, z1), fillP(_tint(_tinRed, 0.14)));
    final w = (x1 - x0), h = (y1 - y0);
    c.drawPath(_q(x0 + w * 0.1, y0 + h * 0.08, x1 - w * 0.1, y1 - h * 0.08, z1), strokeP(_gold, 1.3));
    countryRose(plain, d((x0 + x1) / 2, (y0 + y1) / 2, z1), 5.2, _cream);
    // the lid's rim and its clasp
    c
      ..drawLine(d(x0, y1, z1 - 0.09), d(x1, y1, z1 - 0.09), strokeP(_gold, 1.3))
      ..drawLine(d(x1, y1, z1 - 0.09), d(x1, y0, z1 - 0.09), strokeP(_gold, 1.3));
    final k = d(x0 + w * 0.5, y1, z1 - 0.1);
    c.drawPath(_poly([k + const Offset(-3.4, -5), k + const Offset(3, -1.8), k + const Offset(3, 5), k + const Offset(-3.4, 1.8)]), fillP(_gold));
  }

  void _shutRound(Canvas c, Canvas plain, Offset top, double r, double high) {
    final e = _ring(top, r);
    final side = Path()
      ..moveTo(e.left, top.dy)
      ..lineTo(e.left, top.dy + high)
      ..arcTo(e.shift(Offset(0, high)), math.pi, -math.pi, false)
      ..lineTo(e.right, top.dy)
      ..close();
    c
      ..drawPath(side, fillP(_shade(_tinBlue, 0.14)))
      ..drawOval(e, fillP(_tint(_tinBlue, 0.12)))
      ..drawOval(_ring(top, r * 0.82), strokeP(_gold, 1.3))
      ..drawOval(_ring(top, r * 0.5), fillP(_cream));
    for (var i = 0; i < 10; i++) {
      final a = i * math.pi / 5;
      countryRose(plain, top + Offset(math.cos(a) * r * 62.5, math.sin(a) * r * 32), 2.1, i.isEven ? const Color(0xFFF3C7B4) : _cream);
    }
    heartMark(c, top + const Offset(0, 1), 5.2, const Color(0xFFC4564A));
    c.drawArc(e.shift(const Offset(0, 6)), 0.05, math.pi - 0.1, false, strokeP(_gold, 1.3));
  }

  void _both(Canvas c, Canvas plain) => _inHole(plain, () {
        _soft(plain, _q(0.1, 0.1, 1.2, 1.2, -0.6));
        _shutRound(c, plain, d(0.86, 0.36, -0.02), 0.33, 26);
        _shutBox(c, plain, 0.1, 0.52, 0.72, 1.14, -0.6, 0.02);
      });

  void _soft(Canvas plain, Path p) => plain.drawPath(
      p,
      Paint()
        ..color = const Color(0x55200F08)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));

  void _mine(Canvas c, Canvas plain) => _inHole(plain, () {
        const x0 = 0.1, y0 = 0.14, x1 = 1.17, y1 = 1.13, z = 0.03, deep = -0.34;
        // the lid on its hinge: from lying on the box to standing open behind it
        final turn = Curves.easeInOutCubic.transform(lid) * 1.87, lies = turn < 0.7;
        const long = y1 - y0;
        Offset top(double u, double v) => d(x0 + u * (x1 - x0), y0 + math.cos(turn) * v * long * 0.9, z + math.sin(turn) * v * long * 0.9);
        void drawLid() {
          final rim = Offset(3.5, -1.8) * (lies ? 0.0 : 1.0);
          c.drawPath(_poly([top(0, 0), top(1, 0), top(1, 1), top(0, 1)]), fillP(lies ? _tint(_tinRed, 0.14) : const Color(0xFFD9B98A)));
          c.drawPath(_poly([top(0.05, 0.07), top(0.95, 0.07), top(0.95, 0.93), top(0.05, 0.93)]), strokeP(lies ? _gold : const Color(0xFFA97F4E), 1.2));
          if (lies) {
            countryRose(plain, top(0.5, 0.5), 7, _cream);
            c.drawPath(_poly([top(0, 1), top(1, 1), top(1, 1) + const Offset(0, 5), top(0, 1) + const Offset(0, 5)]), fillP(_tinRed));
          } else {
            c
              ..drawPath(_poly([top(1, 0), top(1, 1), top(1, 1) + rim, top(1, 0) + rim]), fillP(_shade(_tinRed, 0.2)))
              ..drawPath(_poly([top(0, 1), top(1, 1), top(1, 1) + rim, top(0, 1) + rim]), fillP(_tinRed));
          }
        }

        if (!lies) drawLid();
        // the outside, then the inside
        c
          ..drawPath(_ax(y1, x0, -0.62, x1, z), fillP(_tinRed))
          ..drawPath(_ay(x1, y0, -0.62, y1, z), fillP(_shade(_tinRed, 0.2)))
          ..drawPath(_q(x0, y0, x1, y1, z), fillP(const Color(0xFFCBA573)));
        final mouth = _q(x0 + 0.04, y0 + 0.04, x1 - 0.04, y1 - 0.04, z);
        plain
          ..save()
          ..clipPath(mouth);
        c
          ..drawPath(_ax(y0 + 0.04, x0, deep, x1, z), fillP(const Color(0xFFB88E5C)))
          ..drawPath(_ay(x0 + 0.04, y0, deep, y1, z), fillP(const Color(0xFF9C7447)))
          ..drawPath(_q(x0, y0, x1, y1, deep), fillP(const Color(0xFF8D4A58)));
        plain.restore();
        // what's inside: the front of the box stands before it
        plain
          ..save()
          ..clipPath(_poly([d(x0 + 0.04, y1 - 0.04, z), d(x0 + 0.04, y1 - 0.04, z) + const Offset(0, -120), d(x1 - 0.04, y0 + 0.04, z) + const Offset(0, -120), d(x1 - 0.04, y0 + 0.04, z), d(x1 - 0.04, y1 - 0.04, z)]));
        if (tin.shares) sharePapers(c, plain, d(0.86, 0.33, -0.1) + _drop(TinKindLook.shares), 1.14);
        if (tin.cash) cashBundle(c, plain, d(0.37, 0.66, -0.06) + _drop(TinKindLook.cash), 1.12);
        if (tin.gold) goldOnCloth(c, plain, d(0.85, 0.85, 0.02) + _drop(TinKindLook.gold), 1.12, few: tin.few);
        plain.restore();
        c
          ..drawLine(d(x0, y1, z), d(x1, y1, z), strokeP(_gold, 2))
          ..drawLine(d(x1, y1, z), d(x1, y0, z), strokeP(_gold, 2));
        if (lies) drawLid();
      });

  /// Where [k] is on its way down into the tin, with a small bounce.
  Offset _drop(TinKindLook k) => falls != k ? Offset.zero : Offset(0, -74 * (1 - Curves.bounceOut.transform(fell)));

  /// The round lid: lifted off the tin, and left leaning behind it.
  void _roundLid(Canvas c, Canvas plain, double t) {
    final on = d(0.63, 0.63, 0.1);
    double go(double a, double b) => a + (b - a) * t;
    final at = Offset.lerp(on, const Offset(170, 76), t)! + Offset(0, -26 * math.sin(t * math.pi)), a = go(55, 45), b = go(28.3, 37), lean = go(0, 16);
    Path ring(double k) => _poly([for (var i = 0; i < 40; i++) at + Offset(math.cos(i * math.pi / 20) * a * k, math.sin(i * math.pi / 20) * b * k + math.cos(i * math.pi / 20) * lean * k)]);
    c
      ..drawPath(ring(1).shift(Offset(go(0, 3), go(4, -1.5))), fillP(_shade(_tinBlue, 0.2)))
      ..drawPath(ring(1), fillP(_tint(_tinBlue, 0.12)))
      ..drawPath(ring(0.84), strokeP(_gold, 1.4));
    for (var i = 0; i < 12; i++) {
      final r = i * math.pi / 6;
      countryRose(plain, at + Offset(math.cos(r) * a * 0.69, (math.sin(r) * b + math.cos(r) * lean) * 0.69), 2.8, i.isEven ? const Color(0xFFF3C7B4) : _cream);
    }
    if (label.trim().isEmpty) return heartMark(c, at + const Offset(0, 1), 8, const Color(0xFFC4564A));
    // a paper stuck on it: what it's for
    plain
      ..save()
      ..translate(at.dx, at.dy)
      ..transform(Float64List.fromList([1, lean / 44.5, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]));
    c.drawRect(const Rect.fromLTRB(-27, -9.5, 27, 9.5), fillP(const Color(0xFFFFF8E6)));
    final ar = RegExp(r'[\u0600-\u06FF]').hasMatch(label);
    final w = TextPainter(text: TextSpan(text: label, style: TextStyle(fontFamily: ar ? 'Aref Ruqaa' : 'Caveat', fontSize: 12.5, fontWeight: FontWeight.w700, color: const Color(0xFF2A3350))), textDirection: ar ? TextDirection.rtl : TextDirection.ltr, maxLines: 1)..layout();
    plain.scale(math.min(1, 49 / w.width));
    w.paint(plain, Offset(-w.width / 2, -w.height / 2 - 0.5));
    w.dispose();
    plain.restore();
  }

  void _ours(Canvas c, Canvas plain) => _inHole(plain, () {
        final top = d(0.63, 0.63, 0.05);
        const r = 0.57, high = 40.0;
        final e = _ring(top, r);
        final side = Path()
          ..moveTo(e.left, top.dy)
          ..lineTo(e.left, top.dy + high)
          ..arcTo(e.shift(const Offset(0, high)), math.pi, -math.pi, false)
          ..lineTo(e.right, top.dy)
          ..close();
        c
          ..drawPath(side, fillP(_shade(_tinBlue, 0.1)))
          ..drawOval(e, fillP(const Color(0xFFD9DEE0)));
        final mouth = Path()..addOval(_ring(top, r * 0.94));
        plain
          ..save()
          ..clipPath(mouth);
        c
          ..drawOval(_ring(top, r * 0.94), fillP(const Color(0xFFAEB9BE)))
          ..drawOval(_ring(top + const Offset(0, 17), r * 0.94), fillP(_cream));
        plain.restore();
        plain
          ..save()
          ..clipPath(Path.combine(PathOperation.union, mouth, Path()..addRect(Rect.fromLTRB(e.left, 0, e.right, top.dy))));
        if (tin.shares) sharePapers(c, plain, top + const Offset(10, 8) + _drop(TinKindLook.shares), 0.96);
        if (tin.cash) cashBundle(c, plain, top + const Offset(-21, 4) + _drop(TinKindLook.cash), 1.0, tied: const Color(0xFF8C6A9C));
        if (tin.gold) goldOnCloth(c, plain, top + const Offset(19, 9) + _drop(TinKindLook.gold), 0.98, cloth: const Color(0xFF6E9A84), few: tin.few);
        plain.restore();
        c.drawArc(e, 0.02, math.pi - 0.04, false, strokeP(_gold, 2));
      });

  // ----------------------------------------------------------------- the cat

  /// It came to see what's under there, and tells nobody.
  void _cat(Canvas c, Canvas plain) {
    const fur = Color(0xFFE0934F), stripe = Color(0xFFA85F2E);
    const at = Offset(194, 62); // the head
    plain.drawOval(const Rect.fromLTRB(166, 84, 240, 108), Paint()
      ..color = const Color(0x3A301810)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    // the body goes out of the picture
    c.drawPath(
        Path()
          ..moveTo(177, 96)
          ..cubicTo(170, 66, 192, 44, 226, 42)
          ..lineTo(232, 104)
          ..lineTo(186, 104)
          ..close(),
        fillP(fur));
    for (final (x, y) in const [(213.0, 46.0), (207.0, 50.0)]) {
      c.drawLine(Offset(x, y), Offset(x + 4, y + 12), strokeP(stripe, 3));
    }
    for (final x in const [180.0, 194.0]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 100), width: 15, height: 9.5), fillP(_tint(fur, 0.3)));
      c.drawLine(Offset(x - 1.5, 101), Offset(x - 1.5, 104), strokeP(stripe, 1));
      c.drawLine(Offset(x + 2.5, 101), Offset(x + 2.5, 104), strokeP(stripe, 1));
    }
    c
      ..drawPath(_poly([at + const Offset(-21, -5), at + const Offset(-21, -27), at + const Offset(-5, -17)]), fillP(fur))
      ..drawPath(_poly([at + const Offset(21, -7), at + const Offset(18, -28), at + const Offset(4, -18)]), fillP(fur))
      ..drawOval(Rect.fromCenter(center: at, width: 47, height: 38), fillP(_tint(fur, 0.12)));
    plain
      ..drawPath(_poly([at + const Offset(-18, -11), at + const Offset(-18.5, -21), at + const Offset(-10, -16)]), Paint()..color = const Color(0xFFF0B9A0))
      ..drawPath(_poly([at + const Offset(16, -12), at + const Offset(15.5, -22), at + const Offset(8.5, -17)]), Paint()..color = const Color(0xFFF0B9A0));
    for (final x in const [-5.0, 0.0, 5.0]) {
      c.drawLine(at + Offset(x, -17.5), at + Offset(x * 0.8, -11), strokeP(stripe, 2));
    }
    // it looks down at the hole
    for (final x in const [-11.0, 7.0]) {
      if (blind) {
        c.drawArc(Rect.fromCenter(center: at + Offset(x, -3), width: 9.8, height: 8), math.pi * 0.08, math.pi * 0.84, false, strokeP(const Color(0xFF4A2E1E), 1.6));
        continue;
      }
      plain
        ..drawOval(Rect.fromCenter(center: at + Offset(x, -1), width: 9.4, height: 9.8), Paint()..color = const Color(0xFFFDF6DD))
        ..drawOval(Rect.fromCenter(center: at + Offset(x - 1.3, 0.8), width: 6, height: 7), Paint()..color = const Color(0xFF3B2A22))
        ..drawCircle(at + Offset(x - 2.3, -1), 1.1, Paint()..color = Colors.white);
      c.drawArc(Rect.fromCenter(center: at + Offset(x, -1), width: 9.8, height: 10.2), math.pi * 1.05, math.pi * 0.9, false, strokeP(const Color(0xFF4A2E1E), 1.4));
    }
    final n = at + const Offset(-3, 7);
    plain.drawPath(_poly([n + const Offset(-2.6, -1.6), n + const Offset(2.6, -1.6), n + const Offset(0, 1.6)]), Paint()..color = const Color(0xFFC05B5B));
    c
      ..drawArc(Rect.fromCenter(center: n + const Offset(-2.6, 2.4), width: 5.2, height: 4), 0.1, math.pi - 0.5, false, strokeP(const Color(0xFF4A2E1E), 1.1))
      ..drawArc(Rect.fromCenter(center: n + const Offset(2.6, 2.4), width: 5.2, height: 4), 0.4, math.pi - 0.5, false, strokeP(const Color(0xFF4A2E1E), 1.1));
    for (final (x, y, dx, dy) in const [(-15.0, 6.0, -13.0, -1.5), (-15.0, 9.0, -12.0, 2.5), (11.0, 6.0, 13.0, -2.0), (11.0, 9.0, 12.0, 2.0)]) {
      c.drawLine(at + Offset(x, y), at + Offset(x + dx, y + dy), strokeP(const Color(0xFFFFF3DC), 0.9));
    }
  }

  void _light(Canvas plain, Size s) {
    if (night < 0.02) return;
    plain.drawRect(
        Offset.zero & s,
        Paint()
          ..blendMode = BlendMode.multiply
          ..color = _mix(Colors.white, const Color(0xFFC2C0DE), night));
    glow(plain, d(0.5, 0.2), 130, const Color(0xFFFFC65A), 0.75 * night);
  }

  @override
  bool shouldRepaint(TileScenePainter old) => old.stage != stage || old.look != look || old.night != night || old.unit != unit || old.lid != lid || old.tin != tin || old.label != label || old.falls != falls || old.fell != fell || old.blind != blind;
}

// ------------------------------------------------------------------ the things

/// Notes of nobody's money, a few bundles tied with string. [at] is the middle.
void cashBundle(Canvas c, Canvas plain, Offset at, double k, {Color tied = const Color(0xFFB5443B)}) {
  Offset p(double x, double y, [double up = 0]) => at + Offset((x - y) * 1.0 * k, (x + y) * 0.512 * k - up * k);
  void bundle(double dx, double dy, double up, Color col, {double turn = 0}) {
    Offset q(double x, double y, double z) {
      final a = turn, xx = x * math.cos(a) - y * math.sin(a), yy = x * math.sin(a) + y * math.cos(a);
      return p(dx + xx, dy + yy, up + z);
    }

    const l = 20.0, w = 9.5, h = 6.5;
    c
      ..drawPath(_poly([q(-l, w, 0), q(l, w, 0), q(l, w, h), q(-l, w, h)]), fillP(const Color(0xFFF1E9D2)))
      ..drawPath(_poly([q(l, -w, 0), q(l, w, 0), q(l, w, h), q(l, -w, h)]), fillP(const Color(0xFFDDD2B6)));
    for (final z in const [2.0, 4.2]) {
      plain
        ..drawLine(q(-l, w, z), q(l, w, z), strokeP(const Color(0x88A08E68), 0.6))
        ..drawLine(q(l, -w, z), q(l, w, z), strokeP(const Color(0x88A08E68), 0.6));
    }
    c
      ..drawPath(_poly([q(-l, -w, h), q(l, -w, h), q(l, w, h), q(-l, w, h)]), fillP(col))
      ..drawPath(_poly([q(-l + 3, -w + 2.4, h), q(l - 3, -w + 2.4, h), q(l - 3, w - 2.4, h), q(-l + 3, w - 2.4, h)]), strokeP(_tint(col, 0.55), 0.9));
    for (final x in const [-11.5, 11.5]) {
      plain.drawPath(_poly([for (var i = 0; i < 12; i++) q(x + math.cos(i * math.pi / 6) * 4, math.sin(i * math.pi / 6) * 4, h)]), Paint()..color = _tint(col, 0.55));
    }
    // the string round the middle
    c
      ..drawPath(_poly([q(-2, -w, h), q(2, -w, h), q(2, w, h), q(-2, w, h)]), fillP(tied))
      ..drawPath(_poly([q(-2, w, 0), q(2, w, 0), q(2, w, h), q(-2, w, h)]), fillP(_shade(tied, 0.15)));
  }

  bundle(-1, 1, -3, const Color(0xFF7FA58B), turn: 0.16);
  bundle(1, -1, 5, const Color(0xFF8FB39A), turn: -0.1);
}

/// Bangles, a pound and a ring on a folded cloth.
void goldOnCloth(Canvas c, Canvas plain, Offset at, double k, {Color cloth = const Color(0xFF41608C), bool few = false}) {
  Offset p(double x, double y) => at + Offset(x, y) * k;
  const gold = Color(0xFFEDB73C), deep = Color(0xFF9C6416), shine = Color(0xFFFFF0B0);
  c.drawPath(_swoop(p(-25, 1), [(p(-16, -12), p(0, -13)), (p(17, -12), p(25, 0)), (p(15, 12), p(1, 13)), (p(-15, 12), p(-25, 1))], close: true), fillP(cloth));
  void bangle(Offset o, double r, double lift) {
    final e = Rect.fromCenter(center: o, width: r * 2, height: r * 1.06);
    for (final (dy, col, w) in [(0.0, deep, 5.2), (-0.5, gold, 3.5)]) {
      plain.drawOval(e.shift(Offset(0, dy - lift)), Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * k);
    }
    plain
      ..drawArc(e.shift(Offset(0, -1.1 * k - lift)), math.pi * 1.1, 0.9, false, strokeP(shine, 1.2 * k))
      ..drawArc(e.shift(Offset(0, -0.6 * k - lift)), 0.5, 0.7, false, strokeP(shine, 1.2 * k));
    for (var i = 0; i < 16; i++) {
      final a = i * math.pi / 8;
      plain.drawCircle(o + Offset(math.cos(a) * r, math.sin(a) * r * 0.53 - lift - 0.4), 0.55 * k, Paint()..color = deep);
    }
  }

  if (!few) bangle(p(-7, 0), 12.5 * k, 0);
  bangle(p(few ? -7 : -4, few ? 0 : -3), 12.5 * k, few ? 0 : 3.4 * k);
  // the pound
  void coin(Offset o, double r) {
    final e = Rect.fromCenter(center: o, width: r * 2, height: r * 1.25);
    c
      ..drawOval(e.shift(Offset(0, 1.8 * k)), fillP(deep))
      ..drawOval(e, fillP(gold));
    plain.drawOval(e.deflate(1.9 * k), strokeP(deep, 0.8 * k));
    sparkle(plain, o, 3.4 * k, shine);
  }

  if (!few) coin(p(14, -4), 6.6 * k);
  coin(p(few ? 11 : 10, few ? 2 : 4.5), 7.2 * k);
  if (few) return;
  // a ring with a small stone
  final r = p(-15, 6.5);
  plain.drawOval(Rect.fromCenter(center: r, width: 9 * k, height: 5.6 * k), strokeP(deep, 2.7 * k));
  plain.drawOval(Rect.fromCenter(center: r, width: 9 * k, height: 5.6 * k), strokeP(gold, 1.6 * k));
  c.drawCircle(r + Offset(0, -3.6 * k), 2.1 * k, fillP(const Color(0xFF4F9A8A)));
}

/// Share papers with a stamp, standing in the box.
void sharePapers(Canvas c, Canvas plain, Offset at, double k) {
  Offset p(double x, double y) => at + Offset(x * k, (y + x * 0.36) * k); // leaning with the side of the box
  for (final (dx, dy, col) in const [(4.5, -5.0, Color(0xFFE7D7AE)), (0.0, 0.0, Color(0xFFFBF3DC))]) {
    Offset q(double x, double y) => p(x + dx, y + dy);
    c.drawPath(_poly([q(-16, -37), q(16, -37), q(16, 8), q(-16, 8)]), fillP(col));
  }
  final g = strokeP(const Color(0xFF6E9A84), 1.3 * k);
  plain.drawPath(_poly([p(-13.2, -34), p(13.2, -34), p(13.2, 5), p(-13.2, 5)]), g);
  for (final (x, y) in const [(-13.2, -34.0), (13.2, -34.0)]) {
    countryRose(plain, p(x, y), 2.2 * k, const Color(0xFFD9923F));
  }
  // a sprig: it grows, or it doesn't
  final s = p(0, -16);
  plain.drawLine(p(0, -14), p(0, -27), strokeP(const Color(0xFF5E8F58), 1.5 * k));
  for (final (x, y, a) in const [(-4.4, -24.0, 0.7), (4.4, -22.0, -0.1), (-3.8, -18.5, 0.7)]) {
    plain
      ..save()
      ..translate(p(x, y).dx, p(x, y).dy)
      ..rotate(a)
      ..drawOval(Rect.fromCenter(center: Offset.zero, width: 7.6 * k, height: 3.8 * k), Paint()..color = const Color(0xFF7FAE68))
      ..restore();
  }
  for (final (y, a, b) in const [(-10.5, -9.0, 9.0), (-7.0, -9.0, 5.0)]) {
    plain.drawLine(p(a, y), p(b, y), strokeP(const Color(0xFF9C8C6A), 1.1 * k));
  }
  // the stamp
  final t = s + Offset(8.0 * k, 17.5 * k);
  plain
    ..drawPath(_poly([t + Offset(-3 * k, 2 * k), t + Offset(-5 * k, 11 * k), t + Offset(-1 * k, 8.5 * k), t + Offset(1.5 * k, 12 * k), t + Offset(3 * k, 2 * k)]), Paint()..color = const Color(0xFF9E3B34));
  c.drawCircle(t, 5 * k, fillP(const Color(0xFFC4564A)));
  plain.drawCircle(t, 2.9 * k, strokeP(const Color(0xFFF6D9C8), 0.9 * k));
}

/// One of the three, small, for a line of the page: in a box of 48 by 40.
class TileThing extends CustomPainter {
  final TinKindLook what;
  const TileThing(this.what);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 48);
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    switch (what) {
      case TinKindLook.cash:
        cashBundle(c, canvas, const Offset(24, 24), 0.7);
      case TinKindLook.gold:
        goldOnCloth(c, canvas, const Offset(24, 22), 0.88);
      case TinKindLook.shares:
        sharePapers(c, canvas, const Offset(22, 31), 0.72);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(TileThing old) => old.what != what;
}
