import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../logic/coach_look.dart';
import '../illustrations/base.dart' show strokeP;
import '../illustrations/coach_figure.dart';
import '../illustrations/coach_pose.dart';

/// What the coach over other apps does. Each act is one picture with all its
/// frames, which the phone turns like a flip book (see Actor in
/// FloatingActor.kt, which knows how fast, and must know the same names).
enum FloatingAct {
  /// Stands and breathes.
  calm(poseCalm),
  wave(poseWave, 0.03, 0.76),

  /// In the user's fingers.
  held(_poseHeld),

  /// A question waits.
  come(poseCome, 0.03, 0.9),
  watch(poseWatch, 0.03, 0.6),

  /// "Yes, I did."
  jump(poseJump, 0.03, 0.86),

  /// After a prayer: a calm dua, no jumping about.
  dua(poseDua),

  /// Waiting to pray together: it bows on its rug, and stands again.
  pray(posePray, 0.27, 0.5),

  /// "All right, later."
  thumb(poseThumb, 0.04, 0.9),
  water(poseWater, 0.04, 0.94),
  read(poseRead),

  /// What it does by itself, by the hour.
  stretch(poseStretch, 0.03, 0.95),
  tea(poseTea, 0.1, 0.95, _paintTray),
  sleepy(poseSleepy, 0, 1, _paintPillow),

  /// The prayer has been called, and its time goes by.
  rug(poseRug),
  mat(poseCare, 0, 1, _paintMat),
  hurry(poseCome, 0.03, 0.9, _paintMat),

  /// After it.
  tasbih(poseTasbih, 0, 1, _paintSeatMat),
  sport(_poseLift),
  write(poseLaptop), // at work: on a chair, the laptop on its knees

  /// Light days: it sits on a cushion and is in no hurry.
  rest(poseBreathe, 0, 1, _paintCushion),
  wudu(poseWudu),
  cheer(poseCheer, 0.02, 0.92),

  /// These four look to one side; the phone mirrors them at the other edge.
  show(poseShow), // the lanterns hang beside it
  peek(posePeek), // from behind the edge
  carry(poseCarry), // with its lantern, at night and back at dawn
  out(posePutOut, 0, 0.999); // good night

  final CoachPose Function(double t) pose;
  final double from, to; // the part of the loop that is shown
  final void Function(Canvas canvas)? under; // what is on the ground
  const FloatingAct(this.pose, [this.from = 0, this.to = 1, this.under]);

  static const columns = 6, rows = 5;
  static const frames = columns * rows;

  /// Whether it can go round and round.
  bool get loops => from == 0 && to == 1;
}

/// One frame, in the phone's own units.
const floatingActSize = Size(70, 106);

const _line = Color(0xFF1E4A3A);

void _rugAt(Canvas canvas, double y, double half, double deep) {
  final rug = Path()
    ..moveTo(50 - half + 6, y - deep)
    ..lineTo(50 + half - 6, y - deep)
    ..lineTo(50 + half, y + deep * 0.6)
    ..lineTo(50 - half, y + deep * 0.6)
    ..close();
  canvas.drawPath(rug, Paint()..color = const Color(0xFF2F8F6B));
  canvas.drawPath(rug, strokeP(_line, 0.9));
  canvas.drawPath(
      Path()
        ..moveTo(50 - half + 9, y - deep + 1.6)
        ..lineTo(50 + half - 9, y - deep + 1.6)
        ..lineTo(50 + half - 4.6, y + deep * 0.6 - 1.6)
        ..lineTo(50 - half + 4.6, y + deep * 0.6 - 1.6)
        ..close(),
      strokeP(const Color(0xFFE0A93B), 1.1));
}

/// Writing on a low table, not on its knees.

/// Its sport: a small weight lifted in each hand.
CoachPose _poseLift(double t) => poseStrong(t)
  ..held = Held.dumbbells
  ..rightShape = Hand.grip
  ..leftShape = Hand.grip;

/// A soft pillow by its side, for nodding off.
void _paintPillow(Canvas canvas) {
  final soft = RRect.fromRectAndRadius(const Rect.fromLTRB(62, 84, 80, 98), const Radius.circular(5));
  canvas.drawRRect(soft, Paint()..color = const Color(0xFFBFD6EA));
  canvas.drawRRect(soft, strokeP(const Color(0xFF3F5E7A), 0.9));
  canvas.drawLine(const Offset(65, 91), const Offset(77, 91), strokeP(const Color(0x663F5E7A), 0.7));
}

/// A small tray beside it, with the teapot and a second glass.
void _paintTray(Canvas canvas) {
  const ink = Color(0xFF4A5866);
  final tray = RRect.fromRectAndRadius(const Rect.fromLTRB(58, 92.5, 77, 97.5), const Radius.circular(2.2));
  canvas.drawRRect(tray, Paint()..color = const Color(0xFFD9A441));
  canvas.drawRRect(tray, strokeP(const Color(0xFF7A5418), 0.8));
  // the pot: round body, lid knob, a short curved spout
  final pot = Path()
    ..moveTo(60.5, 93)
    ..quadraticBezierTo(59.5, 86, 65, 85.5)
    ..quadraticBezierTo(70.5, 86, 69.5, 93)
    ..close();
  canvas.drawPath(pot, Paint()..color = const Color(0xFFE0E6EC));
  canvas.drawPath(pot, strokeP(ink, 0.8));
  canvas.drawCircle(const Offset(65, 84.9), 1.1, Paint()..color = ink);
  final spout = Path()
    ..moveTo(69.2, 90)
    ..quadraticBezierTo(71.5, 89.5, 72.2, 87.1);
  canvas.drawPath(spout, strokeP(ink, 1.2));
  // a glass of tea waiting on the tray
  final glass = Path()
    ..moveTo(72.5, 88)
    ..lineTo(76, 88)
    ..lineTo(75.4, 92.9)
    ..lineTo(73.1, 92.9)
    ..close();
  canvas.drawPath(glass, Paint()..color = const Color(0xFFC9682F));
  canvas.drawPath(glass, strokeP(const Color(0xFF6A5548), 0.6));
}

void _paintMat(Canvas canvas) => _rugAt(canvas, 96, 28.5, 6);
void _paintSeatMat(Canvas canvas) => _rugAt(canvas, 96, 29.5, 6);

void _paintCushion(Canvas canvas) {
  final soft = Path()
    ..moveTo(21, 92)
    ..quadraticBezierTo(50, 86, 79, 92)
    ..quadraticBezierTo(84, 97, 78, 101)
    ..quadraticBezierTo(50, 104, 22, 101)
    ..quadraticBezierTo(16, 97, 21, 92)
    ..close();
  canvas.drawPath(soft, Paint()..color = const Color(0xFFD98A6B));
  canvas.drawPath(soft, strokeP(const Color(0xFF6E3B2A), 0.9));
  for (final x in const [32.0, 44.0, 56.0, 68.0]) {
    canvas.drawCircle(Offset(x, 98.6), 1.1, Paint()..color = const Color(0xFFF7DDB0));
  }
}

/// Lifted by the finger: arms up, legs swinging.
CoachPose _poseHeld(double t) {
  double sin(int n, [double phase = 0]) => math.sin((t * n + phase) * 2 * math.pi);
  final s = sin(2), late = sin(2, -0.12);
  return CoachPose()
    ..hop = 10
    ..lean = s * 0.06
    ..breath = 0.6
    ..turn = late * 0.5
    ..tilt = -s * 0.08
    ..nod = 0.5
    ..right = Offset(74 + late * 2, 40 + sin(4) * 1.5)
    ..left = Offset(26 + late * 2, 40 - sin(4) * 1.5)
    ..rightElbow = const Offset(81, 60)
    ..leftElbow = const Offset(19, 60)
    ..rightHand = 3 * math.pi / 2 + 0.2 + late * 0.2
    ..leftHand = -math.pi / 2 - 0.2 + late * 0.2
    ..rightShape = Hand.open
    ..leftShape = Hand.open
    ..leftFoot = Offset(late * 6 - 1, -2 - s * 3)
    ..rightFoot = Offset(late * 6 + 1, -2 + s * 3);
}

/// Draws [act] cut out like a paper sticker, so it reads over any app.
Future<Uint8List> drawAct(FloatingAct act, {required bool her, required CoachLook look, required double ratio}) =>
    _draw([for (var i = 0; i < FloatingAct.frames; i++) act.from + (act.to - act.from) * i / (act.loops ? FloatingAct.frames : FloatingAct.frames - 1)], act.pose,
        FloatingAct.columns, her, look, ratio, act.under);

/// The coach standing still, for when nothing may move.
Future<Uint8List> drawStill({required bool her, required CoachLook look, required double ratio}) => _draw(const [0], poseCalm, 1, her, look, ratio);

/// It leaning out from behind the edge, still.
Future<Uint8List> drawPeek({required bool her, required CoachLook look, required double ratio}) => _draw(const [0], posePeek, 1, her, look, ratio);

Future<Uint8List> _draw(List<double> times, CoachPose Function(double t) pose, int columns, bool her, CoachLook look, double ratio, [void Function(Canvas canvas)? under]) async {
  // Whole pixels, or a frame would show the edge of the next.
  final w = (floatingActSize.width * ratio).round(), h = (floatingActSize.height * ratio).round();
  final width = w * columns, height = h * (times.length / columns).ceil();
  Future<ui.Image> paint(void Function(Canvas canvas) draw) async {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder));
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    return image;
  }

  final chair = pose(0).chair;
  final people = await paint((canvas) {
    for (final (i, t) in times.indexed) {
      canvas
        ..save()
        ..translate(w * (i % columns + 0.5), h * (i ~/ columns + 1.0))
        ..clipRect(Rect.fromLTWH(-w / 2, -h.toDouble(), w.toDouble(), h - 3.0 * ratio))
        // Seen from the side it needs more room, and its rug ends inside the frame.
        ..clipRect(pose == posePray ? Rect.fromLTRB(-w / 2 + 5 * ratio, -h.toDouble(), w / 2 - 5 * ratio, h.toDouble()) : Rect.largest)
        // Seen from the side, or on a chair with its feet down, it needs more room.
        ..scale(h / (pose == posePray ? 126 : chair ? 122 : 105))
        ..translate(pose == posePray ? -44 : -50, chair ? -116.5 : -102.5);
      if (pose == _poseHeld) canvas.clipRect(const Rect.fromLTRB(-50, -50, 150, 89.5)); // no ground, so no shadow on it
      under?.call(canvas);
      paintCoach(canvas, pose(t), look, her: her, full: true);
      canvas.restore();
    }
  });
  return cutOut(people, ratio);
}

/// [drawing] cut out of paper with a white edge, so that it reads over any app.
Future<Uint8List> cutOut(ui.Image drawing, double ratio, {double edge = 2.3}) async {
  final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
  void around(double by, Color color) {
    final paint = Paint()..colorFilter = ColorFilter.matrix([0, 0, 0, 0, color.r * 255, 0, 0, 0, 0, color.g * 255, 0, 0, 0, 0, color.b * 255, 0, 0, 0, color.a * 3, 0]);
    for (var i = 0; i < 16; i++) {
      canvas.drawImage(drawing, Offset.fromDirection(i * math.pi / 8, by), paint);
    }
  }

  around((edge + 0.6) * ratio, const Color(0xFF8C8272));
  around(edge * ratio, const Color(0xFFFFFDF6));
  canvas.drawImage(drawing, Offset.zero, Paint());
  final picture = recorder.endRecording();
  final sticker = await picture.toImage(drawing.width, drawing.height);
  picture.dispose();
  drawing.dispose();
  final bytes = await sticker.toByteData(format: ui.ImageByteFormat.png);
  sticker.dispose();
  return bytes!.buffer.asUint8List();
}
