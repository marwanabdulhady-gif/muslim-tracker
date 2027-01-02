import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../logic/coach_look.dart';
import '../illustrations/base.dart' show fillP, strokeP;
import '../illustrations/coach_figure.dart';
import '../illustrations/coach_pose.dart';
import '../illustrations/crayon_canvas.dart';

/// What the coach over other apps does. Each act is one picture with all its
/// frames, which the phone turns like a flip book (see Actor in
/// FloatingActor.kt, which knows how fast, and must know the same names).
enum FloatingAct {
  /// Stands and breathes.
  calm(poseCalm),
  wave(poseWave, 0.03, 0.76, null, true),

  /// In the user's fingers.
  held(_poseHeld),

  /// A question waits.
  come(poseCome, 0.03, 0.9),
  watch(poseWatch, 0.03, 0.6),

  /// "Yes, I did."
  jump(poseJump, 0.03, 0.86, null, true),

  /// After a prayer: a calm dua, no jumping about.
  dua(poseDua),

  /// Waiting to pray together: it bows on its rug, and stands again.
  pray(posePray, 0.27, 0.5),

  /// "All right, later."
  thumb(poseThumb, 0.04, 0.9),
  water(poseWater, 0.04, 0.94),
  read(poseRead),

  /// What it does by itself, by the hour.
  stretch(poseStretch, 0.03, 0.95, null, true),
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
  out(posePutOut, 0, 0.999), // good night

  /// What it does unasked. On its feet into the screen, and back (the phone turns it round).
  stroll(poseStroll),
  phone(posePhone, 0, 0.999, null, true), // its own, when the user is long on theirs
  search(poseSearch, 0, 0.999, null, true),
  point(posePoint, 0, 0.999, null, true),
  call(poseCall, 0, 1, null, true),

  /// And what it does when it is stroked, or the phone is shaken.
  patted(posePatted, 0, 0.999, null, true),
  dizzy(poseDizzy);

  final CoachPose Function(double t) pose;
  final double from, to; // the part of the loop that is shown
  final void Function(Canvas canvas)? under; // what is on the ground
  final bool smooth; // twice the frames, for what moves the whole of it
  const FloatingAct(this.pose, [this.from = 0, this.to = 1, this.under, this.smooth = false]);

  static const columns = 6, rows = 5;
  static const frames = columns * rows;
  int get count => smooth ? frames * 2 : frames;

  /// Whether it can go round and round.
  bool get loops => from == 0 && to == 1;
}

/// One frame, in the phone's own units.
const floatingActSize = Size(70, 106);

/// And of it lying down.
const floatingBedSize = Size(128, 84);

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

/// Going round its head when it was shaken.
void _paintStars(Canvas canvas, double t) {
  for (var i = 0; i < 4; i++) {
    final a = (t * 2 + i / 4) * 2 * math.pi, o = Offset(50 + math.cos(a) * 25, 11 + math.sin(a) * 6.5), r = 3.1 + math.sin(a) * 0.9;
    final p = Path();
    for (var k = 0; k < 10; k++) {
      final q = o + Offset.fromDirection(-math.pi / 2 + k * math.pi / 5 + a * 0.3, k.isEven ? r : r * 0.45);
      k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    p.close();
    canvas.drawPath(p, fillP(const Color(0xFFF2B84B)));
    canvas.drawPath(p, strokeP(const Color(0xFF7A5418), 0.8));
  }
}

double _mix(double a, double b, double x) => a + (b - a) * x;

/// Lying down under the blanket of the app's own mark; [cover] is how far it is pulled up.
void _paintAsleep(Canvas canvas, double t, CoachLook look, bool her, {double cover = 1}) {
  final breath = 0.5 - 0.5 * math.cos(t * 2 * math.pi);
  // pillow
  final pillow = RRect.fromRectAndRadius(const Rect.fromLTWH(3, 41, 36, 21), const Radius.circular(8));
  canvas.drawRRect(pillow, fillP(const Color(0xFFBFD6EA)));
  canvas.drawRRect(pillow, strokeP(const Color(0xFF3F5E7A), 1));
  canvas.save();
  canvas.translate(4, 54);
  canvas.rotate(-math.pi / 2 + 0.06);
  canvas.translate(-50, 2);
  final p = poseCalm(0)..nod = 1.2 ..tilt = 0.1 ..turn = 0.5 ..breath = breath ..right = const Offset(56, 74) ..left = const Offset(45, 78);
  canvas.clipRect(const Rect.fromLTRB(-20, -20, 120, 93));
  paintCoach(canvas, p, look, her: her, full: true);
  canvas.restore();
  if (cover <= 0) return;
  // the blanket, over the shoulder to the feet, lifting with each breath
  final x0 = _mix(106, 49, cover), up = 30.5 - breath * 1.8;
  final b = Path()
    ..moveTo(x0, up + 5)
    ..cubicTo(x0 + 12, up - 1, _mix(112, 78, cover), up + 1, _mix(114, 94, cover), up + 5)
    ..cubicTo(_mix(115, 101, cover), up + 7, _mix(116, 108, cover), up + 6, _mix(118, 114, cover), up + 8)
    ..cubicTo(122, up + 12, 122, 64, 120, 71)
    ..cubicTo(108, 75, _mix(112, 70, cover), 72, x0 - 3, 74)
    ..cubicTo(x0 - 7, 62, x0 - 6, 46, x0, up + 5)
    ..close();
  final c = CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
  c.drawPath(b, fillP(const Color(0xFFB4615A)));
  canvas.save();
  canvas.clipPath(b);
  // stitched along its edge, as on the app's own mark
  final seam = Path()
    ..moveTo(x0 + 9, up + 7)
    ..cubicTo(x0 + 22, up + 5, 92, up + 9, 110, up + 14)
    ..cubicTo(115, up + 18, 116, 58, 114, 65)
    ..cubicTo(100, 68, 70, 67, x0 + 7, 68);
  for (final m in seam.computeMetrics()) {
    for (var d = 0.0; d < m.length; d += 6.4) {
      canvas.drawPath(m.extractPath(d, d + 3.7), strokeP(const Color(0xFFFFF3D9), 1.5));
    }
  }
  canvas.restore();
  canvas.drawPath(b, strokeP(const Color(0xFF3B2A22), 0.9));
  // the turned-back hem
  final hem = Path()..moveTo(x0, up + 5)..cubicTo(x0 - 6, 44, x0 - 7, 62, x0 - 3, 76);
  canvas.drawPath(hem, strokeP(const Color(0xFF3B2A22), 7));
  canvas.drawPath(hem, strokeP(const Color(0xFFFFF3D9), 5.2));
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
    _draw([for (var i = 0; i < act.count; i++) act.from + (act.to - act.from) * i / (act.loops ? act.count : act.count - 1)], act.pose,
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
        ..scale(h / (pose == posePray ? 126 : chair || pose == poseDizzy ? 122 : 105))
        ..translate(pose == posePray ? -44 : -50, chair ? -116.5 : -102.5);
      if (pose == _poseHeld) canvas.clipRect(const Rect.fromLTRB(-50, -50, 150, 89.5)); // no ground, so no shadow on it
      under?.call(canvas);
      paintCoach(canvas, pose(t), look, her: her, full: true);
      if (pose == poseDizzy) _paintStars(canvas, t);
      canvas.restore();
    }
  });
  return cutOut(people, ratio);
}

/// It lying down and pulling the blanket up, or [asleep] under it.
Future<Uint8List> drawBed({required bool asleep, required bool her, required CoachLook look, required double ratio, int frames = FloatingAct.frames}) async {
  final w = (floatingBedSize.width * ratio).round(), h = (floatingBedSize.height * ratio).round(), columns = math.min(frames, FloatingAct.columns);
  final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
  for (var i = 0; i < frames; i++) {
    canvas
      ..save()
      ..translate(w * (i % columns).toDouble(), h * (i ~/ columns).toDouble())
      ..clipRect(Rect.fromLTWH(3 * ratio, 3 * ratio, w - 6 * ratio, h - 6 * ratio))
      ..scale(ratio);
    final t = i / frames, k = i / math.max(1, frames - 1);
    asleep ? _paintAsleep(canvas, t, look, her) : _paintAsleep(canvas, 0, look, her, cover: k * k * (3 - 2 * k));
    canvas.restore();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(w * columns, h * (frames / columns).ceil());
  picture.dispose();
  return cutOut(image, ratio);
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
