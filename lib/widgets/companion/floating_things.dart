import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../illustrations/base.dart' show fillP, strokeP;
import '../journal/sketch.dart';

const _ink = Color(0xFF2B2A3A), _gold = Color(0xFFE0A93B), _cream = Color(0xFFFFF6E6);

/// What each thing the coach offers is about: its own colour and drawing.
enum _Thing {
  prayer(Color(0xFF2F8F6B), _drawRug),
  azkar(Color(0xFFC9803A), _drawBeads),
  quran(Color(0xFF3E7C5A), _drawQuran),
  water(Color(0xFF3D8FC4), _drawGlass),
  talk(Color(0xFFD9698A), _drawTalk);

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

/// A string of beads with its tassel.
void _drawBeads(Canvas canvas) {
  const n = 13;
  Offset at(int i) => Offset(50 + 32 * math.sin(i * 2 * math.pi / n), 40 + 31 * math.cos(i * 2 * math.pi / n));
  for (var i = 1; i < n; i++) {
    canvas.drawCircle(at(i), 8, fillP(_Thing.azkar.color));
    canvas.drawCircle(at(i), 8, strokeP(_ink, 3.2));
    canvas.drawCircle(at(i) + const Offset(-2.5, -2.5), 1.8, fillP(_cream));
  }
  _shape(
    canvas,
    Path()
      ..moveTo(46, 74)
      ..lineTo(54, 74)
      ..lineTo(60, 97)
      ..lineTo(40, 97)
      ..close(),
    const Color(0xFF2F8F6B),
    3.2,
  );
  canvas.drawCircle(const Offset(50, 71), 8.5, fillP(_gold));
  canvas.drawCircle(const Offset(50, 71), 8.5, strokeP(_ink, 3.2));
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
        padding: const EdgeInsets.all(4),
        child: SketchBorder(
          color: Color.lerp(thing.color, _ink, 0.35)!,
          width: 1.8,
          seed: what.length + 90,
          fill: thing.tint,
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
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

/// The one thing that fits the moment, large, with a word about it.
class FloatingNow extends StatelessWidget {
  static const size = Size(280, 104);
  final String what, words;
  const FloatingNow(this.what, this.words, {super.key});

  @override
  Widget build(BuildContext context) {
    final thing = _Thing.values.byName(what);
    return SizedBox.fromSize(
      size: size,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SketchBorder(
          color: Color.lerp(thing.color, _ink, 0.35)!,
          width: 2,
          seed: what.length + 120,
          fill: thing.tint,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          child: Row(children: [
            SizedBox.square(dimension: 66, child: CustomPaint(painter: _Drawn(thing))),
            const SizedBox(width: 14),
            Expanded(child: Text(words, style: context.text.titleMedium?.copyWith(color: _ink, fontWeight: FontWeight.w800, height: 1.4))),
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

/// The point of a note, towards the coach that says it.
class FloatingTail extends StatelessWidget {
  static const size = Size(26, 14);
  const FloatingTail({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(size: size, painter: _TailPainter(context.palette.paper, context.palette.border));
}

class _TailPainter extends CustomPainter {
  final Color paper, edge;
  const _TailPainter(this.paper, this.edge);

  @override
  void paint(Canvas canvas, Size size) {
    final sides = Path()
      ..moveTo(2, size.height)
      ..quadraticBezierTo(10, 9, 12, 1.5)
      ..quadraticBezierTo(17, 9, 24, size.height);
    canvas.drawPath(sides, fillP(paper));
    canvas.drawPath(sides, strokeP(edge, 1.6));
  }

  @override
  bool shouldRepaint(_TailPainter old) => old.paper != paper || old.edge != edge;
}
