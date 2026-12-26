import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../logic/coach_look.dart';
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
  tea(poseTea, 0.1, 0.95),
  sleepy(poseSleepy);

  final CoachPose Function(double t) pose;
  final double from, to; // the part of the loop that is shown
  const FloatingAct(this.pose, [this.from = 0, this.to = 1]);

  static const columns = 6, rows = 5;
  static const frames = columns * rows;

  /// Whether it can go round and round.
  bool get loops => from == 0 && to == 1;
}

/// One frame, in the phone's own units.
const floatingActSize = Size(70, 106);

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
        FloatingAct.columns, her, look, ratio);

/// The coach standing still, for when nothing may move.
Future<Uint8List> drawStill({required bool her, required CoachLook look, required double ratio}) => _draw(const [0], poseCalm, 1, her, look, ratio);

Future<Uint8List> _draw(List<double> times, CoachPose Function(double t) pose, int columns, bool her, CoachLook look, double ratio) async {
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

  final people = await paint((canvas) {
    for (final (i, t) in times.indexed) {
      canvas
        ..save()
        ..translate(w * (i % columns + 0.5), h * (i ~/ columns + 1.0))
        ..clipRect(Rect.fromLTWH(-w / 2, -h.toDouble(), w.toDouble(), h - 3.0 * ratio))
        // Seen from the side it needs more room, and its rug ends inside the frame.
        ..clipRect(pose == posePray ? Rect.fromLTRB(-w / 2 + 5 * ratio, -h.toDouble(), w / 2 - 5 * ratio, h.toDouble()) : Rect.largest)
        ..scale(h / (pose == posePray ? 126 : 105))
        ..translate(pose == posePray ? -44 : -50, -102.5);
      if (pose == _poseHeld) canvas.clipRect(const Rect.fromLTRB(-50, -50, 150, 89.5)); // no ground, so no shadow on it
      paintCoach(canvas, pose(t), look, her: her, full: true);
      canvas.restore();
    }
  });
  final sticker = await paint((canvas) {
    void around(double by, Color color, [Offset off = Offset.zero, double blur = 0]) {
      final paint = Paint()..colorFilter = ColorFilter.matrix([0, 0, 0, 0, color.r * 255, 0, 0, 0, 0, color.g * 255, 0, 0, 0, 0, color.b * 255, 0, 0, 0, color.a * 3, 0]);
      if (blur > 0) paint.imageFilter = ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur);
      for (var i = 0; i < 16; i++) {
        canvas.drawImage(people, off + Offset.fromDirection(i * math.pi / 8, by), paint);
      }
    }

    around(2.9 * ratio, const Color(0xFF8C8272));
    around(2.3 * ratio, const Color(0xFFFFFDF6));
    canvas.drawImage(people, Offset.zero, Paint());
  });
  people.dispose();
  final bytes = await sticker.toByteData(format: ui.ImageByteFormat.png);
  sticker.dispose();
  return bytes!.buffer.asUint8List();
}
