part of 'room.dart';

/// The Egyptian country house from outside, with its yard: the house as it's
/// seen from the lane, before its front opens on the rooms. In a box of
/// [outSize], with a corner of its own.
const outSize = Size(390, 560);
Offset outAt(double x, double y, [double z = 0]) => Offset(192 + (x - y) * 13.5, 196 + (x + y) * 6.9 - z * 13.5);
const _out = _OutIso(outAt);

const _outMud = Color(0xFFE2B47C), _outLime = Color(0xFFF6E8CC), _outGround = Color(0xFFEFCF9C), _outShadeMud = Color(0xFFCB9B69);
const _outTop = 5.0, _outLog = Color(0xFFA9764A);

/// One thing outside, drawn by itself so it can move by itself.
class CountryPart {
  final String name;
  final Rect box;
  final int frames;
  final void Function(Canvas plain, CrayonCanvas c, double t) draw;
  const CountryPart(this.name, this.box, this.draw, {this.frames = 1});
}

/// Everything outside the country house, each drawn by itself: where its box
/// stands round its own foot, and how many pages its movement takes.
final countryParts = <CountryPart>[
  const CountryPart('sky', Rect.fromLTWH(-70, -260, 530, 520), _outSky),
  const CountryPart('night', Rect.fromLTWH(-70, -260, 530, 520), _outNight),
  CountryPart('sun', const Rect.fromLTRB(-44, -44, 44, 44), (p, c, t) {
    p.drawCircle(Offset.zero, 30, Paint()
      ..color = const Color(0x77FFF3B0)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    c.drawCircle(Offset.zero, 19, fillP(const Color(0xFFFFCE45)));
  }),
  CountryPart('moon', const Rect.fromLTRB(-44, -44, 44, 44), (p, c, t) {
    p.drawCircle(Offset.zero, 30, Paint()
      ..color = const Color(0x44FFF3B0)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    c.drawPath(_swoop(const Offset(4, -19), [(const Offset(-16, 0), const Offset(4, 19)), (const Offset(-24, 18), const Offset(-22, -2)), (const Offset(-18, -20), const Offset(4, -19))], close: true), fillP(const Color(0xFFFFEDB0)));
  }),
  const CountryPart('far', Rect.fromLTRB(-70, 150, 460, 420), _outFar),
  const CountryPart('mosque', Rect.fromLTRB(-90, -180, 90, 20), _outMosque, frames: 2),
  const CountryPart('yard', Rect.fromLTWH(-70, 226, 530, 644), _outYard),
  const CountryPart('tower', Rect.fromLTRB(-34, -148, 34, 8), _outTower),
  CountryPart('palm', const Rect.fromLTRB(-64, -214, 72, 8), (p, c, t) => countryPalm(c, Offset.zero, 150, 1.05, lean: 10, dates: true)),
  CountryPart('palmlow', const Rect.fromLTRB(-58, -150, 60, 8), (p, c, t) => countryPalm(c, Offset.zero, 96, 0.9, lean: -7, dates: true)),
  const CountryPart('tree', Rect.fromLTRB(-62, -118, 62, 10), _outTree),
  const CountryPart('base', Rect.fromLTRB(-12, 180, 400, 408), _outBase),
  const CountryPart('within', Rect.fromLTRB(66, 100, 362, 302), _outWithin),
  const CountryPart('upper', Rect.fromLTRB(120, 120, 264, 200), _outUpper),
  const CountryPart('cut', Rect.fromLTRB(66, 60, 360, 320), _outCut),
  const CountryPart('front', Rect.fromLTRB(66, 60, 360, 320), _outFront),
  const CountryPart('wingroof', Rect.fromLTRB(80, 130, 262, 216), _outWingRoof),
  const CountryPart('terrace', Rect.fromLTRB(180, 84, 350, 240), _outTerrace),
  const CountryPart('roof', Rect.fromLTRB(126, 40, 260, 146), _outRoof),
  const CountryPart('bench', Rect.fromLTRB(120, 200, 330, 314), _outBench),
  const CountryPart('door', Rect.fromLTRB(196, 218, 252, 290), _outDoor, frames: 5),
  const CountryPart('shutup', Rect.fromLTRB(118, 108, 180, 176), _outShutUp, frames: 4),
  const CountryPart('oven', Rect.fromLTRB(-38, -52, 38, 22), _outOven),
  const CountryPart('kanoon', Rect.fromLTRB(-30, -30, 30, 22), _outKanoon),
  const CountryPart('kettle', Rect.fromLTRB(-16, -24, 16, 6), _outKettle, frames: 2),
  const CountryPart('flame', Rect.fromLTRB(-9, -16, 9, 4), _outFlame, frames: 4),
  const CountryPart('walls', Rect.fromLTRB(8, 238, 382, 384), _outWalls),
  const CountryPart('gate', Rect.fromLTRB(226, 268, 318, 360), _outGate, frames: 4),
  const CountryPart('wheelbed', Rect.fromLTRB(-56, -30, 62, 46), _outWheelBed),
  const CountryPart('wheelback', Rect.fromLTRB(-48, -54, 56, 52), _wheelBack),
  const CountryPart('wheelpot', Rect.fromLTRB(-10, -11, 10, 9), _wheelPotArt, frames: 2),
  const CountryPart('wheelspokes', Rect.fromLTRB(-42, -46, 42, 46), _wheelSpokes),
  const CountryPart('ripple', Rect.fromLTRB(-16, -5, 16, 5), _outRipple),
  const CountryPart('glint', Rect.fromLTRB(-7, -7, 7, 7), _outGlint),
  const CountryPart('ring', Rect.fromLTRB(-22, -10, 22, 10), _outRing),
  const CountryPart('drop', Rect.fromLTRB(-4, -5, 4, 5), _outDrop),
  const CountryPart('wheelfront', Rect.fromLTRB(-56, -30, 62, 46), _outWheelFront),
  const CountryPart('duck', Rect.fromLTRB(-17, -22, 20, 10), _outDuck, frames: 3),
  const CountryPart('hen', Rect.fromLTRB(-17, -24, 20, 6), _outHen, frames: 7),
  const CountryPart('donkeybody', Rect.fromLTRB(-36, -30, 36, 12), _donkeyBody),
  const CountryPart('donkeytail', Rect.fromLTRB(20, -14, 40, 12), _donkeyTail),
  const CountryPart('donkeyhead', Rect.fromLTRB(-42, -50, 6, 4), _donkeyHead, frames: 5),
  CountryPart('lampout', const Rect.fromLTRB(-23, -8, 23, 38), (p, c, t) => _outLamp(c, Offset.zero, 0.62, on: t > 0.5), frames: 2),
  CountryPart('jarout', const Rect.fromLTRB(-16, -46, 16, 5), (p, c, t) => countryJar(c, const Offset(0, 1), 0.78, const Color(0xFFC07A4C), stand: true)),
  CountryPart('catout', const Rect.fromLTRB(-20, -22, 20, 10), (p, c, t) => _outSmall(p, c, 0.72, t, false), frames: 6),
  CountryPart('catoutup', const Rect.fromLTRB(-20, -24, 20, 10), (p, c, t) => _outSmall(p, c, 0.72, t, true), frames: 6),
  const CountryPart('pigeon', Rect.fromLTRB(-14, -14, 14, 12), _outPigeon, frames: 4),
  const CountryPart('reeds', Rect.fromLTRB(-34, -60, 34, 6), _outReeds),
  const CountryPart('lit', Rect.fromLTRB(-20, 20, 410, 400), _outLit, frames: 2),
  ...farmParts,
];


/// A corner view with its own origin, so the inside and the outside share one hand.
class _OutIso {
  final Offset Function(double x, double y, [double z]) at;
  const _OutIso(this.at);

  Path flat(double x0, double y0, double x1, double y1, [double z = 0]) => _poly([at(x0, y0, z), at(x1, y0, z), at(x1, y1, z), at(x0, y1, z)]);
  Path alongX(double y, double x0, double z0, double x1, double z1) => _poly([at(x0, y, z0), at(x1, y, z0), at(x1, y, z1), at(x0, y, z1)]);
  Path alongY(double x, double y0, double z0, double y1, double z1) => _poly([at(x, y0, z0), at(x, y1, z0), at(x, y1, z1), at(x, y0, z1)]);
  void box(Canvas c, double x0, double y0, double z0, double x1, double y1, double z1, Color color, {Color? top, Color? side}) => c
    ..drawPath(alongX(y1, x0, z0, x1, z1), fillP(color))
    ..drawPath(alongY(x1, y0, z0, y1, z1), fillP(side ?? _shade(color, 0.16)))
    ..drawPath(flat(x0, y0, x1, y1, z1), fillP(top ?? _tint(color)));

  /// A round-headed opening on the wall along x (at [y]) or along y (at [x]).
  Path archX(double y, double x0, double z0, double x1, double z1) => _arch((u, z) => at(u, y, z), x0, z0, x1, z1);
  Path archY(double x, double y0, double z0, double y1, double z1) => _arch((u, z) => at(x, u, z), y0, z0, y1, z1);
  Path _arch(Offset Function(double, double) p, double a, double low, double b, double high) {
    final r = (b - a) / 2, spring = high - r * 1.05;
    return _poly([p(a, low), for (var i = 0; i <= 14; i++) p(a + r - math.cos(i / 14 * math.pi) * r, spring + math.sin(i / 14 * math.pi) * (high - spring)), p(b, low)]);
  }
}

void _blush(Canvas plain, Path p, Color color, [double a = 0.6]) => plain.drawPath(p, Paint()..color = color.withValues(alpha: a));

void _outSmall(Canvas plain, CrayonCanvas c, double k, double t, bool awake) {
  plain.save();
  plain.scale(k);
  _outCat(c, t, awake);
  plain.restore();
}

/// The app's own cat, asleep and then not.
void _outCat(Canvas c, double t, bool awake) {
  const at = Offset.zero, fur = Color(0xFFE0934F), stripe = Color(0xFFA85F2E);
  final w = t * 2 * math.pi, up = math.sin(w) * 0.9, tail = math.sin(w) * (awake ? 5 : 2);
  c.drawPath(
      Path()
        ..moveTo(at.dx - 17, at.dy)
        ..cubicTo(at.dx - 18, at.dy - 14 - up, at.dx + 2, at.dy - 18 - up, at.dx + 13, at.dy - 9 - up * 0.5)
        ..cubicTo(at.dx + 21, at.dy - 2, at.dx + 13, at.dy + 5, at.dx, at.dy + 5)
        ..cubicTo(at.dx - 10, at.dy + 5, at.dx - 17, at.dy + 4, at.dx - 17, at.dy)
        ..close(),
      fillP(fur));
  for (var i = 0; i < 3; i++) {
    c.drawLine(at + Offset(-1.0 + i * 5, -14 + i * 1.4 - up), at + Offset(1.0 + i * 5, -8.5 + i * 1.4 - up), strokeP(stripe, 1.8));
  }
  c.drawPath(
      Path()
        ..moveTo(at.dx + 15, at.dy + 1)
        ..quadraticBezierTo(at.dx + 10, at.dy + 9, at.dx - 3, at.dy + 5 + tail * 0.5),
      strokeP(stripe, 4.4));
  final h = at + Offset(-12, (awake ? -11 : -5) - up * 0.4);
  c
    ..drawPath(_poly([h + const Offset(-8, -3), h + const Offset(-7, -11), h + const Offset(-1.5, -7)]), fillP(fur))
    ..drawPath(_poly([h + const Offset(8, -3), h + const Offset(6.5, -11), h + const Offset(1.5, -7)]), fillP(fur))
    ..drawOval(Rect.fromCenter(center: h, width: 18, height: 15), fillP(_tint(fur, 0.12)));
  for (final side in const [-1.0, 1.0]) {
    c.drawArc(Rect.fromCenter(center: h + Offset(side * 3.8, -0.5), width: 4.4, height: 3.6), awake ? math.pi + 0.2 : 0.2, math.pi - 0.4, false, strokeP(const Color(0xFF4A2E1E), 1.1));
  }
  c.drawCircle(h + const Offset(0, 2.4), 1.1, fillP(const Color(0xFFC05B5B)));
}

/// اللمبة الجاز: a brass storm lamp hanging from its handle at [top].
void _outLamp(CrayonCanvas c, Offset top, double k, {required bool on}) {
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

// ------------------------------------------------------------------- around

void _outWash(Canvas plain, Rect all, Color col) {
  final pen = Paint()
    ..color = col
    ..strokeWidth = 1.2;
  for (var x = all.left - all.height; x < all.right; x += 7) {
    plain.drawLine(Offset(x, all.bottom), Offset(x + all.height * 0.78, all.top), pen);
  }
}

void _outSky(Canvas plain, CrayonCanvas c, double t) {
  const all = Rect.fromLTWH(-70, -260, 530, 520);
  plain.drawRect(all, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.1, 0.9], colors: [Color(0xFF9DD2E8), Color(0xFFFCEFD0)]).createShader(all));
  _outWash(plain, all, Colors.white.withValues(alpha: 0.26));
  for (final (x, y, k) in const [(70.0, -30.0, 1.0), (178.0, -96.0, 0.7)]) {
    c.drawPath(
        Path()
          ..moveTo(x - 26 * k, y)
          ..cubicTo(x - 30 * k, y - 14 * k, x - 10 * k, y - 18 * k, x - 6 * k, y - 11 * k)
          ..cubicTo(x, y - 24 * k, x + 20 * k, y - 18 * k, x + 17 * k, y - 8 * k)
          ..cubicTo(x + 32 * k, y - 10 * k, x + 32 * k, y + 2 * k, x + 24 * k, y)
          ..close(),
        fillP(const Color(0xFFFFFAEE)));
  }
}

void _outNight(Canvas plain, CrayonCanvas c, double t) {
  const all = Rect.fromLTWH(-70, -260, 530, 520);
  plain.drawRect(all, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, stops: [0.1, 0.62, 0.95], colors: [Color(0xFF26335C), Color(0xFF5B6796), Color(0xFFDDA79B)]).createShader(all));
  _outWash(plain, all, Colors.white.withValues(alpha: 0.07));
  final r = math.Random(4);
  for (var i = 0; i < 46; i++) {
    final o = Offset(-60 + r.nextDouble() * 510, -250 + r.nextDouble() * 370);
    i % 5 == 0 ? sparkle(plain, o, 3.6, const Color(0xFFFFF0C0)) : plain.drawCircle(o, 0.9, Paint()..color = const Color(0xCCFFF3D0));
  }
}

/// The fields a long way off.
void _outFar(Canvas plain, CrayonCanvas c, double t) {
  Path strip(double y, double b, List<double> w) => Path()
    ..moveTo(-70, y)
    ..cubicTo(60, y + w[0], 150, y + w[1], 230, y + w[2])
    ..cubicTo(310, y + w[3], 380, y + w[4], 460, y + w[5])
    ..lineTo(460, b)
    ..lineTo(-70, b)
    ..close();
  for (final (x, h) in const [(-30.0, 26.0), (-8.0, 34.0), (14.0, 24.0), (404.0, 32.0), (426.0, 24.0)]) {
    countryPalm(c, Offset(x, 204), h, 0.4, lean: 2);
  }
  c
    ..drawPath(strip(196, 330, const [-8, 4, 0, -4, 6, 0]), fillP(const Color(0xFFB4D384)))
    ..drawPath(strip(214, 420, const [6, -2, 4, 8, -2, 2]), fillP(const Color(0xFF93C070)));
  // plots, ploughed this way and that
  const wheat = Color(0xFFEACB6C), beans = Color(0xFF7DAE5E);
  for (final (p, col) in [
    (_poly(const [Offset(-70, 232), Offset(6, 222), Offset(44, 244), Offset(-70, 276)]), beans),
    (_poly(const [Offset(352, 236), Offset(460, 222), Offset(460, 296), Offset(400, 268)]), wheat),
  ]) {
    c.drawPath(p, fillP(col));
  }
}

/// The ground the house stands on, the canal past it and the lane to its gate.
void _outYard(Canvas plain, CrayonCanvas c, double t) {
  c.drawPath(
      Path()
        ..moveTo(-70, 300)
        ..cubicTo(0, 262, 70, 236, 190, 238)
        ..cubicTo(320, 238, 380, 262, 460, 292)
        ..lineTo(460, 880)
        ..lineTo(-70, 880)
        ..close(),
      fillP(const Color(0xFFE9C48C)));
  // the canal comes past the wall, and on between the land and the lane
  c.drawPath(FarmPlaces.canal, fillP(const Color(0xFF8CC6DC)));
  // the land of this bank: what is planted on it is the user's own
  c.drawPath(_swoop(const Offset(-70, 396), [(const Offset(-20, 404), const Offset(8, 422)), (const Offset(60, 444), const Offset(108, 466)), (const Offset(176, 502), const Offset(194, 550)), (const Offset(212, 640), const Offset(198, 880)), (const Offset(0, 880), const Offset(-70, 880))], close: true), fillP(const Color(0xFF9CC878)));
  for (var i = 0; i < 12; i++) {
    final y = 430.0 + i * 33;
    c.drawPath(_swoop(Offset(-70, y), [(Offset(20, y + 26), Offset(i < 3 ? 92.0 + i * 36 : 190, y + (i < 3 ? 66 + i * 16 : 104)))]), strokeP(const Color(0x8C7BAF5C), 1.3));
  }
  // the lane, trodden to the gate
  _blush(plain, _swoop(const Offset(262, 332), [(const Offset(300, 380), const Offset(276, 470)), (const Offset(262, 600), const Offset(274, 880)), (const Offset(360, 880), const Offset(384, 880)), (const Offset(340, 600), const Offset(356, 480)), (const Offset(372, 380), const Offset(292, 322))], close: true), const Color(0xFFF8E3B8), 0.8);
  final r = math.Random(9);
  for (var i = 0; i < 46; i++) {
    final o = Offset(258 + r.nextDouble() * 192, 350 + r.nextDouble() * 500);
    plain.drawOval(Rect.fromCenter(center: o, width: 3 + r.nextDouble() * 3, height: 1.8), Paint()..color = const Color(0x44A0703C));
  }
  void tuft(double x, double y) {
    for (final (dx, h) in const [(-4.0, 7.0), (-1.0, 10.0), (2.0, 8.0), (5.0, 6.0)]) {
      c.drawLine(Offset(x + dx * 0.5, y), Offset(x + dx * 1.5, y - h), strokeP(const Color(0xFF7BAF5C), 1.7));
    }
  }

  for (final (x, y) in const [(256.0, 548.0), (366.0, 404.0), (262.0, 700.0), (62.0, 342.0), (120.0, 380.0)]) {
    tuft(x, y);
  }
}

/// برج الحمام, with pots for nests.
void _outTower(Canvas plain, CrayonCanvas c, double t) {
  c.drawPath(
      _swoop(const Offset(-29, 0), [(const Offset(-28, -70), const Offset(-20, -112)), (const Offset(-16, -134), const Offset(0, -136)), (const Offset(16, -134), const Offset(20, -112)), (const Offset(28, -70), const Offset(29, 0)), (const Offset(0, 7), const Offset(-29, 0))], close: true),
      fillP(_outMud));
  c.drawOval(Rect.fromCenter(center: const Offset(0, -134), width: 15, height: 5.5), fillP(const Color(0xFF8A5B38)));
  c.drawPath(_swoop(const Offset(-7, 3), [(const Offset(-7, -18), const Offset(0, -19)), (const Offset(7, -18), const Offset(7, 3))], close: true), fillP(const Color(0xFF8A5B38)));
  for (final (y, w) in const [(-40.0, 27.0), (-78.0, 24.0), (-108.0, 19.0)]) {
    for (final s in const [-1.0, 1.0]) {
      c.drawLine(Offset(s * w * 0.9, y), Offset(s * (w + 6), y - 2), strokeP(_dark, 2));
      c.drawLine(Offset(s * 6, y + 5), Offset(s * 13, y + 2), strokeP(_dark, 1.8));
    }
  }
  for (final (x, y) in const [(-10.0, -58.0), (10.0, -58.0), (0.0, -90.0)]) {
    c
      ..drawCircle(Offset(x, y), 5, fillP(_clay))
      ..drawCircle(Offset(x + 0.4, y - 0.6), 2.4, fillP(const Color(0xFF6E3E2A)));
  }
  for (final (x, y) in const [(-8.0, -114.0), (8.0, -114.0), (-13.0, -76.0), (13.0, -76.0), (0.0, -34.0)]) {
    plain.drawPath(_swoop(Offset(x - 2.4, y + 3), [(Offset(x - 2.4, y - 4), Offset(x, y - 4)), (Offset(x + 2.4, y - 4), Offset(x + 2.4, y + 3))], close: true), Paint()..color = const Color(0xFF7D5033));
  }
}

/// A sycamore fig.
void _outTree(Canvas plain, CrayonCanvas c, double t) {
  c.drawPath(
      _swoop(const Offset(-9, 3), [(const Offset(-5, -18), const Offset(-7, -34)), (const Offset(-16, -48), const Offset(-22, -56)), (const Offset(-10, -52), const Offset(-2, -42)), (const Offset(2, -54), const Offset(0, -64)), (const Offset(8, -52), const Offset(7, -42)), (const Offset(16, -50), const Offset(24, -54)), (const Offset(14, -40), const Offset(9, -30)), (const Offset(7, -12), const Offset(12, 3)), (const Offset(2, 7), const Offset(-9, 3))], close: true),
      fillP(const Color(0xFF9A6B45)));
  void puff(double x, double y, double r, Color col) {
    final p = Path();
    for (var i = 0; i <= 9; i++) {
      final a = i / 9 * 2 * math.pi, o = Offset(x + math.cos(a) * r, y + math.sin(a) * r * 0.78), m = (i - 0.5) / 9 * 2 * math.pi, q = Offset(x + math.cos(m) * r * 1.3, y + math.sin(m) * r * 1.02);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.quadraticBezierTo(q.dx, q.dy, o.dx, o.dy);
    }
    c.drawPath(p..close(), fillP(col));
  }

  puff(-34, -58, 19, const Color(0xFF5F9A55));
  puff(34, -58, 19, const Color(0xFF5F9A55));
  puff(-16, -82, 22, const Color(0xFF79B063));
  puff(22, -80, 21, const Color(0xFF79B063));
  puff(2, -60, 19, const Color(0xFF8CBF70));
  puff(2, -95, 14, const Color(0xFF9CCB7C));
}

// --------------------------------------------------------------------- house

void _outLogs(CrayonCanvas c, Offset Function(double u) at, Offset way, int n) {
  for (var i = 0; i < n; i++) {
    final e = at((i + 0.5) / n);
    c.plain
      ..drawLine(e, e + way * 0.9, strokeP(_shade(_outLog, 0.25), 6))
      ..drawLine(e, e + way * 0.9, strokeP(_outLog, 4.4))
      ..drawCircle(e + way, 3, Paint()..color = _shade(_outLog, 0.25))
      ..drawCircle(e + way, 2.1, Paint()..color = const Color(0xFFE3B988));
  }
}

/// The house is one house: shut, all of these stand together; when it opens, its
/// roofs and its near walls go, and the rooms are there in their places.
///
/// Where each room is in it, from its back corner: a step of a room is
/// [cellStep] of a step out here.
const cellStep = 0.45, _cellSide = 4.5, _cellHigh = 3.6;
const roomCell = (0.0, 0.0, 5.0), libraryCell = (0.0, 3.5, 0.0), majlisCell = (4.5, -0.5, 0.0);

/// The yard, and what stays at the back when the house is open.
void _outBase(Canvas plain, CrayonCanvas c, double t) {
  plain.drawPath(_out.flat(-0.2, -0.2, 13.4, 13.2).shift(const Offset(2, 5)), Paint()
    ..color = const Color(0x38352A40)
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
  // the yard, and the walls behind it
  c.drawPath(_out.flat(0, 0, 13, 12.6), fillP(_outGround));
  _blush(plain, _out.flat(4.6, 4.2, 12.6, 12.2), const Color(0xFFFAE6BC), 0.5);
  _flecks(plain, _out.flat(4.6, 4.2, 12.6, 12.2), 6, 40);
  _out.box(c, 11, 0, 0, 13, 0.4, 1.7, _outMud, top: _tint(_outMud, 0.3));
  _out.box(c, 0, 8, 0, 0.4, 12.6, 1.7, _outMud, side: _outShadeMud, top: _tint(_outMud, 0.3));
}

/// Inside, where no room is: under the one upstairs, and the end of the wing.
void _outWithin(Canvas plain, CrayonCanvas c, double t) {
  final inner = _mix(_outMud, _outLime, 0.35), dim = _mix(_outMud, _dark, 0.1);
  // the back of the wings, as high as the house is
  _out.box(c, 4.5, -0.75, 0, 11, -0.5, _outTop, inner, side: dim, top: _outLime);
  _out.box(c, -0.25, 3.5, 0, 0, 8, _outTop, dim, side: inner, top: _outLime);
  _out.box(c, 0, -0.5, 0, 4.5, 3.5, _outTop, inner, side: dim, top: _outLime);
  // the end of the wing: the store, its jars and sacks
  c.drawPath(_out.flat(9, -0.5, 11, 4), fillP(const Color(0xFFD9986A)));
  c.drawPath(_out.flat(9.4, 0.9, 10.6, 3.2, 0.02), fillP(_kilim));
  for (final y in const [1.4, 2.0, 2.6]) {
    c.drawPath(_out.flat(9.4, y, 10.6, y + 0.16, 0.03), fillP(_cream));
  }
  countryJar(c, outAt(9.7, 0.1), 0.62, _clay);
  countryJar(c, outAt(10.5, 0.1), 0.5, const Color(0xFFB86A48));
}

/// The floor of the room upstairs.
void _outUpper(Canvas plain, CrayonCanvas c, double t) => _out.box(c, 0, 0, _outTop - 0.35, 4.5, 4.5, _outTop, _mix(_outMud, _outLime, 0.5), side: _mix(_outMud, _dark, 0.08), top: _outLime);

/// The walls where they were cut, over the rooms: their tops at the back, and
/// a low edge where the near ones stood.
void _outCut(Canvas plain, CrayonCanvas c, double t) {
  const top = Color(0xFFF7E7C6);
  final front = _mix(_outMud, _outLime, 0.25), side = _mix(_outMud, _dark, 0.1);
  for (final (x, y, z) in const [libraryCell, majlisCell, roomCell]) {
    const a = _cellSide, h = _cellHigh, w = 0.22;
    c
      ..drawPath(_poly([outAt(x, y, z + h), outAt(x, y + a, z + h), outAt(x - w, y + a, z + h), outAt(x - w, y - w, z + h), outAt(x + a, y - w, z + h), outAt(x + a, y, z + h)]), fillP(top))
      ..drawPath(_out.alongX(y + a, x - w, z, x, z + h), fillP(front))
      ..drawPath(_out.alongY(x + a, y - w, z, y, z + h), fillP(side));
  }
  void low(double x0, double y0, double x1, double y1, [double z = 0]) => _out.box(c, x0, y0, z, x1, y1, z + 0.34, front, side: side, top: top);
  low(0, 4.3, 4.5, 4.5, _outTop);
  low(4.3, 0, 4.5, 4.5, _outTop);
  low(0, 7.8, 4.5, 8);
  low(4.3, 4, 4.5, 8);
  low(4.5, 3.8, 5.9, 4);
  low(8.1, 3.8, 11, 4); // the doorway is left open between them
  low(10.8, -0.5, 11, 4);
  // the first steps of the stairs
  for (var i = 7; i < 9; i++) {
    _out.box(c, i * 0.5, 8, 0, i * 0.5 + 0.5, 9.1, (9 - i) * 0.5, _mix(_outMud, _outLime, 0.1), side: side, top: _tint(_outMud, 0.5));
  }
}

/// The near walls, with the door and the windows.
void _outFront(Canvas plain, CrayonCanvas c, double t) {
  const toY = Offset(-4.6, 2.4), toX = Offset(4.6, 2.4);
  final s1 = _mix(_outMud, _dark, 0.13), up = _mix(_outMud, _outLime, 0.3);
  const hi = 9.0;
  // the wing to the left, and the one behind the yard
  c
    ..drawPath(_out.alongX(8, 0, 0, 4.5, _outTop), fillP(_outMud))
    ..drawPath(_out.alongY(4.5, 0, 0, 8, _outTop), fillP(s1))
    ..drawPath(_out.alongX(4, 4.5, 0, 11, _outTop), fillP(_mix(_outMud, _outLime, 0.18)))
    ..drawPath(_out.alongY(11, 0, 0, 4, _outTop), fillP(s1));
  _flecks(plain, _out.alongX(4, 4.5, 0, 11, _outTop), 4, 34);
  _flecks(plain, _out.alongY(4.5, 4, 0, 8, _outTop), 7, 20);
  // the room upstairs
  c
    ..drawPath(_out.alongX(4.5, 0, _outTop, 4.5, hi), fillP(up))
    ..drawPath(_out.alongY(4.5, 0, _outTop, 4.5, hi), fillP(_mix(_outMud, _dark, 0.08)));
  _flecks(plain, _out.alongX(4.5, 0, _outTop, 4.5, hi), 14, 16);
  c
    ..drawPath(_out.alongX(4.5, 1.3, 6.05, 3.1, 7.95), fillP(_dark))
    ..drawPath(_out.alongX(4.5, 1.45, 6.2, 2.95, 7.8), fillP(const Color(0xFFF7D089)))
    ..drawLine(outAt(2.2, 4.5, 6.2), outAt(2.2, 4.5, 7.8), strokeP(_dark, 1.2));
  _outLogs(c, (u) => outAt(0.2 + u * 4.1, 4.5, 8.55), toY, 4);
  c.drawPath(_out.alongY(4.5, 1.3, _outTop, 2.5, 7.9), fillP(const Color(0xFF9A6644)));
  _outLogs(c, (u) => outAt(4.7 + u * 6.2, 4, 4.45), toY, 6);
  _outLogs(c, (u) => outAt(4.5, 4.4 + u * 3.5, 4.45), toX, 3);
  // limewash round the foot, and a painted line
  const wash = Color(0xFF9CCABB);
  c
    ..drawPath(_out.alongX(4, 4.5, 0, 11, 0.95), fillP(wash))
    ..drawPath(_out.alongY(4.5, 4, 0, 8, 0.95), fillP(_shade(wash, 0.1)))
    ..drawLine(outAt(4.5, 4, 0.95), outAt(11, 4, 0.95), strokeP(_kilim, 1.5))
    ..drawLine(outAt(4.5, 4, 0.95), outAt(4.5, 8, 0.95), strokeP(_kilim, 1.5));
  // the door: limewash, and what was painted round it for the feast
  c
    ..drawPath(_out.archX(4, 5.55, 0, 8.45, 4.15), fillP(_outLime))
    ..drawPath(_out.archX(4, 5.85, 0, 8.15, 3.8), strokeP(_teal, 1.7));
  for (var i = 0; i < 9; i++) {
    final k = i / 8 * math.pi, x = 7.0 - math.cos(k) * 1.28, z = 2.45 + math.sin(k) * 1.5;
    plain.drawCircle(outAt(x, 4, z), 1.5, Paint()..color = const [_kilim, _gold, _teal][i % 3]);
  }
  final hole = _out.alongX(4, 6.1, 0, 7.9, 3.2);
  c.drawPath(hole, fillP(const Color(0xFF6E4630)));
  plain.save();
  plain.clipPath(hole);
  plain.drawRect(hole.getBounds(), Paint()..shader = const RadialGradient(radius: 0.8, colors: [Color(0xFFFFD98A), Color(0xFFB5733F)]).createShader(hole.getBounds()));
  c
    ..drawPath(_out.flat(6.1, 2.6, 7.9, 4), fillP(const Color(0xFFD9986A)))
    ..drawPath(_out.flat(6.45, 2.9, 7.6, 3.9, 0.02), fillP(_blue));
  plain.restore();
  _out.box(c, 5.9, 4, 0, 8.1, 4.45, 0.16, _outLime);
  // a window over the bench, one on the wing with peppers and garlic by it
  c
    ..drawPath(_out.alongX(4, 9.0, 1.9, 10.4, 3.5), fillP(_dark))
    ..drawPath(_out.alongX(4, 9.14, 2.04, 10.26, 3.36), fillP(const Color(0xFFF7D089)))
    ..drawPath(_out.alongX(4, 8.5, 1.95, 9.05, 3.45), fillP(_teal))
    ..drawPath(_out.alongX(4, 10.35, 1.95, 10.9, 3.45), fillP(_teal))
    ..drawPath(_out.alongY(4.5, 5.0, 1.9, 6.3, 3.4), fillP(_dark))
    ..drawPath(_out.alongY(4.5, 5.14, 2.04, 6.16, 3.26), fillP(const Color(0xFFF2C377)));
  c.drawPath(_swoop(outAt(4.5, 6.6, 3.6), [(outAt(4.5, 7.1, 3.3), outAt(4.5, 7.7, 3.6))]), strokeP(_dark, 1));
  for (var i = 0; i < 5; i++) {
    final o = outAt(4.5, 6.85, 3.35) + Offset(i.isEven ? -1.6 : 1.6, i * 3.6);
    c.drawLine(o, o + Offset(i.isEven ? -1.5 : 1.5, 4), strokeP(_kilim, 2.6));
    final g = outAt(4.5, 7.45, 3.35) + Offset(i.isEven ? -1.8 : 1.8, i * 3.6 + 1);
    c.drawCircle(g, 2.5, fillP(_cream));
  }
  // the stairs to the roof, outside as they are in the village
  const n = 9;
  for (var i = 0; i < n; i++) {
    final a = i * 4.5 / n, h = _outTop * (1 - i / n) - 0.1;
    _out.box(c, a, 8, 0, a + 4.5 / n, 9.1, h, _mix(_outMud, _outLime, 0.1), side: s1, top: _tint(_outMud, 0.5));
  }
  _blush(plain, _poly([outAt(0, 9.1, 0), outAt(4.5, 9.1, 0), outAt(4.5, 9.1, 0.4), outAt(0, 9.1, _outTop - 0.5)]), _mix(_outMud, _outLime, 0.1), 0.85);
  for (final u in const [0.05, 0.5, 0.95]) {
    final o = outAt(u * 4.5, 9.0, _outTop * (1 - u) + 0.1);
    c.drawLine(o, o + const Offset(0, -12), strokeP(_dark, 2));
  }
  c.drawLine(outAt(0.1, 9.0, _outTop + 0.95), outAt(4.4, 9.0, 1.2), strokeP(_dark, 2.4));
}

/// The roof of the left wing, with its mats drying.
void _outWingRoof(Canvas plain, CrayonCanvas c, double t) {
  c.drawPath(_out.flat(0, 4.5, 4.5, 8, _outTop), fillP(const Color(0xFFEBCB9A)));
  _out.box(c, 0, 4.5, _outTop, 0.3, 8, _outTop + 0.6, _tint(_outMud, 0.12));
  // rolled mats on the roof
  for (final y in const [5.5, 6.4]) {
    c
      ..drawLine(outAt(1.1, y, _outTop + 0.25), outAt(3.2, y, _outTop + 0.25), strokeP(_straw, 6.5))
      ..drawCircle(outAt(3.3, y, _outTop + 0.25), 3, fillP(const Color(0xFFC79A54)));
  }
  _out.box(c, 4.2, 4.5, _outTop, 4.5, 8, _outTop + 0.6, _tint(_outMud, 0.12));
  _out.box(c, 1.2, 7.7, _outTop, 4.5, 8, _outTop + 0.6, _tint(_outMud, 0.12));
}

/// The roof of the other wing, a terrace.
void _outTerrace(Canvas plain, CrayonCanvas c, double t) {
  c.drawPath(_out.flat(4.5, 0, 11, 4, _outTop), fillP(const Color(0xFFEBCB9A)));
  _out.box(c, 4.5, 0, _outTop, 11, 0.3, _outTop + 0.6, _tint(_outMud, 0.12));
  // the terrace under a shade of palm ribs
  c.drawPath(_out.flat(6.2, 0.7, 10.2, 3.2, _outTop + 0.02), fillP(const Color(0xFF7FB3BE)));
  for (final x in const [6.9, 8.2, 9.5]) {
    c.drawPath(_out.flat(x - 0.16, 0.7, x + 0.16, 3.2, _outTop + 0.03), fillP(_cream));
  }
  _out.box(c, 6.5, 0.45, _outTop, 7.7, 1.0, _outTop + 0.75, _kilim);
  _out.box(c, 8.3, 0.45, _outTop, 9.5, 1.0, _outTop + 0.75, _gold);
  for (final (x, y, z) in const [(5.3, 0.6, 8.0), (10.4, 0.6, 8.0), (10.4, 3.4, 7.8), (5.3, 3.4, 7.8)]) {
    c.drawLine(outAt(x, y, _outTop), outAt(x, y, z), strokeP(_dark, 2.4));
  }
  c.drawPath(_out.flat(4.9, 0.2, 10.8, 3.75, 7.9), fillP(_straw));
  for (var i = 0; i < 13; i++) {
    final a = 5.1 + i * 0.45;
    c.drawLine(outAt(a, 0.25, 7.92), outAt(a, 3.95, 7.86), strokeP(const Color(0xFFB98F48), 1.1));
  }
  for (final y in const [1.0, 2.9]) {
    c.drawLine(outAt(4.7, y, 7.96), outAt(11, y, 7.96), strokeP(_dark, 1.9));
  }
  for (var i = 0; i < 4; i++) {
    // onions and maize hung to dry
    final o = outAt(6.2 + i * 1.1, 3.75, 7.85);
    c.drawLine(o, o + const Offset(0, 4), strokeP(_dark, 1));
    c.drawOval(Rect.fromCenter(center: o + const Offset(0, 8.5), width: 4.6, height: 9), fillP(const [_gold, _kilim, _leaf, _gold][i]));
  }
  _out.box(c, 4.5, 3.7, _outTop, 11, 4, _outTop + 0.6, _tint(_outMud, 0.12));
  _out.box(c, 10.7, 0.3, _outTop, 11, 4, _outTop + 0.6, _tint(_outMud, 0.12));
}

/// The roof of the room upstairs.
void _outRoof(Canvas plain, CrayonCanvas c, double t) {
  const hi = 9.0;
  final up = _mix(_outMud, _outLime, 0.3);
  c.drawPath(_out.flat(0, 0, 4.5, 4.5, hi), fillP(const Color(0xFFEBCB9A)));
  _out.box(c, 0, 0, hi, 4.5, 0.3, hi + 0.55, _tint(up, 0.12));
  _out.box(c, 0, 0, hi, 0.3, 4.5, hi + 0.55, _tint(up, 0.12));
  countryJar(c, outAt(1.5, 1.8, hi), 0.42, _clay);
  countryJar(c, outAt(2.6, 1.6, hi), 0.36, const Color(0xFFB86A48));
  _out.box(c, 0, 4.2, hi, 4.5, 4.5, hi + 0.55, _tint(up, 0.12));
  _out.box(c, 4.2, 0, hi, 4.5, 4.5, hi + 0.55, _tint(up, 0.12));
}

/// What stands by the walls: the bench by the door, and the baskets.
void _outBench(Canvas plain, CrayonCanvas c, double t) {
  // المصطبة
  _out.box(c, 8.6, 4, 0, 11, 5.1, 0.85, _mix(_outMud, _outLime, 0.6), side: _mix(_outMud, _dark, 0.08), top: _outLime);
  c.drawPath(_out.flat(8.75, 4.1, 10.85, 5.0, 0.87), fillP(_kilim));
  for (final x in const [9.15, 9.8, 10.45]) {
    c.drawPath(_out.flat(x, 4.1, x + 0.16, 5.0, 0.88), fillP(_cream));
  }
  // baskets by the door of the wing
  for (final (x, y, k) in const [(5.2, 6.1, 1.0), (5.3, 7.3, 0.75)]) {
    final o = outAt(x, y);
    c
      ..drawPath(_poly([o + Offset(-7 * k, -11 * k), o + Offset(7 * k, -11 * k), o + Offset(5.4 * k, 2 * k), o + Offset(-5.4 * k, 2 * k)]), fillP(_straw))
      ..drawOval(Rect.fromCenter(center: o + Offset(0, -11 * k), width: 15 * k, height: 6.5 * k), fillP(k == 1 ? const Color(0xFFD9A25E) : const Color(0xFFC79A54)))
      ..drawLine(o + Offset(-6 * k, -5 * k), o + Offset(6 * k, -5 * k), strokeP(const Color(0xFFB98F48), 1.1));
  }
}

/// Two leaves of a tall teal door.
void _outDoor(Canvas plain, CrayonCanvas c, double t) {
  for (final (hinge, side) in const [(6.1, 1.0), (7.9, -1.0)]) {
    const w = 0.9;
    final a = t * 1.75, ex = hinge + side * math.cos(a) * w, ey = 4 + math.sin(a) * w * 0.96;
    Offset p(double u, double z) => outAt(hinge + (ex - hinge) * u, 4 + (ey - 4) * u, z);
    Path bit(double u0, double z0, double u1, double z1) => _poly([p(u0, z0), p(u1, z0), p(u1, z1), p(u0, z1)]);
    c.drawPath(bit(0, 0.04, 1, 3.18), fillP(side > 0 ? _teal : _shade(_teal, 0.06)));
    for (final (z0, z1) in const [(0.25, 1.05), (1.25, 2.05), (2.25, 2.95)]) {
      c.drawPath(bit(0.2, z0, 0.8, z1), fillP(_tint(_teal, 0.2)));
    }
    c.drawCircle(p(0.88, 1.65), 1.7, strokeP(_gold, 1.3));
  }
}

void _outShutUp(Canvas plain, CrayonCanvas c, double t) {
  const w = 0.9;
  final a = t * 2.5;
  for (final (h, s) in const [(1.3, 1.0), (3.1, -1.0)]) {
    final ex = h + s * math.cos(a) * w, ey = 4.5 + math.sin(a) * w;
    Offset p(double u, double z) => outAt(h + (ex - h) * u, 4.5 + (ey - 4.5) * u, z);
    c.drawPath(_poly([p(0, 6.05), p(1, 6.05), p(1, 7.95), p(0, 7.95)]), fillP(_teal));
    for (var z = 6.4; z < 7.8; z += 0.34) {
      c.drawLine(p(0.2, z), p(0.8, z), strokeP(_shade(_teal, 0.25), 1));
    }
  }
}

/// الفرن البلدي on its base, bread's home.
void _outOven(Canvas plain, CrayonCanvas c, double t) {
  Offset at(double x, double y, [double z = 0]) => Offset((x - y) * 13.5, (x + y) * 6.9 - z * 13.5);
  final i = _OutIso(at);
  i.box(c, -1.35, -1.2, 0, 1.35, 1.2, 1.25, _outMud, side: _mix(_outMud, _dark, 0.13), top: _tint(_outMud, 0.35));
  c.drawPath(i.archY(1.35, -0.6, 0.05, 0.6, 1.0), fillP(const Color(0xFF6E4630)));
  for (final y in const [-0.3, 0.05, 0.4]) {
    c.drawCircle(at(1.35, y, 0.25), 2.3, fillP(_outLog));
  }
  final o = at(0, 0, 1.25);
  c
    ..drawPath(_swoop(o + const Offset(-23, 2), [(o + const Offset(-23, -29), o + const Offset(0, -30)), (o + const Offset(23, -29), o + const Offset(23, 2)), (o + const Offset(0, 14), o + const Offset(-23, 2))], close: true), fillP(_mix(_outMud, _outLime, 0.25)))
    ..drawOval(Rect.fromCenter(center: o + const Offset(-1, -27), width: 9, height: 3.6), fillP(const Color(0xFF8A5B38)))
    ..drawPath(_swoop(o + const Offset(5, 7), [(o + const Offset(4, -12), o + const Offset(13, -12)), (o + const Offset(21, -10), o + const Offset(20, 2))], close: true), fillP(const Color(0xFF5E3B29)))
    ..drawPath(_swoop(o + const Offset(9, 4), [(o + const Offset(8, -4), o + const Offset(12, -8)), (o + const Offset(18, -2), o + const Offset(17, 1))], close: true), fillP(const Color(0xFFF2A03C)));
  // firewood
  for (final (a, b) in const [(Offset(-36, 8), Offset(-17, 15)), (Offset(-34, 12), Offset(-15, 11)), (Offset(-32, 4), Offset(-16, 18))]) {
    c.drawLine(a, b, strokeP(_outLog, 2.6));
  }
}

/// الكانون.
void _outKanoon(Canvas plain, CrayonCanvas c, double t) {
  Offset at(double x, double y, [double z = 0]) => Offset((x - y) * 13.5, (x + y) * 6.9 - z * 13.5);
  final i = _OutIso(at);
  i.box(c, -1.2, -0.65, 0, 1.2, 0.65, 0.85, _outMud, side: _mix(_outMud, _dark, 0.13), top: _tint(_outMud, 0.35));
  c.drawPath(i.archX(0.65, -0.5, 0.02, 0.5, 0.7), fillP(const Color(0xFF5E3B29)));
  // the stew pot; the kettle is a thing of its own
  final o = at(-0.55, 0.05, 0.85);
  c
    ..drawPath(_swoop(o + const Offset(-8, -8), [(o + const Offset(-10, 2), o + const Offset(0, 3)), (o + const Offset(10, 2), o + const Offset(8, -8))], close: true), fillP(const Color(0xFF8C5A48)))
    ..drawPath(_swoop(o + const Offset(-9, -8), [(o + const Offset(0, -16), o + const Offset(9, -8)), (o + const Offset(0, -5), o + const Offset(-9, -8))], close: true), fillP(_clay))
    ..drawCircle(o + const Offset(0, -13), 1.7, fillP(_dark));
}

void _outKettle(Canvas plain, CrayonCanvas c, double t) {
  plain
    ..save()
    ..rotate(t * 0.18);
  const tin = Color(0xFFB9C7CC);
  c
    ..drawPath(_swoop(const Offset(-5, -12), [(const Offset(-7, -22), const Offset(0, -22)), (const Offset(7, -22), const Offset(5, -12))]), strokeP(_dark, 1.8))
    ..drawPath(_swoop(const Offset(6, -5), [(const Offset(10, -5), const Offset(13, -12))]), strokeP(tin, 3.4))
    ..drawPath(_swoop(const Offset(-7, 1), [(const Offset(-10, -9), const Offset(-4, -13)), (const Offset(0, -15), const Offset(4, -13)), (const Offset(10, -9), const Offset(7, 1)), (const Offset(0, 4), const Offset(-7, 1))], close: true), fillP(tin))
    ..drawCircle(const Offset(0, -15), 1.5, fillP(_dark));
  plain.restore();
}

void _outFlame(Canvas plain, CrayonCanvas c, double t) {
  final s = math.sin(t * 7) * 2.4, h = 12 + math.cos(t * 9) * 2.5;
  c.drawPath(_swoop(const Offset(-5, 2), [(Offset(-7, -h * 0.5), Offset(s, -h)), (Offset(7, -h * 0.5), const Offset(5, 2))], close: true), fillP(const Color(0xFFF2913A)));
  plain.drawPath(_swoop(const Offset(-2.4, 1.5), [(Offset(-3, -h * 0.3), Offset(s * 0.5, -h * 0.58)), (Offset(3, -h * 0.3), const Offset(2.4, 1.5))], close: true), Paint()..color = const Color(0xFFFFDD76));
}

void _outWalls(Canvas plain, CrayonCanvas c, double t) {
  const h = 1.45;
  final side = _mix(_outMud, _dark, 0.12), cap = _tint(_outMud, 0.45);
  _out.box(c, 12.6, 0.4, 0, 13, 5.9, h, _outMud, side: side, top: cap);
  _out.box(c, 12.6, 9.0, 0, 13, 12.2, h, _outMud, side: side, top: cap);
  _out.box(c, 0, 12.2, 0, 13, 12.6, h, _outMud, side: side, top: cap);
  _flecks(plain, _out.alongX(12.6, 0, 0, 13, h), 21, 40);
  _out.box(c, 12.45, 5.5, 0, 13.15, 6.1, 2.1, _mix(_outMud, _outLime, 0.5), side: _mix(_outMud, _outLime, 0.2), top: _outLime);
  _out.box(c, 12.45, 8.9, 0, 13.15, 9.5, 2.1, _mix(_outMud, _outLime, 0.5), side: _mix(_outMud, _outLime, 0.2), top: _outLime);
  // what the children drew on it
  for (var i = 0; i < 9; i++) {
    final x = 1.0 + i * 1.4;
    plain.drawPath(_poly([outAt(x - 0.28, 12.6, 0.72), outAt(x, 12.6, 1.05), outAt(x + 0.28, 12.6, 0.72), outAt(x, 12.6, 0.39)]), Paint()..color = (i.isEven ? _kilim : _teal).withValues(alpha: 0.75));
  }
}

void _outGate(Canvas plain, CrayonCanvas c, double t) {
  for (final (hinge, s) in const [(6.1, 1.0), (8.9, -1.0)]) {
    const w = 1.38;
    final a = t * 1.9, ey = hinge + s * math.cos(a) * w, ex = 12.8 + math.sin(a) * w;
    Offset p(double u, double z) => outAt(12.8 + (ex - 12.8) * u, hinge + (ey - hinge) * u, z);
    c.drawPath(_poly([p(0, 0.1), p(1, 0.1), p(1, 1.6), p(0.5, 1.8), p(0, 1.6)]), fillP(const Color(0xFFB98552)));
    for (final u in const [0.33, 0.66]) {
      c.drawLine(p(u, 0.15), p(u, 1.65), strokeP(_dark, 1));
    }
    c.drawLine(p(0.05, 0.9), p(0.95, 0.9), strokeP(_dark, 1.8));
  }
}

// --------------------------------------------------------------- the water wheel

void _outStone(CrayonCanvas c, double x, double y, double w) => c.drawPath(
    _swoop(Offset(x - w, y), [(Offset(x - w, y - w * 1.1), Offset(x, y - w * 1.05)), (Offset(x + w, y - w), Offset(x + w, y)), (Offset(x, y + w * 0.5), Offset(x - w, y))], close: true), fillP(const Color(0xFFC9C2B4)));

void _outWheelBed(Canvas plain, CrayonCanvas c, double t) {
  _outStone(c, -34, -10, 8);
  _outStone(c, -46, -4, 7);
  _outStone(c, 42, 24, 8);
  c.drawLine(const Offset(-40, -14), const Offset(10, -6), strokeP(_outLog, 4));
}

void _outWheelFront(Canvas plain, CrayonCanvas c, double t) {
  c
    ..drawLine(const Offset(-30, 16), const Offset(36, 2), strokeP(_outLog, 4.4))
    ..drawCircle(const Offset(-2, 10), 4, fillP(_dark));
  _outStone(c, -34, 26, 8);
  _outStone(c, -22, 32, 7);
  _outStone(c, 46, 8, 7);
  _outStone(c, 52, 16, 7);
}

// الساقية: eight pots on two rims.
const _wheelR = 34.0, _wheelBackAt = Offset(8, -5), _wheelWood = Color(0xFFB98552);
Offset _onWheel(double a, double k) => Offset(math.cos(a) * _wheelR * k * 0.86, math.cos(a) * _wheelR * k * 0.44 - math.sin(a) * _wheelR * k);
Path _wheelRim(double k, Offset by) => _poly([for (var i = 0; i < 40; i++) _onWheel(i / 40 * 2 * math.pi, k) + by]);

/// Where the pot at the angle [a] of the wheel hangs, from its axle.
Offset wheelPot(double a) => _onWheel(a, 1.06) + _wheelBackAt * 0.5;

/// Turns the wheel by [turn] as it's seen from the side: its circle is a
/// slanted one on the page, (0.86, 0.44) one way and (0, -1) the other.
Matrix4 wheelTurned(double turn) {
  const p = 0.86, q = 0.44;
  final cos = math.cos(turn), sin = math.sin(turn);
  return Matrix4.identity()
    ..setEntry(0, 0, cos + q * sin)
    ..setEntry(0, 1, -p * sin)
    ..setEntry(1, 0, sin * (1 + q * q) / p)
    ..setEntry(1, 1, cos - q * sin);
}

void _wheelBack(Canvas plain, CrayonCanvas c, double t) => c.drawPath(_wheelRim(1, _wheelBackAt), strokeP(_shade(_wheelWood, 0.2), 3.4));

void _wheelPotArt(Canvas plain, CrayonCanvas c, double t) => c
  ..drawOval(const Rect.fromLTRB(-6, -5.4, 6, 5.4), fillP(_clay))
  ..drawOval(const Rect.fromLTRB(-3, -8, 3, -4), fillP(t > 0.5 ? const Color(0xFF8CC6DC) : const Color(0xFF7A4430)));

void _wheelSpokes(Canvas plain, CrayonCanvas c, double t) {
  for (var i = 0; i < 8; i++) {
    c.drawLine(Offset.zero, _onWheel(i * math.pi / 4, 1), strokeP(_wheelWood, 2.6));
  }
  c
    ..drawPath(_wheelRim(1, Offset.zero), strokeP(_wheelWood, 4.2))
    ..drawPath(_wheelRim(0.55, Offset.zero), strokeP(_wheelWood, 2.2))
    ..drawCircle(Offset.zero, 4.6, fillP(_dark));
}

// ------------------------------------------------------------------ the living

void _outPigeon(Canvas plain, CrayonCanvas c, double t) {
  const body = Color(0xFFFBF7EC), wing = Color(0xFFDDE4E8);
  final up = math.cos(t * 2 * math.pi * 0.75) * 9;
  c
    ..drawPath(_poly([const Offset(-1, -1), const Offset(4, -1), Offset(-5, -2 - up * 0.9)]), fillP(_shade(wing, 0.1)))
    ..drawPath(_swoop(const Offset(-11, 1), [(const Offset(-2, -5), const Offset(6, -3)), (const Offset(11, -4), const Offset(10, 0)), (const Offset(4, 6), const Offset(-11, 1))], close: true), fillP(body))
    ..drawPath(_poly([const Offset(-3, 0), const Offset(5, 0), Offset(-2, -1 - up)]), fillP(wing));
  c.drawLine(const Offset(10, -1.2), const Offset(12.4, -0.6), strokeP(const Color(0xFFE08A5A), 1.4));
}

void _outDuck(Canvas plain, CrayonCanvas c, double t) {
  const white = Color(0xFFFFFBF0);
  final dip = t * 9;
  final head = Offset(8.5 + dip * 0.35, -12 + dip * 1.15);
  plain.drawOval(const Rect.fromLTRB(-14, 2, 14, 8), Paint()..color = const Color(0x44FFFFFF));
  c
    ..drawPath(_swoop(const Offset(-14, -4), [(const Offset(-7, -5), const Offset(-2, -5)), (const Offset(3, -5), head + const Offset(-3.4, 1)), (head + const Offset(-4, -5), head + const Offset(0, -5)), (head + const Offset(4, -5), head + const Offset(3.4, 0)), (const Offset(9, -2), const Offset(9, 0)), (const Offset(7, 7), const Offset(-2, 6.5)), (const Offset(-11, 6), const Offset(-14, -4))], close: true), fillP(white))
    ..drawPath(_swoop(const Offset(-8, -1), [(const Offset(-2, -4), const Offset(3, 0)), (const Offset(-2, 5), const Offset(-8, -1))], close: true), fillP(const Color(0xFFE9E4D6)))
    ..drawPath(_poly([head + const Offset(3, -2.4), head + Offset(8, -0.6 + dip * 0.4), head + const Offset(3, 1.2)]), fillP(const Color(0xFFF0A23C)));
  plain.drawCircle(head + const Offset(0.8, -1.6), 0.9, Paint()..color = const Color(0xFF3B2A22));
}

/// Its head goes down over the first four pages, and its legs walk on the rest.
void _outHen(Canvas plain, CrayonCanvas c, double t) {
  final on = (t * 6).round();
  _henArt(plain, c, on < 4 ? on / 3 : 0, on < 4 ? 0 : const [-1.0, 0.25, 1.0][on - 4]);
}

void _henArt(Canvas plain, CrayonCanvas c, double t, double legs) {
  const body = Color(0xFFB9683A);
  final head = Offset.lerp(const Offset(9, -16), const Offset(12, -2), t)!;
  plain.drawOval(const Rect.fromLTRB(-10, 1, 11, 5), Paint()..color = const Color(0x33352A40));
  for (final x in const [-1.5, 3.0]) {
    c.drawLine(Offset(x, -3), Offset(x + 0.6 + (x < 0 ? 3.4 : -3.4) * legs, 3 - (legs == 0 ? 0 : (x < 0 ? 0.8 - legs : 0.8 + legs) * 0.7)), strokeP(const Color(0xFFE0A040), 1.5));
  }
  c
    ..drawPath(_swoop(const Offset(-6, -9), [(const Offset(-12, -14), const Offset(-12, -21)), (const Offset(-7, -19), const Offset(-2, -11))], close: true), fillP(const Color(0xFF7A4630)))
    ..drawCircle(head + const Offset(-0.5, -4), 1.9, fillP(const Color(0xFFD2453A)))
    ..drawCircle(head + const Offset(-2.6, -3), 1.5, fillP(const Color(0xFFD2453A)))
    ..drawPath(_swoop(const Offset(-10, -11), [(const Offset(-2, -12), head + const Offset(-3.2, -0.5)), (head + const Offset(-3, -4), head + const Offset(0, -3.6)), (head + const Offset(3.6, -3), head + const Offset(2.6, 1.4)), (Offset(11, -4 + t), const Offset(4, -1.4)), (const Offset(-7, 1), const Offset(-10, -11))], close: true), fillP(body))
    ..drawPath(_swoop(const Offset(-6, -8), [(const Offset(0, -11), const Offset(4, -7)), (const Offset(-1, -1), const Offset(-6, -8))], close: true), fillP(const Color(0xFF98522E)))
    ..drawPath(_poly([head + const Offset(2.4, -1.4), head + Offset(5.6, 0.2 + t * 2), head + const Offset(2, 1)]), fillP(_gold));
  plain.drawCircle(head + const Offset(0.6, -1.3), 0.8, Paint()..color = const Color(0xFF3B2A22));
}

const _grey = Color(0xFFA9A19A);

/// Where the donkey's head and tail hang from its body.
const donkeyNeck = Offset(-13, -19), donkeyTail = Offset(27, -7);

void _donkeyBody(Canvas plain, CrayonCanvas c, double t) {
  const grey = _grey;
  plain.drawOval(const Rect.fromLTRB(-32, 0, 32, 10), Paint()..color = const Color(0x33352A40));
  // lying down, its legs folded
  c
    ..drawPath(
        _swoop(const Offset(-14, -26), [(const Offset(-8, -18), const Offset(4, -17)), (const Offset(22, -18), const Offset(28, -6)), (const Offset(31, 4), const Offset(20, 6)), (const Offset(0, 9), const Offset(-14, 5)), (const Offset(-19, 0), const Offset(-19, -14))], close: true),
        fillP(grey))
    ..drawPath(_swoop(const Offset(-16, 1), [(const Offset(-6, -3), const Offset(-2, 3)), (const Offset(-6, 8), const Offset(-22, 7)), (const Offset(-25, 3), const Offset(-16, 1))], close: true), fillP(_tint(grey, 0.12)))
    ..drawPath(_swoop(const Offset(10, 3), [(const Offset(18, -3), const Offset(24, 3)), (const Offset(20, 9), const Offset(4, 8)), (const Offset(2, 4), const Offset(10, 3))], close: true), fillP(_tint(grey, 0.12)));
}

void _donkeyTail(Canvas plain, CrayonCanvas c, double t) {
  c.drawPath(_swoop(const Offset(27, -8), [(const Offset(34, -4), const Offset(31, 6))]), strokeP(const Color(0xFF5E5450), 2));
}

/// The ear goes back over its pages; on the last its eye is shut.
void _donkeyHead(Canvas plain, CrayonCanvas c, double t) {
  const grey = _grey, pale = Color(0xFFE9E2D6);
  final on = (t * 4).round(), ear = on < 4 ? on / 3 * 0.55 : 0.0;
  // the ears
  void earAt(Offset o, double a) {
    plain
      ..save()
      ..translate(o.dx, o.dy)
      ..rotate(a);
    c
      ..drawPath(_swoop(const Offset(-2.6, 1), [(const Offset(-5, -9), const Offset(0, -16)), (const Offset(5, -9), const Offset(2.6, 1))], close: true), fillP(grey))
      ..drawPath(_swoop(const Offset(-0.9, -1), [(const Offset(-2, -8), const Offset(0, -12)), (const Offset(2, -8), const Offset(0.9, -1))], close: true), fillP(const Color(0xFFD9B5A6)));
    plain.restore();
  }

  earAt(const Offset(-19, -27), 0.3 - ear * 0.3);
  c
    ..drawPath(_swoop(const Offset(-16, -28), [(const Offset(-10, -24), const Offset(-4, -17))]), strokeP(const Color(0xFF5E5450), 3))
    ..drawPath(
        _swoop(const Offset(-14, -27), [(const Offset(-20, -31), const Offset(-25, -25)), (const Offset(-31, -18), const Offset(-34, -10)), (const Offset(-34, -5), const Offset(-28, -6)), (const Offset(-20, -10), const Offset(-15, -14))], close: true),
        fillP(grey))
    ..drawPath(_swoop(const Offset(-32, -14), [(const Offset(-36, -6), const Offset(-30, -5)), (const Offset(-25, -6), const Offset(-27, -12))], close: true), fillP(pale));
  earAt(const Offset(-16, -27), 0.62 + ear);
  on < 4 ? plain.drawCircle(const Offset(-23.5, -19.5), 1.5, Paint()..color = const Color(0xFF3B2A22)) : c.drawLine(const Offset(-25.2, -19), const Offset(-21.8, -19.4), strokeP(const Color(0xFF3B2A22), 1.2));
  plain.drawCircle(const Offset(-32, -8.4), 0.9, Paint()..color = const Color(0xFF3B2A22));
}

void _outReeds(Canvas plain, CrayonCanvas c, double t) {
  for (var i = 0; i < 9; i++) {
    final x = -22.0 + i * 5.5, h = 26 + (i * 7 % 5) * 5.0, bend = (i - 4) * 1.6;
    c.drawPath(_swoop(Offset(x, 2), [(Offset(x + bend * 0.2, -h * 0.6), Offset(x + bend, -h))]), strokeP(i.isEven ? const Color(0xFF5E9457) : const Color(0xFF7FB068), 2.6));
    if (i % 3 == 1) c.drawOval(Rect.fromCenter(center: Offset(x + bend, -h - 4), width: 4.5, height: 12), fillP(const Color(0xFF9A6A3C)));
  }
}

/// A line the water makes as it goes.
void _outRipple(Canvas plain, CrayonCanvas c, double t) => plain.drawPath(_swoop(const Offset(-13, 1.5), [(const Offset(-6, -3), const Offset(0, 0)), (const Offset(6, 3), const Offset(13, -1.5))]), strokeP(Colors.white.withValues(alpha: 0.85), 1.6)..strokeCap = StrokeCap.round);

/// The sun on it, for a moment.
void _outGlint(Canvas plain, CrayonCanvas c, double t) => plain
  ..drawLine(const Offset(-5, 0), const Offset(5, 0), strokeP(const Color(0xFFFFFDF0), 1.7)..strokeCap = StrokeCap.round)
  ..drawLine(const Offset(0, -3.4), const Offset(0, 3.4), strokeP(const Color(0xFFFFFDF0), 1.5)..strokeCap = StrokeCap.round);

void _outRing(Canvas plain, CrayonCanvas c, double t) => plain.drawOval(const Rect.fromLTRB(-19, -7.5, 19, 7.5), strokeP(Colors.white.withValues(alpha: 0.9), 1.6));

void _outDrop(Canvas plain, CrayonCanvas c, double t) => c.drawPath(_swoop(const Offset(0, -3.6), [(const Offset(3, 1), const Offset(0, 3)), (const Offset(-3, 1), const Offset(0, -3.6))], close: true), fillP(const Color(0xFFA9D8EA)));

/// The village's mosque behind the house: its minaret stands over the roofs.
void _outMosque(Canvas plain, CrayonCanvas c, double t) {
  plain.save();
  plain.scale(0.5735);
  countryMosque(plain, c, Offset.zero, (x) => x, t); // lit at night
  plain.restore();
}

/// The light of the lamps at night, in the windows, the lantern and the fires.
void _outLit(Canvas plain, CrayonCanvas c, double t) {
  for (final (p, r, a) in [
    (outAt(3.5, 11.2, 1.5), 42.0, 1.2),
    (outAt(7.6, 10.3, 0.3), 46.0, 1.4),
    // and while it's shut, its windows and the lantern by the door
    if (t < 0.5) ...[(outAt(5.15, 4.15, 2.2), 62.0, 1.3), (outAt(9.7, 4, 2.7), 30.0, 1.2), (outAt(4.5, 5.65, 2.6), 28.0, 1.1), (outAt(2.2, 4.5, 7), 34.0, 1.4)],
  ]) {
    glow(plain, p, r, const Color(0xFFFFBE54), a);
  }
}

/// A board painted like the door of the house, to write on.
class HouseBoard extends CustomPainter {
  const HouseBoard();
  @override
  void paint(Canvas plain, Size size) {
    final w = size.width, h = size.height, c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    final board = _swoop(Offset(4, 3), [(Offset(w / 2, -2), Offset(w - 3, 2)), (Offset(w + 2, h / 2), Offset(w - 4, h - 3)), (Offset(w / 2, h + 2), Offset(3, h - 2)), (Offset(-2, h / 2), const Offset(4, 3))], close: true);
    plain
      ..drawPath(board.shift(const Offset(0, 2.5)), Paint()
        ..color = const Color(0x4D352A20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3))
      ..drawPath(board, Paint()..color = const Color(0xFF3F837C));
    c.drawPath(board, strokeP(const Color(0xFF2C5F5A), 2));
  }

  @override
  bool shouldRepaint(HouseBoard old) => false;
}
