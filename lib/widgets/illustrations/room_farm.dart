part of 'room.dart';

/// What grows on the land round the country house, and what the steps bring to
/// it. Each stands on its own foot; the things come twice, in pencil before
/// they come and in colour after.
final farmParts = <CountryPart>[
  CountryPart('bed', const Rect.fromLTRB(-14, -4, 14, 7), (p, c, t) => drawBed(c, Offset.zero, 22)),
  CountryPart('fallow', const Rect.fromLTRB(-14, -9, 14, 7), (p, c, t) {
    // an empty bed: a little grass, and it waits
    c.drawOval(const Rect.fromLTRB(-9, -2, 9, 4), fillP(const Color(0xFFB99F68)));
    for (final dx in const [-3.4, 0.0, 3.4]) {
      c.drawLine(Offset(dx, 1), Offset(dx * 1.7, -6), strokeP(const Color(0xFF6F9F52), 1.5));
    }
  }),
  CountryPart('day', const Rect.fromLTRB(-25, -37, 25, 9), (p, c, t) => drawDayPlant(c, Offset.zero, 37, FarmPlaces.stages[(t * 4).round()]), frames: 5),
  CountryPart('stepbed', const Rect.fromLTRB(-24, -7, 24, 11), (p, c, t) => drawBed(c, Offset.zero, 38)),
  CountryPart('step', const Rect.fromLTRB(-24, -46, 24, 6), (p, c, t) {
    final i = (t * 3).round();
    if (i > 0) return drawDayPlant(c, Offset.zero, 62, const [0.0, 0.2, 0.3, 0.44][i]);
    c.drawOval(const Rect.fromLTRB(-4.4, -7.4, 4.4, -0.6), fillP(const Color(0xFFE2AC48)));
  }, frames: 4),
  for (final tree in GardenTree.values) CountryPart('tree_${tree.name}', const Rect.fromLTRB(-44, -76, 44, 12), (p, c, t) {
    drawBed(c, Offset.zero, 34);
    drawGardenTree(c, Offset.zero, 70, tree);
  }),
  // those that move, each by itself
  CountryPart('coop', const Rect.fromLTRB(-40, -36, 20, 14), (p, c, t) => _coopArt(p, c)),
  CountryPart('chick', const Rect.fromLTRB(-7, -9, 9, 6), (p, c, t) => _chickArt(c, t), frames: 2),
  CountryPart('goatbody', const Rect.fromLTRB(-24, -32, 24, 10), (p, c, t) => _at(c, Offset.zero, 1.06, () => _goatBody(c, _goatCoat, _goatDark))),
  CountryPart('goathead', const Rect.fromLTRB(-36, -48, 0, 0), (p, c, t) => _at(c, Offset.zero, 1.06, () => _goatHead(c, _goatCoat, _goatDark))),
  CountryPart('kidbody', const Rect.fromLTRB(-16, -20, 16, 8), (p, c, t) => _at(c, Offset.zero, 0.6, () => _goatBody(c, _kidCoat, _kidDark, kid: true))),
  CountryPart('kidhead', const Rect.fromLTRB(-22, -26, 0, 0), (p, c, t) => _at(c, Offset.zero, 0.6, () => _goatHead(c, _kidCoat, _kidDark, kid: true))),
  CountryPart('scarecrow', const Rect.fromLTRB(-30, -70, 30, 8), (p, c, t) => _scarecrowArt(p, c, t), frames: 6),
  CountryPart('sparrow', const Rect.fromLTRB(-12, -14, 14, 9), (p, c, t) => _sparrowArt(c, t), frames: 3),
  CountryPart('hives', const Rect.fromLTRB(-30, -34, 32, 12), (p, c, t) => _hivesArt(p, c)),
  CountryPart('bee', const Rect.fromLTRB(-5, -8, 5, 4), (p, c, t) => _beeArt(c, t), frames: 2),
  CountryPart('boat', const Rect.fromLTRB(-34, -70, 40, 14), _farmBoat, frames: 8),
  CountryPart('tuft', const Rect.fromLTRB(-9, -11, 9, 4), (p, c, t) {
    for (final dx in const [-4.0, 0.0, 4.0]) {
      c.drawLine(Offset(dx, 1), Offset(dx * 1.6, -8), strokeP(const Color(0xFF6F9F52), 1.7));
    }
  }),
  for (final (thing, box, draw) in _farmThings) ...[
    CountryPart('thing_${thing.name}', box, draw),
    CountryPart('pencil_${thing.name}', box, (p, c, t) => draw(PencilCanvas.nowhere, PencilCanvas(p), t)),
  ],
];

/// Where things are on the land, in [outSize]'s own steps.
abstract final class FarmPlaces {
  static const stages = [0.0, 0.12, 0.36, 0.72, 1.0]; // of a day's plant, as it is drawn

  /// Which drawing a day that grew [g] has.
  static int stage(double g) => switch (PlantStage.of(g)) { PlantStage.seed => 0, PlantStage.shoot => 1, PlantStage.sprout => 2, PlantStage.palm => 3, PlantStage.fruit => 4 };

  /// The beds of a week lie along the canal, this week's the nearest. Arabic
  /// reads them from the right.
  static Offset bed(int week, int day, bool rtl) {
    final c = rtl ? 6 - day : day;
    return Offset(26.0 + c * 22.5 - (week - 1.5) * 8, 460.0 + c * 10.6 + week * 30);
  }

  /// The trees that stay: before the beds, across the lane, then further off.
  static const _trees = [Offset(76, 660), Offset(28, 638), Offset(124, 682), Offset(398, 548), Offset(-22, 602), Offset(102, 740), Offset(52, 718), Offset(152, 762), Offset(4, 696), Offset(412, 622), Offset(388, 692), Offset(-44, 658), Offset(408, 764), Offset(78, 784)];

  /// Where tree [i] stands, and how large. The steps' fill the land from the
  /// house outwards and the plans' from the far end, so none moves when
  /// another comes; past that they stand closer, behind the first.
  static (Offset, double) tree(int i, {bool plan = false}) {
    final n = _trees.length, lap = i ~/ n, at = _trees[plan ? n - 1 - i % n : i % n];
    return lap == 0 ? (at, 1) : (at + Offset((i.isEven ? 19 : -19) * (lap.isOdd ? 1 : 0.5), -15.0 * math.min(lap, 2)), 0.78);
  }

  static Offset thing(FarmThing t) => switch (t) {
        FarmThing.radio => Offset.zero, // in the room
        FarmThing.hens => const Offset(222, 428),
        FarmThing.pots => Offset.zero, // on the stairs, drawn in its place
        FarmThing.scarecrow => const Offset(170, 634),
        FarmThing.bridge => const Offset(222, 554),
        FarmThing.goat => const Offset(366, 438),
        FarmThing.hives => const Offset(-5, 468),
        FarmThing.boat => const Offset(232, 690),
      };

  /// The canal's two sides, the house's and the land's, and the water between.
  static const farBank = (Offset(-70, 316), [(Offset(-10, 310), Offset(30, 332)), (Offset(96, 372), Offset(150, 410)), (Offset(222, 458), Offset(240, 528)), (Offset(256, 640), Offset(246, 880))]);
  static const nearBank = (Offset(-70, 386), [(Offset(-30, 390), Offset(10, 412)), (Offset(60, 432), Offset(112, 456)), (Offset(184, 494), Offset(204, 544)), (Offset(222, 640), Offset(208, 880))]);
  static final canal = () {
    final (from, way) = nearBank;
    final ends = [from, for (final (_, o) in way) o];
    return _swoop(farBank.$1, [...farBank.$2, (const Offset(220, 880), ends.last), for (var i = way.length - 1; i >= 0; i--) (way[i].$1, ends[i])], close: true);
  }();

  /// The land itself, for a touch.
  static final land = _swoop(const Offset(-70, 396), [(const Offset(-20, 404), const Offset(8, 422)), (const Offset(60, 444), const Offset(108, 466)), (const Offset(176, 502), const Offset(194, 550)), (const Offset(212, 640), const Offset(198, 880)), (const Offset(0, 880), const Offset(-70, 880))], close: true);
}

final _farmThings = <(FarmThing, Rect, void Function(Canvas, CrayonCanvas, double))>[
  (FarmThing.hens, const Rect.fromLTRB(-40, -36, 46, 18), _farmHens),
  (FarmThing.pots, const Rect.fromLTRB(56, 130, 156, 276), _farmPots),
  (FarmThing.scarecrow, const Rect.fromLTRB(-28, -66, 28, 8), _farmScarecrow),
  (FarmThing.bridge, const Rect.fromLTRB(-46, -34, 46, 22), _farmBridge),
  (FarmThing.goat, const Rect.fromLTRB(-60, -46, 42, 20), _farmGoat),
  (FarmThing.hives, const Rect.fromLTRB(-30, -38, 30, 12), _farmHives),
  (FarmThing.boat, const Rect.fromLTRB(-32, -70, 34, 14), _farmBoat),
];

/// One of the things by itself, [pencil] or coloured, as large as it's given.
class FarmThingPainter extends CustomPainter {
  final FarmThing thing;
  final bool pencil;
  const FarmThingPainter(this.thing, {this.pencil = true});

  @override
  void paint(Canvas canvas, Size size) {
    final (box, draw) = thing == FarmThing.radio ? (_radioBox, _radioAlone) : switch (_farmThings.firstWhere((f) => f.$1 == thing)) { (_, final b, final d) => (b, d) };
    final k = math.min(size.width / box.width, size.height / box.height);
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2)
      ..scale(k)
      ..translate(-box.center.dx, -box.center.dy);
    pencil ? draw(PencilCanvas.nowhere, PencilCanvas(canvas), 0) : draw(canvas, CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), 0);
    canvas.restore();
  }

  @override
  bool shouldRepaint(FarmThingPainter old) => old.thing != thing || old.pencil != pencil;
}

void _ground(Canvas plain, Rect r) => plain.drawOval(r, Paint()..color = const Color(0x33352A40));

void _at(CrayonCanvas c, Offset o, double k, void Function() draw, {bool flip = false}) {
  c
    ..save()
    ..translate(o.dx, o.dy)
    ..scale(flip ? -k : k, k);
  draw();
  c.restore();
}

/// عشة الفراخ: a little mud coop, two hens and their chicks.
void _farmHens(Canvas plain, CrayonCanvas c, double t) {
  _coopArt(plain, c);
  _at(c, const Offset(18, -1), 0.92, () => _outHen(c.plain, c, 0));
  _at(c, const Offset(-22, 9), 0.82, () => _outHen(c.plain, c, 0), flip: true);
  for (final o in const [Offset(36, 1), Offset(30, 10), Offset(11, 11)]) {
    _at(c, o, 1, () => _chickArt(c, 0));
  }
}

void _coopArt(Canvas plain, CrayonCanvas c) {
  _ground(plain, const Rect.fromLTRB(-36, -4, 18, 8));
  c
    ..drawPath(_swoop(const Offset(-34, 2), [(const Offset(-35, -26), const Offset(-15, -28)), (const Offset(5, -26), const Offset(4, 3)), (const Offset(-15, 9), const Offset(-34, 2))], close: true), fillP(_outMud))
    ..drawPath(_swoop(const Offset(-35, -17), [(const Offset(-29, -33), const Offset(-15, -33)), (const Offset(-1, -33), const Offset(6, -16)), (const Offset(-15, -23), const Offset(-35, -17))], close: true), fillP(_straw))
    ..drawPath(_swoop(const Offset(-11, 4), [(const Offset(-11, -12), const Offset(-4, -12)), (const Offset(2, -11), const Offset(2, 3))], close: true), fillP(const Color(0xFF6E4630)));
  for (final (x, y) in const [(-28.0, -24.0), (-20.0, -28.0), (-10.0, -28.0), (-1.0, -24.0)]) {
    c.drawLine(Offset(x, y), Offset(x - 1.5, y + 6), strokeP(const Color(0xFFB98F48), 1.1));
  }
}

void _chickArt(CrayonCanvas c, double t) {
  const fluff = Color(0xFFF6D25E);
  final head = Offset(2.4, -3.2 + t * 4);
  c
    ..drawOval(const Rect.fromLTRB(-3.2, -2.6, 3.2, 2.6), fillP(fluff))
    ..drawCircle(head, 2.1, fillP(fluff))
    ..drawLine(head + Offset(1.6, 0.2 + t), head + Offset(3.4, 0.6 + t * 1.4), strokeP(const Color(0xFFE08A3A), 1.2));
}

/// أصص على السلم: geraniums and basil down the stairs to the roof.
void _farmPots(Canvas plain, CrayonCanvas c, double t) {
  for (final (i, flower) in const [(0, _kilim), (2, null), (4, Color(0xFFE58AA0)), (6, null), (8, _kilim)]) {
    final o = outAt(i * 0.5 + 0.27, 8.82, _outTop * (1 - i / 9) - 0.1);
    final leaf = flower == null ? const Color(0xFF5F9A55) : const Color(0xFF79B063);
    for (final (dx, dy, r) in const [(-4.2, -12.0, 4.2), (4.2, -12.0, 4.2), (0.0, -16.0, 5.0), (0.0, -11.0, 4.4)]) {
      c.drawCircle(o + Offset(dx, dy), r, fillP(leaf));
    }
    if (flower != null) {
      for (final (dx, dy) in const [(-5.0, -15.0), (0.6, -19.5), (5.2, -14.4), (0.0, -12.6)]) {
        c.drawCircle(o + Offset(dx, dy), 2.5, fillP(flower));
      }
    }
    c.drawPath(_poly([o + const Offset(-5.4, -8), o + const Offset(5.4, -8), o + const Offset(3.8, 1), o + const Offset(-3.8, 1)]), fillP(_clay));
  }
}

/// خيال المآتة, in an old galabeya, and the sparrow that isn't afraid of it.
void _farmScarecrow(Canvas plain, CrayonCanvas c, double t) {
  _scarecrowArt(plain, c, 0);
  _at(c, scarecrowArm, 1, () => _sparrowArt(c, 0));
}

/// Where the sparrow sits on it.
const scarecrowArm = Offset(14, -46);

void _scarecrowArt(Canvas plain, CrayonCanvas c, double t) {
  final blow = math.sin(t * math.pi) * 3.4; // of its hem and sleeves
  _ground(plain, const Rect.fromLTRB(-11, -1, 11, 5));
  const cloth = Color(0xFF6F93B0);
  c
    ..drawLine(const Offset(0, 3), const Offset(0, -52), strokeP(_outLog, 3.4))
    ..drawLine(const Offset(-23, -36), const Offset(23, -40), strokeP(_outLog, 3.2))
    ..drawPath(_poly([const Offset(-19, -41), const Offset(-5, -43), const Offset(5, -44), const Offset(19, -45), Offset(18 + blow * 0.3, -35), const Offset(8, -33), Offset(11 + blow, -9 - blow * 0.5), Offset(4 + blow, -7), Offset(-2 + blow, -9), Offset(-10 + blow * 1.2, -7 - blow * 0.3), const Offset(-7, -32), Offset(-18 + blow * 0.3, -31)]), fillP(cloth));
  for (final x in const [-5.0, 0.0, 5.0]) {
    c.drawLine(Offset(x, -40), Offset(x * 1.4 + blow, -10), strokeP(_cream, 1.3));
  }
  c
    ..drawOval(const Rect.fromLTRB(-7, -58, 7, -43), fillP(const Color(0xFFE9CF9A)))
    ..drawPath(_swoop(const Offset(-15, -53), [(const Offset(-6, -56), const Offset(-7, -62)), (const Offset(0, -67), const Offset(7, -62)), (const Offset(6, -56), const Offset(15, -54)), (const Offset(0, -49), const Offset(-15, -53))], close: true), fillP(_straw));
  for (final (x, d) in const [(-21.0, -1.0), (21.0, 1.0)]) {
    for (final a in const [-3.0, 0.0, 3.0]) {
      c.drawLine(Offset(x, -38 - d * 1.4), Offset(x + d * 5, -37 - d * 2 + a), strokeP(const Color(0xFFD9A94A), 1.5));
    }
  }
}

/// On its feet, and then its wings up and down.
void _sparrowArt(CrayonCanvas c, double t) {
  c
    ..drawPath(_swoop(const Offset(-5, 0), [(const Offset(-1, -6), const Offset(5, -3)), (const Offset(6, 2), const Offset(-5, 0))], close: true), fillP(const Color(0xFF9A6B45)))
    ..drawLine(const Offset(5, -3), const Offset(8, -2), strokeP(const Color(0xFFE08A3A), 1.3));
  if (t > 0.2) c.drawPath(_poly([const Offset(-2, -2), const Offset(3, -2.4), Offset(-2, t > 0.7 ? 6 : -10)]), fillP(const Color(0xFFB98A62)));
}

/// A plank bridge from the lane to the land.
void _farmBridge(Canvas plain, CrayonCanvas c, double t) {
  const wood = Color(0xFFB98552), low = Color(0xFF8A5B38);
  Offset arch(double u, [double up = 0, double off = 0]) => Offset(-38 + u * 76 + off * 7, 6 - u * 10 - math.sin(u * math.pi) * 12 - up + off * 12);
  Path rail(double up, double off) => Path()..addPolygon([for (var i = 0; i <= 10; i++) arch(i / 10, up, off)], false);
  plain.drawOval(const Rect.fromLTRB(-20, 4, 26, 16), Paint()..color = const Color(0x332B4A60));
  for (final u in const [0.03, 0.34, 0.66, 0.97]) {
    c.drawLine(arch(u), arch(u, 16), strokeP(low, 2.6));
  }
  c.drawPath(rail(15, 0), strokeP(wood, 2.8));
  for (var i = 0; i < 10; i++) {
    c.drawPath(_poly([arch(i / 10), arch((i + 1) / 10 - 0.008), arch((i + 1) / 10 - 0.008, 0, 1), arch(i / 10, 0, 1)]), fillP(i.isEven ? wood : _tint(wood, 0.16)));
  }
  c.drawPath(rail(0, 1), strokeP(low, 2.4));
  for (final u in const [0.03, 0.34, 0.66, 0.97]) {
    c.drawLine(arch(u, 0, 1), arch(u, 16, 1), strokeP(low, 3));
  }
  c.drawPath(rail(15, 1), strokeP(wood, 3.2));
}

/// معزة وجديها.
void _farmGoat(Canvas plain, CrayonCanvas c, double t) {
  void goat(Color coat, Color dark, {bool kid = false}) {
    _goatBody(c, coat, dark, kid: kid);
    _goatHead(c, coat, dark, kid: kid);
  }

  _at(c, const Offset(-22, -1), 1, () {
    for (final dx in const [-4.0, 0.0, 4.0]) {
      c.drawLine(Offset(dx, 1), Offset(dx * 1.6, -8), strokeP(const Color(0xFF6F9F52), 1.7));
    }
  });
  _at(c, goatAt, 1.06, () => goat(_goatCoat, _goatDark));
  _at(c, kidAt, 0.6, () => goat(_kidCoat, _kidDark, kid: true), flip: true);
}

const _goatCoat = Color(0xFFF2E6D2), _goatDark = Color(0xFF8A6248), _kidCoat = Color(0xFFB98A62), _kidDark = Color(0xFF6E4A36);

/// Where the two stand in their place, and what the goat's head turns round.
const goatAt = Offset(4, 0), kidAt = Offset(-40, 12), goatNeck = Offset(-12, -15);

void _goatBody(CrayonCanvas c, Color coat, Color dark, {bool kid = false}) {
  _ground(c.plain, const Rect.fromLTRB(-17, -2, 17, 5));
  for (final x in const [-12.0, -7.5, 8.0, 12.0]) {
    c.drawLine(Offset(x, -12), Offset(x + (x < 0 ? -0.6 : 0.6), 2), strokeP(dark, 2.6));
  }
  c
    ..drawPath(_swoop(const Offset(-17, -19), [(const Offset(-4, -25), const Offset(13, -22)), (const Offset(18, -18), const Offset(15, -10)), (const Offset(0, -5), const Offset(-15, -9)), (const Offset(-19, -13), const Offset(-17, -19))], close: true), fillP(coat))
    ..drawPath(_swoop(const Offset(14, -21), [(const Offset(19, -25), const Offset(18, -28))]), strokeP(dark, 2.4));
  if (!kid) c.drawCircle(const Offset(2, -16), 4, fillP(_mix(coat, dark, 0.6)));
}

void _goatHead(CrayonCanvas c, Color coat, Color dark, {bool kid = false}) {
  c
    ..drawPath(_swoop(const Offset(-10, -18), [(const Offset(-15, -26), const Offset(-15, -32)), (const Offset(-20, -35), const Offset(-24, -28)), (const Offset(-28, -24), const Offset(-24, -22)), (const Offset(-20, -22), const Offset(-18, -13)), (const Offset(-12, -11), const Offset(-10, -18))], close: true), fillP(coat))
    ..drawPath(_swoop(const Offset(-16, -31), [(const Offset(-10, -31), const Offset(-8, -25)), (const Offset(-13, -25), const Offset(-16, -29))], close: true), fillP(dark))
    ..drawCircle(const Offset(-21, -28.4), 0.9, fillP(const Color(0xFF3B2A22)));
  if (kid) return;
  c
    ..drawPath(_swoop(const Offset(-18, -33), [(const Offset(-17, -41), const Offset(-10, -41))]), strokeP(const Color(0xFF8C7A66), 2.3))
    ..drawPath(_swoop(const Offset(-25, -23), [(const Offset(-25, -18), const Offset(-22, -17))]), strokeP(dark, 2));
}

/// Hives as they are in the country: clay pipes laid on each other.
void _farmHives(Canvas plain, CrayonCanvas c, double t) {
  _hivesArt(plain, c);
  for (final o in const [Offset(-20, -24), Offset(20, -28), Offset(-12, -33)]) {
    _at(c, o, 1, () => _beeArt(c, 0));
  }
}

void _hivesArt(Canvas plain, CrayonCanvas c) {
  _ground(plain, const Rect.fromLTRB(-26, -2, 26, 9));
  for (final (y, n) in const [(0.0, 3), (-11.5, 2), (-22.0, 1)]) {
    for (var i = 0; i < n; i++) {
      final x = (i - (n - 1) / 2) * 15.0;
      c
        ..drawPath(_poly([Offset(x - 6.5, y - 6), Offset(x + 2, y - 13), Offset(x + 14, y - 9), Offset(x + 6.5, y + 2)]), fillP(_mix(_outMud, _dark, 0.12)))
        ..drawCircle(Offset(x, y), 7, fillP(_outMud))
        ..drawCircle(Offset(x, y + 1), 2, fillP(const Color(0xFF6E4630)));
    }
  }
}

void _beeArt(CrayonCanvas c, double t) => c
  ..drawOval(Rect.fromCenter(center: Offset.zero, width: 5.4, height: 3.8), fillP(const Color(0xFFF2B93B)))
  ..drawLine(const Offset(0, -1.8), const Offset(0, 1.8), strokeP(const Color(0xFF4A3020), 1))
  ..drawOval(Rect.fromCenter(center: Offset(0.6, -3.2 + t * 1.2), width: 3.4, height: 3 - t * 1.4), fillP(const Color(0xFFF4F4F0)));

/// A felucca, tied at the bank; the wind in its sail over its pages.
void _farmBoat(Canvas plain, CrayonCanvas c, double t) {
  final full = t * 9;
  plain.drawOval(const Rect.fromLTRB(-25, 3, 27, 12), Paint()..color = const Color(0x332B4A60));
  c
    ..drawLine(const Offset(-3, 2), const Offset(-5, -56), strokeP(_dark, 2.6))
    ..drawPath(_swoop(const Offset(-15, -50), [(Offset(20 + full, -42 + full * 0.4), const Offset(26, -8)), (Offset(8 + full * 0.5, -3 - full * 0.3), const Offset(-6, -6)), (Offset(-2 + full, -30), const Offset(-15, -50))], close: true), fillP(const Color(0xFFFFF8E6)))
    ..drawLine(const Offset(-20, -53), const Offset(27, -7), strokeP(_outLog, 2.4))
    ..drawPath(_swoop(const Offset(-28, -7), [(const Offset(0, 2), const Offset(30, -8)), (const Offset(24, 9), const Offset(10, 10)), (const Offset(-8, 11), const Offset(-16, 9)), (const Offset(-26, 5), const Offset(-28, -7))], close: true), fillP(_teal))
    ..drawPath(_swoop(const Offset(-27, -4), [(const Offset(0, 5), const Offset(28, -5))]), strokeP(_cream, 1.8));
}

// ------------------------------------------------------------------ the radio

const _radioBox = Rect.fromLTRB(100, 84, 138, 122);
void _radioAlone(Canvas plain, CrayonCanvas c, double t) => _radio(c, lit: false);

/// الراديو, on the corner of the bookcase.
void _radio(CrayonCanvas c, {required bool lit}) {
  const x0 = 0.1, x1 = 1.17, y0 = 3.75, y1 = 4.4, z0 = 4.9, z1 = 5.8;
  _box(c, x0, y0, z0, x1, y1, z1, const Color(0xFFB87848));
  c
    ..drawPath(_alongX(y1, x0 + 0.09, z0 + 0.38, x1 - 0.09, z1 - 0.1), fillP(const Color(0xFFEBD3A0)))
    ..drawPath(_alongX(y1, x0 + 0.26, z0 + 0.1, x1 - 0.26, z0 + 0.29), fillP(lit ? const Color(0xFFFFE27A) : const Color(0xFFCFA468)));
  for (final x in const [x0 + 0.13, x1 - 0.13]) {
    c.drawCircle(roomAt(x, y1, z0 + 0.19), 1.4, fillP(_gold));
  }
  for (var i = 1; i < 5; i++) {
    final x = x0 + 0.08 + i * 0.18;
    c.drawLine(roomAt(x, y1, z0 + 0.43), roomAt(x, y1, z1 - 0.15), strokeP(const Color(0xFFC79F62), 0.9));
  }
}

/// The radio over the room's own picture: in pencil while it's on its way, and
/// coloured in as [come] goes from 0 to 1.
class RadioPainter extends CustomPainter {
  static final place = _radioBox.inflate(30);
  final double come;
  final double night;
  const RadioPainter(this.come, {this.night = 0});

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(-place.left, -place.top);
    final mid = _radioBox.center;
    if (come < 1) {
      // drawn twice as large and made small, so the lead stays thin
      _radio(PencilCanvas(canvas), lit: false);
    }
    if (come > 0) {
      final shine = math.sin(come.clamp(0.0, 1.0) * math.pi);
      if (shine > 0.02) canvas.drawCircle(mid, 34, Paint()..shader = RadialGradient(colors: [const Color(0xF2FFF6CF).withValues(alpha: 0.9 * shine), const Color(0xFFFFE28A).withValues(alpha: 0.6 * shine), const Color(0x00FFD36A)], stops: const [0.35, 0.68, 1]).createShader(Rect.fromCircle(center: mid, radius: 34)));
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(_radioBox.left - 4, _radioBox.top - 4, _radioBox.left - 4 + (_radioBox.width + 8) * Curves.easeInOut.transform(((come - 0.1) / 0.5).clamp(0.0, 1.0)), _radioBox.bottom + 4));
      _radio(CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), lit: come > 0.6 || night > 0.4);
      canvas.restore();
      // it's on for a moment
      if (come > 0.6 && come < 1) {
        final from = roomAt(0.2, 4.4, 5.0);
        for (var i = 0; i < 3; i++) {
          canvas.drawArc(Rect.fromCircle(center: from, radius: 7.5 + i * 5), math.pi * 0.66, 1.05, false, strokeP(const Color(0xFFB4463A).withValues(alpha: (1 - i * 0.2) * math.min(1, (1 - come) * 6)), 1.9)..strokeCap = StrokeCap.round);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(RadioPainter old) => old.come != come || old.night != night;
}
