import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../illustrations/base.dart' show fillP, strokeP;
import 'floating_paper.dart';

const _ink = Color(0xFF2B2A3A), _gold = Color(0xFFE0A93B), _cream = Color(0xFFFFF6E6);

/// What each thing the coach offers is about: its own colour and drawing.
enum _Thing {
  prayer(Color(0xFF2F8F6B), _drawRug),
  azkar(Color(0xFFC9803A), _drawSunMoon),
  quran(Color(0xFF3E7C5A), _drawQuran),
  water(Color(0xFF3D8FC4), _drawGlass),
  talk(Color(0xFFD9698A), _drawTalk),
  calm(Color(0xFF4F9C95), _drawJug),
  tasbih(Color(0xFF2F8F6B), _drawFingers),
  lantern(Color(0xFFE0A93B), _drawLantern),
  lanternHalf(Color(0xFFC9A96B), _drawLanternHalf),
  shoe(Color(0xFFD2694B), _drawShoe),
  pencil(Color(0xFFC9803A), _drawPencil),
  moon(Color(0xFF6B78B8), _drawMoon),
  star(Color(0xFFE0A93B), _drawStar),
  cushion(Color(0xFFD98A6B), _drawCushion),
  asleep(Color(0xFF7D86B0), _drawZ),
  book(Color(0xFF8E6BA8), _drawBook);

  final Color color;
  final void Function(Canvas canvas) draw; // in a box of 100 by 100
  const _Thing(this.color, this.draw);

  Color get tint => Color.lerp(color, Colors.white, 0.8)!;
}

class _Drawn extends CustomPainter {
  final _Thing thing;
  const _Drawn(this.thing);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    thing.draw(canvas);
  }

  @override
  bool shouldRepaint(_Drawn old) => old.thing != thing;
}

void _shape(Canvas canvas, Path path, Color color, [double line = 4]) {
  canvas.drawPath(path, fillP(color));
  canvas.drawPath(path, strokeP(_ink, line));
}

/// A prayer rug with its arch.
void _drawRug(Canvas canvas) {
  for (var x = 26.0; x <= 74; x += 9.6) {
    canvas.drawLine(Offset(x, 4), Offset(x, 96), strokeP(_gold, 4));
  }
  _shape(canvas, Path()..addRRect(RRect.fromLTRBR(19, 11, 81, 89, const Radius.circular(5))), _Thing.prayer.color);
  _shape(
    canvas,
    Path()
      ..moveTo(33, 78)
      ..lineTo(33, 46)
      ..quadraticBezierTo(34, 32, 50, 22)
      ..quadraticBezierTo(66, 32, 67, 46)
      ..lineTo(67, 78)
      ..close(),
    _cream,
    3,
  );
  canvas.drawLine(const Offset(50, 24), const Offset(50, 42), strokeP(_gold, 3));
  canvas.drawCircle(const Offset(50, 48), 7, fillP(_gold));
}

/// The sun of the morning adhkar behind the moon of the evening's.
void _drawSunMoon(Canvas canvas) {
  const sun = Offset(40, 42);
  for (var i = 0; i < 10; i++) {
    final way = Offset.fromDirection(i * math.pi / 5);
    canvas.drawLine(sun + way * 30, sun + way * 38, strokeP(_Thing.azkar.color, 5));
  }
  canvas.drawCircle(sun, 23, fillP(_gold));
  canvas.drawCircle(sun, 23, strokeP(_ink, 4));
  _shape(
    canvas,
    Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: const Offset(66, 66), radius: 28)),
      Path()..addOval(Rect.fromCircle(center: const Offset(79, 55), radius: 23)),
    ),
    _cream,
  );
}

/// An open Quran on its stand.
void _drawQuran(Canvas canvas) {
  for (final side in const [-1.0, 1.0]) {
    canvas.drawLine(Offset(50 + side * 24, 94), Offset(50 - side * 14, 66), strokeP(const Color(0xFF9C6B3C), 7));
  }
  for (final side in const [-1.0, 1.0]) {
    double x(double by) => 50 + side * by;
    _shape(
      canvas,
      Path()
        ..moveTo(50, 28)
        ..quadraticBezierTo(x(20), 12, x(43), 20)
        ..lineTo(x(43), 66)
        ..quadraticBezierTo(x(20), 58, 50, 74)
        ..close(),
      _Thing.quran.color,
    );
    _shape(
      canvas,
      Path()
        ..moveTo(50, 27)
        ..quadraticBezierTo(x(20), 11, x(37), 17)
        ..lineTo(x(37), 59)
        ..quadraticBezierTo(x(20), 52, 50, 67)
        ..close(),
      _cream,
      3,
    );
    for (final y in const [30.0, 39.0, 48.0]) {
      canvas.drawLine(Offset(x(11), y - 1), Offset(x(30), y - 3), strokeP(_gold, 3));
    }
  }
}

/// A glass of water with a drop over it.
void _drawGlass(Canvas canvas) {
  final glass = Path()
    ..moveTo(24, 32)
    ..lineTo(76, 32)
    ..lineTo(69, 94)
    ..lineTo(31, 94)
    ..close();
  canvas.drawPath(glass, fillP(Colors.white));
  canvas.drawPath(
    Path()
      ..moveTo(26, 50)
      ..quadraticBezierTo(38, 43, 50, 50)
      ..quadraticBezierTo(62, 57, 74, 50)
      ..lineTo(69, 94)
      ..lineTo(31, 94)
      ..close(),
    fillP(const Color(0xFF6CB8E6)),
  );
  canvas.drawPath(glass, strokeP(_ink, 4));
  canvas.drawLine(const Offset(36, 62), const Offset(39, 84), strokeP(Colors.white, 4));
  _shape(
    canvas,
    Path()
      ..moveTo(50, 2)
      ..quadraticBezierTo(62, 16, 50, 23)
      ..quadraticBezierTo(38, 16, 50, 2)
      ..close(),
    _Thing.water.color,
    3.2,
  );
}

/// Two speech bubbles, one with a heart.
void _drawTalk(Canvas canvas) {
  _shape(
    canvas,
    Path()
      ..addPath(
        Path.combine(
          PathOperation.union,
          Path()..addRRect(RRect.fromLTRBR(38, 38, 96, 80, const Radius.circular(18))),
          Path()
            ..moveTo(72, 74)
            ..lineTo(88, 95)
            ..lineTo(88, 70)
            ..close(),
        ),
        Offset.zero,
      ),
    _gold,
  );
  for (final x in const [58.0, 70.0, 82.0]) {
    canvas.drawCircle(Offset(x, 62), 3.6, fillP(_ink));
  }
  _shape(
    canvas,
    Path.combine(
      PathOperation.union,
      Path()..addRRect(RRect.fromLTRBR(4, 8, 66, 54, const Radius.circular(20))),
      Path()
        ..moveTo(16, 46)
        ..lineTo(14, 70)
        ..lineTo(34, 50)
        ..close(),
    ),
    Colors.white,
  );
  canvas.drawPath(
    Path()
      ..moveTo(35, 45)
      ..cubicTo(14, 32, 22, 16, 35, 25)
      ..cubicTo(48, 16, 56, 32, 35, 45)
      ..close(),
    fillP(_Thing.talk.color),
  );
}

/// A jug of water for wudu.
void _drawJug(Canvas canvas) {
  canvas.drawArc(const Rect.fromLTRB(56, 28, 90, 74), -1.5, 3.1, false, strokeP(_ink, 7));
  canvas.drawPath(
      Path()
        ..moveTo(34, 62)
        ..quadraticBezierTo(12, 58, 12, 26),
      strokeP(_ink, 13));
  canvas.drawPath(
      Path()
        ..moveTo(34, 62)
        ..quadraticBezierTo(12, 58, 12, 26),
      strokeP(_gold, 6));
  _shape(
    canvas,
    Path()
      ..moveTo(40, 14)
      ..lineTo(62, 14)
      ..quadraticBezierTo(60, 34, 74, 52)
      ..quadraticBezierTo(82, 84, 68, 92)
      ..lineTo(34, 92)
      ..quadraticBezierTo(20, 84, 28, 52)
      ..quadraticBezierTo(42, 34, 40, 14)
      ..close(),
    _gold,
  );
  canvas.drawLine(const Offset(29, 58), const Offset(73, 58), strokeP(_cream, 5));
}

/// A hand: tasbih is counted on the fingers.
void _drawFingers(Canvas canvas) {
  const skin = Color(0xFFE9BE93);
  final hand = Path()..addRRect(RRect.fromLTRBR(28, 48, 74, 92, const Radius.circular(17)));
  var all = hand;
  for (final (x, top) in const [(33.0, 24.0), (45.0, 13.0), (57.0, 11.0), (68.5, 21.0)]) {
    all = Path.combine(PathOperation.union, all, Path()..addRRect(RRect.fromLTRBR(x - 5.4, top, x + 5.4, 62, const Radius.circular(6))));
  }
  final thumb = Path()
    ..moveTo(70, 72)
    ..quadraticBezierTo(90, 62, 92, 46)
    ..quadraticBezierTo(84, 38, 80, 48)
    ..quadraticBezierTo(76, 56, 68, 58)
    ..close();
  _shape(canvas, Path.combine(PathOperation.union, all, thumb), skin);
  for (final (x, y) in const [(33.0, 38.0), (45.0, 28.0), (57.0, 26.0)]) {
    canvas.drawCircle(Offset(x, y), 3.8, fillP(_Thing.tasbih.color));
  }
}

void _lantern(Canvas canvas, double lit) {
  if (lit == 1) canvas.drawCircle(const Offset(50, 56), 44, fillP(const Color(0x66FFD75E)));
  canvas.drawArc(const Rect.fromLTRB(38, 2, 62, 26), math.pi, math.pi, false, strokeP(_ink, 4));
  final glass = Path()..addPolygon(const [Offset(32, 36), Offset(68, 36), Offset(74, 80), Offset(26, 80)], true);
  canvas.drawPath(glass, fillP(const Color(0xFFE9E1CF)));
  canvas.save();
  canvas.clipPath(glass);
  canvas.drawRect(Rect.fromLTRB(0, 80 - 44 * lit, 100, 100), fillP(const Color(0xFFFFCB45)));
  canvas.restore();
  canvas.drawPath(glass, strokeP(_ink, 4));
  canvas.drawLine(const Offset(50, 36), const Offset(50, 80), strokeP(_ink, 2.6));
  final flame = Path()
    ..moveTo(50, 44)
    ..quadraticBezierTo(62, 60, 50, 70)
    ..quadraticBezierTo(38, 60, 50, 44)
    ..close();
  canvas.drawPath(flame, fillP(lit == 1 ? const Color(0xFFE9622F) : const Color(0xFFE9A06A)));
  _shape(canvas, Path()..addPolygon(const [Offset(50, 14), Offset(74, 36), Offset(26, 36)], true), _Thing.prayer.color);
  _shape(canvas, Path()..addRRect(RRect.fromLTRBR(22, 80, 78, 92, const Radius.circular(4))), _Thing.prayer.color);
}

void _drawLantern(Canvas canvas) => _lantern(canvas, 1);
void _drawLanternHalf(Canvas canvas) => _lantern(canvas, 0.5);

void _drawShoe(Canvas canvas) {
  _shape(
    canvas,
    Path()
      ..moveTo(8, 34)
      ..quadraticBezierTo(18, 42, 32, 30)
      ..quadraticBezierTo(46, 54, 78, 56)
      ..quadraticBezierTo(96, 60, 94, 74)
      ..lineTo(8, 74)
      ..close(),
    _Thing.shoe.color,
  );
  _shape(canvas, Path()..addRRect(RRect.fromLTRBR(5, 72, 96, 85, const Radius.circular(6))), Colors.white);
  for (final x in const [38.0, 48.0, 58.0]) {
    canvas.drawLine(Offset(x, 42 + (x - 38) * 0.5), Offset(x - 7, 52 + (x - 38) * 0.4), strokeP(Colors.white, 4));
  }
}

void _drawPencil(Canvas canvas) {
  canvas.save();
  canvas.translate(50, 50);
  canvas.rotate(math.pi / 4);
  _shape(canvas, Path()..addRect(const Rect.fromLTRB(-10, -40, 10, 22)), _gold);
  _shape(canvas, Path()..addRect(const Rect.fromLTRB(-10, -46, 10, -34)), const Color(0xFFE58A8A));
  _shape(canvas, Path()..addPolygon(const [Offset(-10, 22), Offset(10, 22), Offset(0, 46)], true), _cream);
  canvas.drawPath(Path()..addPolygon(const [Offset(-4, 36), Offset(4, 36), Offset(0, 46)], true), fillP(_ink));
  canvas.restore();
}

void _drawMoon(Canvas canvas) {
  _shape(
    canvas,
    Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: const Offset(46, 52), radius: 38)),
      Path()..addOval(Rect.fromCircle(center: const Offset(66, 40), radius: 31)),
    ),
    const Color(0xFFFFDF80),
  );
  _starAt(canvas, const Offset(76, 40), 11);
}

void _starAt(Canvas canvas, Offset at, double r) => _shape(
    canvas,
    Path()..addPolygon([for (var i = 0; i < 10; i++) at + Offset.fromDirection(-math.pi / 2 + i * math.pi / 5, i.isEven ? r : r * 0.46)], true),
    _gold,
    r > 20 ? 4 : 2.6);

void _drawStar(Canvas canvas) => _starAt(canvas, const Offset(50, 53), 45);

void _drawCushion(Canvas canvas) {
  _shape(
    canvas,
    Path()
      ..moveTo(10, 24)
      ..quadraticBezierTo(50, 38, 90, 24)
      ..quadraticBezierTo(80, 52, 90, 80)
      ..quadraticBezierTo(50, 68, 10, 80)
      ..quadraticBezierTo(20, 52, 10, 24)
      ..close(),
    _Thing.cushion.color,
  );
  canvas.drawCircle(const Offset(50, 52), 6, fillP(_cream));
}

void _drawZ(Canvas canvas) {
  for (final (at, s) in const [(Offset(14, 46), 38.0), (Offset(60, 14), 24.0)]) {
    canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy)
          ..lineTo(at.dx + s, at.dy)
          ..lineTo(at.dx, at.dy + s)
          ..lineTo(at.dx + s, at.dy + s),
        strokeP(_Thing.asleep.color, s / 4));
  }
}

void _drawBook(Canvas canvas) {
  _shape(canvas, Path()..addRRect(RRect.fromLTRBR(18, 10, 82, 90, const Radius.circular(6))), _Thing.book.color);
  canvas.drawRect(const Rect.fromLTRB(26, 78, 80, 86), fillP(_cream));
  canvas.drawLine(const Offset(30, 12), const Offset(30, 76), strokeP(_ink, 3));
  _starAt(canvas, const Offset(56, 42), 14);
}

/// The cards the coach may hold, by the names the phone knows them by.
const floatingSigns = ['prayer', 'azkar', 'quran', 'water', 'calm', 'tasbih', 'lantern', 'lanternHalf', 'shoe', 'pencil', 'moon', 'star', 'cushion', 'asleep', 'book'];

/// Where the coach is dropped to sleep until the next prayer.
class FloatingBed extends StatelessWidget {
  static const size = 64.0;
  const FloatingBed({super.key});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFE3E6F6), shape: BoxShape.circle, border: Border.all(color: const Color(0xFF56609A), width: 2.2)),
        child: const CustomPaint(painter: _Drawn(_Thing.moon)),
      );
}

/// The card in the coach's hand while a question waits.
class FloatingSign extends StatelessWidget {
  static const size = 30.0;
  final String about;
  const FloatingSign(this.about, {super.key});

  @override
  Widget build(BuildContext context) {
    final thing = _Thing.values.byName(about);
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: thing.tint, borderRadius: BorderRadius.circular(8), border: Border.all(color: _ink, width: 1.4)),
      child: CustomPaint(painter: _Drawn(thing)),
    );
  }
}

/// Something to do right from the coach's page.
class FloatingQuick extends StatelessWidget {
  static const size = Size(92, 86);
  final String what, label;
  const FloatingQuick(this.what, this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    final thing = _Thing.values.byName(what);
    return SizedBox.fromSize(
      size: size,
      child: Padding(
        padding: const EdgeInsets.all(1),
        child: FloatingCut(
          color: thing.tint,
          seed: what.length + 90,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox.square(dimension: 42, child: CustomPaint(painter: _Drawn(thing))),
            const SizedBox(height: 2),
            FittedBox(child: Text(label, maxLines: 1, style: context.text.labelLarge?.copyWith(color: _ink, fontWeight: FontWeight.w800, height: 1.3))),
          ]),
        ),
      ),
    );
  }
}

/// Takes the last cup back: a round arrow on the corner of its card.
class FloatingUndo extends StatelessWidget {
  static const size = 36.0;
  const FloatingUndo({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(size: Size.square(size), painter: _UndoPainter());
}

class _UndoPainter extends CustomPainter {
  const _UndoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    const middle = Offset(50, 50);
    canvas.drawCircle(middle, 42, fillP(_cream));
    canvas.drawCircle(middle, 42, strokeP(_ink, 6));
    const red = Color(0xFFC8553D);
    canvas.drawArc(Rect.fromCircle(center: middle, radius: 20), -2.6, 4.6, false, strokeP(red, 9));
    canvas.drawPath(
      Path()
        ..moveTo(20, 46)
        ..lineTo(25, 21)
        ..lineTo(45, 38)
        ..close(),
      fillP(red),
    );
  }

  @override
  bool shouldRepaint(_UndoPainter old) => false;
}

/// The paper colour that goes with a thing the coach talks about.
Color floatingTint(String about) => _Thing.values.byName(about).tint;

/// The drawing of such a thing by itself.
class FloatingDrawing extends StatelessWidget {
  final String about;
  final double size;
  const FloatingDrawing(this.about, {super.key, required this.size});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.square(size), painter: _Drawn(_Thing.values.byName(about)));
}
