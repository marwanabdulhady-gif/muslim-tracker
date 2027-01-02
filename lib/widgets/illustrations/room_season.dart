part of 'room.dart';

const _lanternGlass = [Color(0xFFC4483F), Color(0xFF2F8A7B), Color(0xFF3F6FA8), Color(0xFFE08A3C), Color(0xFF8A5AA0)];

/// A small paper lantern, its foot at [o]. [k] is 1 when it is ten points high.
void littleLantern(Canvas c, Canvas? plain, Offset o, double k, double a, int i, {double lit = 0.6, bool detail = true}) {
  Offset p(double x, double y) {
    final dx = x * k, dy = y * k;
    return o + Offset(dx * math.cos(a) - dy * math.sin(a), dx * math.sin(a) + dy * math.cos(a));
  }

  final col = _lanternGlass[i % _lanternGlass.length], g = c is CrayonCanvas ? c.plain : c;
  const ink = Color(0xFF5A3B22);
  final line = strokeP(ink, (0.62 * k).clamp(0.5, 2.2));
  if (plain != null) glow(plain, p(0, -4.2), 10 * k, const Color(0xFFFFC24A), lit);
  final body = _poly([p(-2.5, -1.2), p(2.5, -1.2), p(3.7, -4.6), p(2.5, -7.2), p(-2.5, -7.2), p(-3.7, -4.6)]);
  final foot = _poly([p(-3.1, 0), p(3.1, 0), p(2.5, -1.4), p(-2.5, -1.4)]), cap = _poly([p(-3.1, -7), p(3.1, -7), p(0, -10.2)]);
  g
    ..drawPath(body, fillP(col))
    ..drawPath(_poly([p(-1.25, -1.9), p(1.25, -1.9), p(1.9, -4.6), p(1.2, -6.6), p(-1.2, -6.6), p(-1.9, -4.6)]), fillP(Color.lerp(const Color(0xFFFFE07A), const Color(0xFFFFF6C8), lit.clamp(0, 1))!))
    ..drawPath(foot, fillP(_gold))
    ..drawPath(cap, fillP(_gold))
    ..drawPath(body, line)
    ..drawPath(foot, line)
    ..drawPath(cap, line);
  if (detail) g.drawCircle(p(0, -11.3), 1.1 * k, strokeP(const Color(0xFFB27A24), (0.7 * k).clamp(0.5, 2)));
}

/// What a season's jar fills with, [k] 1 when it's ten points high.
void seasonBit(Canvas c, Canvas? plain, Season season, Offset o, double k, double a, int i, {double lit = 0.5}) {
  if (season == Season.ramadan) return littleLantern(c, plain, o, k, a, i, lit: lit, detail: false);
  Offset p(double x, double y) {
    final dx = x * k, dy = y * k;
    return o + Offset(dx * math.cos(a) - dy * math.sin(a), dx * math.sin(a) + dy * math.cos(a));
  }

  final g = c is CrayonCanvas ? c.plain : c, line = strokeP(const Color(0xFF5A3B22), (0.62 * k).clamp(0.5, 2.2));
  Color of(List<Color> cs) => cs[i % cs.length];
  switch (season) {
    case Season.adha: // a tuft of wool
      final puff = Path();
      for (final (x, y, r) in const [(-2.6, -2.6, 2.7), (2.5, -2.6, 2.7), (-1.5, -6.0, 2.7), (1.8, -6.2, 2.6), (0.0, -4.0, 3.0)]) {
        puff.addOval(Rect.fromCircle(center: p(x, y), radius: r * k));
      }
      g.drawPath(puff, strokeP(const Color(0xFF9A8468), (1.3 * k).clamp(0.9, 3.4)));
      g.drawPath(puff..fillType = PathFillType.nonZero, fillP(const Color(0xFFFFFBF0)));
      g.drawArc(Rect.fromCircle(center: p(0.3, -4.2), radius: 1.6 * k), 0.4, 4.2, false, strokeP(const Color(0xFFD9C8A8), (0.6 * k).clamp(0.5, 1.8)));
    case Season.school: // a short pencil
      final col = of(const [Color(0xFFE2AC48), Color(0xFFC4483F), Color(0xFF3F6FA8), Color(0xFF6E9A5E), Color(0xFF8A5AA0)]);
      final wood = _poly([p(-1.8, -7.4), p(1.8, -7.4), p(0, -11)]), body = _poly([p(-1.8, 0), p(1.8, 0), p(1.8, -7.4), p(-1.8, -7.4)]);
      g
        ..drawPath(body, fillP(col))
        ..drawPath(wood, fillP(const Color(0xFFF2D9AE)))
        ..drawPath(_poly([p(-0.7, -9.6), p(0.7, -9.6), p(0, -11)]), fillP(_shade(col, 0.3)))
        ..drawLine(p(-0.5, -0.5), p(-0.5, -7), strokeP(_tint(col, 0.5), 0.6 * k))
        ..drawPath(body, line)
        ..drawPath(wood, line);
    case Season.winter: // a ball of yarn
      final col = of(const [Color(0xFFB8564B), Color(0xFF6F93B0), Color(0xFFE2AC48), Color(0xFF8C6A9C), Color(0xFF6E9A5E)]), m = p(0, -4.2), r = 4.2 * k, l = strokeP(_tint(col, 0.5), 0.65 * k);
      g.drawCircle(m, r, fillP(col));
      for (final e in const [0.25, 0.6, 0.95]) {
        g.drawOval(Rect.fromCenter(center: m, width: 2 * r * e, height: 2 * r * 0.95), l);
      }
      g.drawCircle(m, r, line);
    case Season.fitr: // a wrapped sweet
      final col = of(const [Color(0xFFCF7793), Color(0xFF4F9A8A), Color(0xFFE2AC48), Color(0xFF6F93B0), Color(0xFFC4483F)]), m = p(0, -3.6);
      for (final s in const [-1.0, 1.0]) {
        final w = _poly([p(s * 2.2, -3.6), p(s * 5.4, -6.1), p(s * 5.4, -1.1)]);
        g
          ..drawPath(w, fillP(_tint(col, 0.3)))
          ..drawPath(w, line);
      }
      g
        ..drawCircle(m, 3.1 * k, fillP(col))
        ..drawLine(p(-1.2, -5.8), p(1.4, -1.4), strokeP(_cream, 0.8 * k))
        ..drawCircle(m, 3.1 * k, line);
    default: // a folded star, for a season of their own
      final col = of(const [Color(0xFFE2AC48), Color(0xFF6F93B0), Color(0xFFCF7793), Color(0xFF6E9A5E)]);
      final star = _poly([for (var j = 0; j < 10; j++) p(0, -4.2) + Offset(math.sin(j * math.pi / 5 + a), -math.cos(j * math.pi / 5 + a)) * (j.isEven ? 4.8 : 2.4) * k]);
      g
        ..drawPath(star, fillP(col))
        ..drawPath(star, line);
  }
}

const _seasonCloth = {Season.ramadan: Color(0xFF34487C), Season.adha: Color(0xFF55805A), Season.school: Color(0xFFD9A03C), Season.winter: Color(0xFF7C5A8E), Season.fitr: Color(0xFFC96F8C), Season.own: Color(0xFF8FA9A0)};

Path _seasonGlass(Offset Function(double, double) p) => Path()
  ..moveTo(p(-6.4, -20).dx, p(-6.4, -20).dy)
  ..quadraticBezierTo(p(-10.6, -18).dx, p(-10.6, -18).dy, p(-10.4, -13.5).dx, p(-10.4, -13.5).dy)
  ..lineTo(p(-9.7, -2).dx, p(-9.7, -2).dy)
  ..quadraticBezierTo(p(-9.3, 0).dx, p(-9.3, 0).dy, p(-7, 0).dx, p(-7, 0).dy)
  ..lineTo(p(7, 0).dx, p(7, 0).dy)
  ..quadraticBezierTo(p(9.3, 0).dx, p(9.3, 0).dy, p(9.7, -2).dx, p(9.7, -2).dy)
  ..lineTo(p(10.4, -13.5).dx, p(10.4, -13.5).dy)
  ..quadraticBezierTo(p(10.6, -18).dx, p(10.6, -18).dy, p(6.4, -20).dx, p(6.4, -20).dy)
  ..close();

/// Where each bit lies in a jar: packed like bricks from the bottom, each a
/// little askew. A jar that got many draws them smaller.
List<({double x, double y, double size, double turn})> _packed(int bits, Season season) {
  final size = bits > 16 ? 0.47 : (bits > 8 || season == Season.adha ? 0.56 : 0.72);
  final rows = bits > 16 ? const [5, 5, 5, 5, 5] : (size < 0.6 ? const [4, 4, 4, 4] : const [3, 3, 2]);
  final wide = bits > 16 ? 3.65 : (size < 0.6 ? 4.5 : 5.9), high = bits > 16 ? 3.75 : (size < 0.6 ? 4.6 : 6.0);
  final out = <({double x, double y, double size, double turn})>[];
  for (final (r, n) in rows.indexed) {
    for (var j = 0; j < n && out.length < bits; j++) {
      final i = out.length;
      out.add((
        x: (j - (n - 1) / 2) * wide + (r.isOdd ? 0.45 : -0.45) * (bits > 16 ? 0.4 : 1) + math.sin(i * 7.3) * 0.25,
        y: -0.7 - r * high + math.cos(i * 4.1) * 0.3,
        size: size * (season == Season.school ? 1.15 : 1),
        turn: math.sin(i * 5.7) * (season == Season.school ? 0.5 : (r == 0 ? 0.1 : 0.3)),
      ));
    }
  }
  return out;
}

/// The jar saved up in for a season, standing at [at]: inside, a little lantern
/// for Ramadan, wool for the Eid sheep, for every time the house put something
/// in its real one. Taller than the jar of ideas, with the season's cloth.
/// [pencil] only sketches it, for one that isn't begun.
void seasonJar(Canvas c, Canvas plain, Offset at, double k, {required Season season, int bits = 0, bool open = false, double lit = 0.6, bool pencil = false}) {
  final night = season == Season.ramadan;
  Offset p(double x, double y) => at + Offset(x * k, y * k);
  final glass = _seasonGlass(p);
  final cloth = Path()
    ..moveTo(p(-9.2, -18.6).dx, p(-9.2, -18.6).dy)
    ..lineTo(p(-6.6, -21.6).dx, p(-6.6, -21.6).dy)
    ..quadraticBezierTo(p(-7, -26).dx, p(-7, -26).dy, p(0, -26.4).dx, p(0, -26.4).dy)
    ..quadraticBezierTo(p(7, -26).dx, p(7, -26).dy, p(6.6, -21.6).dx, p(6.6, -21.6).dy)
    ..lineTo(p(9.2, -18.6).dx, p(9.2, -18.6).dy)
    ..lineTo(p(4.6, -19.5).dx, p(4.6, -19.5).dy)
    ..lineTo(p(0, -18.2).dx, p(0, -18.2).dy)
    ..lineTo(p(-4.6, -19.5).dx, p(-4.6, -19.5).dy)
    ..close();
  if (pencil) {
    final ink = strokeP(const Color(0xFF8C8272), 0.42 * k);
    final o = p(0, -13), moon = Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: o, radius: 3.1 * k)), Path()..addOval(Rect.fromCircle(center: o + Offset(-1.5 * k, -0.7 * k), radius: 2.5 * k)));
    for (final path in [glass, cloth, if (night) moon]) {
      for (final m in path.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 2.6 * k) {
          plain.drawPath(m.extractPath(d, d + 1.5 * k), ink);
        }
      }
    }
    return;
  }
  if (bits > 0 && night) glow(plain, p(0, -8), (17 + bits * 0.35) * k, const Color(0xFFFFC24A), (0.25 + bits * 0.03).clamp(0, 0.95) * (0.5 + lit));
  c.drawPath(glass, fillP(const Color(0xFFEAF0E4)));
  if (night && (open || lit > 0.7)) plain.drawPath(glass, fillP(const Color(0xFFFFE9A8).withValues(alpha: 0.5)));
  plain.save();
  plain.clipPath(glass);
  for (final (i, b) in _packed(bits, season).indexed) {
    seasonBit(c, k > 1.2 ? plain : null, season, p(b.x, b.y), b.size * k, b.turn, i * 3 + i ~/ 4, lit: lit * 0.5);
  }
  plain.restore();
  c
    ..drawPath(glass, strokeP(const Color(0xFF5D7F78), 1.4 * k.clamp(0.9, 1.6)))
    ..drawLine(p(-8, -14.5), p(-7.5, -7), strokeP(const Color(0xCCFFFFFF), 1.5 * k.clamp(0.9, 1.8)));
  if (open) {
    c.drawOval(Rect.fromCenter(center: p(0, -20), width: 13 * k, height: 3.4 * k), strokeP(const Color(0xFF5D7F78), 1.3 * k.clamp(0.9, 1.6)));
    return;
  }
  c
    ..drawPath(cloth, fillP(_seasonCloth[season]!))
    ..drawLine(p(-6.6, -21.5), p(6.6, -21.5), strokeP(_gold, 1.5 * k.clamp(0.9, 1.6)));
  if (!night) return;
  // the crescent hanging from the string
  final m = p(0, -15.2);
  final moon = Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: m, radius: 3.1 * k)), Path()..addOval(Rect.fromCircle(center: m + Offset(-1.5 * k, -0.7 * k), radius: 2.5 * k)));
  c
    ..drawLine(p(0.9, -21.3), p(0.9, -18), strokeP(_gold, 0.7 * k.clamp(0.9, 1.6)))
    ..drawPath(moon, fillP(const Color(0xFFF2C24E)));
}

const _jarK = 0.95;

/// Where the season's jar stands: on the shelf, in the place of the first two
/// cups, or on the boxes while something else hangs there.
Offset roomSeasonJar(Ambience around, RoomOwn? own) => around.look == RoomLook.reef
    ? const Offset(248, 166.5) // the near end of the country house's counter
    : shelfIsUp(around, own) ? roomAt(5.72, 0.34, 5.3) + const Offset(0, 2) : roomAt(7.08, 0.72, 2.75) + const Offset(30, 11);

/// Its lanterns at night, when the room's own things go dim.
void seasonGlow(Canvas plain, Offset at, double k, RoomSeason s, double night, double t) {
  if (s.season != Season.ramadan || s.bits == 0 || night < 0.05) return;
  glow(plain, at + Offset(0, -8 * k), (22 + s.bits * 0.4) * k, const Color(0xFFFFC24A), ((0.5 + s.bits * 0.03) * night).clamp(0, 1) + math.sin(t * 2.1) * 0.05);
  final heart = Paint()..color = const Color(0xFFFFF0AE).withValues(alpha: 0.85 * night);
  for (final b in _packed(s.bits, s.season)) {
    plain.drawOval(Rect.fromCenter(center: at + Offset(b.x * k, (b.y - 4.3 * b.size) * k), width: 2.9 * b.size * k, height: 4.6 * b.size * k), heart);
  }
}

/// The two jars of the house on one drawn board, and the Eid sheep beside its
/// own: in a box of 200 by 112.
class JarsPainter extends CustomPainter {
  final Season season;
  final int bits, papers;
  final bool pencil, ribbon;
  final double lit, grown;
  const JarsPainter({required this.season, this.bits = 0, this.papers = 0, this.pencil = false, this.ribbon = false, this.lit = 0.5, this.grown = 0});

  /// Where each stands, for a touch: the season's, then the jar of ideas.
  static (Rect, Rect) places(bool sheep) => (Rect.fromLTRB(sheep ? 46 : 80, 0, 200, 112), Rect.fromLTRB(0, 0, sheep ? 46 : 80, 112));

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 200);
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), sheep = season == Season.adha && !pencil;
    _board(c, 8, 192, 99);
    void shade(double x, double w) => canvas.drawOval(
        Rect.fromCenter(center: Offset(x + 3, 99.5), width: w, height: 5),
        Paint()
          ..color = const Color(0x33301E12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    final at = Offset(sheep ? 78 : 122, 99), ideas = Offset(sheep ? 28 : 52, 99);
    if (!pencil) shade(at.dx, sheep ? 62 : 74);
    shade(ideas.dx, sheep ? 38 : 44);
    if (sheep) {
      canvas
        ..save()
        ..translate(154, 99)
        ..scale(1.3 - 0.22 * grown);
      drawSheep(c, Offset.zero, growth: grown, ribbon: ribbon);
      canvas.restore();
    }
    seasonJar(c, canvas, at, sheep ? 2.9 : 3.5, season: season, bits: bits, lit: lit, pencil: pencil);
    ideasJar(c, ideas, sheep ? 2.2 : 2.6, papers: papers);
    canvas.restore();
  }

  @override
  bool shouldRepaint(JarsPainter old) => old.season != season || old.bits != bits || old.papers != papers || old.pencil != pencil || old.ribbon != ribbon || old.lit != lit || old.grown != grown;
}

void _board(Canvas c, double from, double to, double y) => c
  ..drawPath(_poly([Offset(from + 6, y - 2), Offset(to - 6, y - 2), Offset(to, y + 4), Offset(from, y + 4)]), fillP(_tint(_wood, 0.12)))
  ..drawPath(_poly([Offset(from, y + 4), Offset(to, y + 4), Offset(to - 1, y + 10), Offset(from + 1, y + 10)]), fillP(_shade(_wood, 0.16)));

/// A row of seasons to choose from, a jar for each on one board.
class SeasonsPainter extends CustomPainter {
  final List<Season> row; // from where reading starts
  final bool rtl;
  const SeasonsPainter(this.row, {required this.rtl});

  @override
  void paint(Canvas canvas, Size size) {
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), step = size.width / row.length, y = size.height - 11;
    _board(c, 0, size.width, y);
    for (final (i, s) in row.indexed) {
      final x = step * (i + 0.5);
      seasonJar(c, canvas, Offset(rtl ? size.width - x : x, y), math.min(2.35, step / 24), season: s, bits: 6, lit: 0.5, pencil: s == Season.own);
    }
  }

  @override
  bool shouldRepaint(SeasonsPainter old) => old.rtl != rtl || !listEquals(old.row, row);
}

/// The jar on the family's low table, on the night it's opened.
typedef TableJar = ({Season season, int bits, bool open});

void _jarOnTable(Canvas c, Canvas plain, Offset top, TableJar jar) {
  glow(plain, top + const Offset(0, -14), 92, const Color(0xFFFFC24A), 1.2);
  glow(plain, top + const Offset(0, -14), 46, const Color(0xFFFFE08A), 1);
  final bits = math.max(jar.bits, jar.open ? 0 : 3);
  seasonJar(c, plain, top + Offset(jar.open ? 4 : 0, 7), jar.open ? 1.7 : 1.9, season: jar.season, bits: jar.open ? math.min(3, bits) : bits, open: jar.open, lit: 1);
  if (!jar.open) return;
  // the cloth and its string, put down beside it
  final o = top + const Offset(-21, 13);
  c
    ..drawPath(_poly([o + const Offset(-10, -2), o + const Offset(-2, -6), o + const Offset(9, -3), o + const Offset(6, 3), o + const Offset(-3, 5)]), fillP(const Color(0xFF34487C)))
    ..drawLine(o + const Offset(-6, -1), o + const Offset(5, 1), strokeP(_gold, 1.2));
  for (final (i, (x, y)) in const [(28.0, 11.0), (13.0, 17.0), (-3.0, 18.0)].indexed) {
    littleLantern(c, plain, top + Offset(x, y), 1.5, 0, i + 1, lit: 0.9);
  }
  // and the rest go up over the family
  for (final (i, (x, y, k)) in const [(2.0, -38.0, 1.5), (-13.0, -52.0, 1.55), (17.0, -60.0, 1.6), (-31.0, -72.0, 1.7), (-3.0, -80.0, 1.75), (33.0, -84.0, 1.75)].indexed) {
    littleLantern(c, plain, top + Offset(x, y), k, math.sin(i * 2.3) * 0.16, i + 2, lit: 1);
    sparkle(plain, top + Offset(x + (i.isEven ? 9 : -9), y + 4), 2, const Color(0xFFFFE08A));
  }
}

