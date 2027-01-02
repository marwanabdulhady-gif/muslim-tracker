part of 'room.dart';

void _washed(CrayonCanvas c, Canvas plain, Path p, Color col, [double by = 0.6]) {
  c.drawPath(p, fillP(col));
  plain.drawPath(p, Paint()..color = col.withValues(alpha: by));
}

/// A small clay house standing on a low stool: your house, in the hand. Its
/// windows are lit when someone has left something for you in it.
class SmallHousePainter extends CustomPainter {
  final bool lit;
  const SmallHousePainter({this.lit = false});
  static const size = Size(118, 138);

  @override
  void paint(Canvas plain, Size s) {
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    plain.drawOval(Rect.fromCenter(center: const Offset(60, 124), width: 104, height: 26), Paint()
      ..color = const Color(0x4D352A20)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    // the stool, woven on top
    for (final (x, y) in const [(18.0, 96.0), (102.0, 96.0), (60.0, 112.0)]) {
      c.drawPath(_poly([Offset(x - 4, y), Offset(x + 4, y), Offset(x + 3, y + 20), Offset(x - 3, y + 20)]), fillP(_mudwood));
    }
    c
      ..drawPath(Path()..addOval(Rect.fromCenter(center: const Offset(60, 98), width: 108, height: 44)), fillP(_shade(_straw, 0.2)))
      ..drawPath(Path()..addOval(Rect.fromCenter(center: const Offset(60, 93), width: 108, height: 44)), fillP(_straw))
      ..drawPath(Path()..addOval(Rect.fromCenter(center: const Offset(60, 93), width: 88, height: 35)), strokeP(_kilim, 2.2));
    // the house itself, as it is from outside
    plain
      ..save()
      ..translate(60, 76)
      ..scale(0.4)
      ..translate(-206, -190);
    plain.drawPath(_out.flat(-0.6, -0.6, 11.8, 8.8).shift(const Offset(0, 6)), Paint()
      ..color = const Color(0x40352A20)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    _outFront(plain, c, 0);
    _outDoor(plain, c, 0);
    _outShutUp(plain, c, 1);
    _outBench(plain, c, 0);
    _outWingRoof(plain, c, 0);
    _outTerrace(plain, c, 0);
    _outRoof(plain, c, 0);
    if (lit) {
      for (final p in [outAt(2.2, 4.5, 7), outAt(4.5, 5.65, 2.6), outAt(7, 4, 1.8), outAt(9.7, 4, 2.7)]) {
        glow(plain, p, 46, const Color(0xFFFFE08A), 1.5);
      }
    }
    plain.restore();
  }

  @override
  bool shouldRepaint(SmallHousePainter old) => old.lit != lit;
}

/// The mosque seen from the house, standing at [o]; [night] lights it.
void countryMosque(Canvas plain, CrayonCanvas c, Offset o, Color Function(Color) see, double night) {
  final stone = see(const Color(0xFFF2E2C2)), side = see(const Color(0xFFDCC49A)), dome = see(const Color(0xFF7FB3A6)), lit = night > 0.3;
  Path box(double x0, double y0, double x1, double y1) => Path()..addRect(Rect.fromLTRB(o.dx + x0, o.dy + y0, o.dx + x1, o.dy + y1));
  if (lit) glow(plain, o + const Offset(0, -70), 150, const Color(0xFFFFD27A), 0.7 * night);
  // the minaret, in three turns with their balconies
  for (final (x0, x1, y0, y1) in const [(62.0, 92.0, -150.0, 20.0), (65.0, 89.0, -214.0, -156.0), (69.0, 85.0, -252.0, -220.0)]) {
    _washed(c, plain, box(x0, y0, x1, y1), stone, 0.5);
    plain.drawPath(box(x0 + (x1 - x0) * 0.66, y0, x1, y1), Paint()..color = side.withValues(alpha: 0.75));
  }
  for (final (x0, x1, y) in const [(57.0, 97.0, -152.0), (61.0, 93.0, -216.0)]) {
    c.drawPath(box(x0, y - 7, x1, y), fillP(side));
    if (lit) {
      for (var x = x0 + 4; x < x1; x += 8) {
        glow(plain, o + Offset(x, y - 9), 7, const Color(0xFFFFE08A), 1.4);
      }
    }
  }
  for (final y in const [-196.0, -128.0, -96.0]) {
    plain.drawPath(_arched((u, z) => o + Offset(77 + u, y - z), -4, -10, 4, 10), Paint()..color = lit ? const Color(0xFFFFDE8A) : see(const Color(0xFF8A6A4E)));
  }
  c.drawPath(
      Path()
        ..moveTo(o.dx + 69, o.dy - 252)
        ..quadraticBezierTo(o.dx + 62, o.dy - 272, o.dx + 77, o.dy - 286)
        ..quadraticBezierTo(o.dx + 92, o.dy - 272, o.dx + 85, o.dy - 252)
        ..close(),
      fillP(dome));
  // the hall, and its dome
  _washed(c, plain, box(-88, -62, 62, 24), stone, 0.5);
  for (var i = 0; i < 9; i++) {
    c.drawPath(box(-88 + i * 17.0, -71, -88 + i * 17.0 + 9, -62), fillP(stone));
  }
  c.drawPath(box(-52, -84, 26, -66), fillP(side));
  c.drawPath(
      Path()
        ..moveTo(o.dx - 50, o.dy - 84)
        ..cubicTo(o.dx - 66, o.dy - 124, o.dx - 32, o.dy - 148, o.dx - 13, o.dy - 166)
        ..cubicTo(o.dx + 6, o.dy - 148, o.dx + 40, o.dy - 124, o.dx + 24, o.dy - 84)
        ..close(),
      fillP(dome));
  for (final dx in const [-22.0, -4.0]) {
    plain.drawPath(
        Path()
          ..moveTo(o.dx + dx * 1.35 - 0, o.dy - 86)
          ..quadraticBezierTo(o.dx + dx * 2.0 + 10, o.dy - 126, o.dx - 13, o.dy - 160),
        strokeP(see(const Color(0xFF5E9488)), 1.8));
  }
  for (final (x, y) in const [(-13.0, -166.0), (77.0, -286.0)]) {
    final f = o + Offset(x, y);
    plain.drawLine(f, f + const Offset(0, -12), strokeP(_gold, 2));
    plain.drawPath(Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: f + const Offset(0, -18), radius: 6)), Path()..addOval(Rect.fromCircle(center: f + const Offset(2.4, -19.6), radius: 4.8))), Paint()..color = _gold);
  }
  for (final x in const [-66.0, -38.0, -10.0, 18.0, 44.0]) {
    final hole = _arched((u, z) => o + Offset(x + u, 10 - z), -9, 0, 9, 50);
    if (lit) glow(plain, o + Offset(x, -14), 20, const Color(0xFFFFD27A), 1);
    c.drawPath(hole, fillP(lit ? const Color(0xFFFFDE8A) : see(const Color(0xFFB98A62))));
  }
}
