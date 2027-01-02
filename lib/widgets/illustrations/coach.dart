import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../logic/coach_look.dart';
import 'base.dart';
import 'coach_figure.dart';
import 'coach_pose.dart';
import 'crayon_canvas.dart';
import 'figures.dart' show FigureStyle;

/// How the coach feels right now. It has no face, so it shows it with its
/// body.
enum CoachMood {
  /// Hands folded, breathing, looking around.
  calm(poseCalm),

  /// Says hello: one hand up, waving.
  wave(poseWave),

  /// Pleased: a hand to the chest and a warm bow.
  happy(poseHappy),

  /// Glad to have you: arms wide open, then a hug.
  hug(poseHug),

  /// Celebrating: both hands up, sparkles.
  cheer(poseCheer),

  /// Thinking: chin on the hand, a thought bubble.
  think(poseThink),

  /// Caring: a hand on the heart, held there.
  care(poseCare),

  /// Making dua: both palms raised.
  dua(poseDua),

  /// Reading an open book.
  read(poseRead),

  /// Resting with a glass of tea.
  tea(poseTea),

  /// Sitting quietly, breathing.
  breathe(poseBreathe),

  /// Nodding off.
  sleepy(poseSleepy),

  /// Busy writing in a notebook.
  write(poseWrite),

  /// At work on a laptop, on a chair.
  laptop(poseLaptop),

  /// Opening up again: showing a key.
  key(poseKey),

  /// Waking up: a stretch and a yawn.
  stretch(poseStretch),

  /// Clapping for you.
  clap(poseClap),

  /// Proud of you: hands on the hips.
  proud(poseProud),

  /// "Look at this."
  point(posePoint),

  /// Time is short: taps the watch.
  watch(poseWatch),

  /// "Come on!"
  come(poseCome),

  /// On the way somewhere.
  walk(poseWalk),

  /// Exercise.
  run(poseRun),

  /// Reading something on the phone, and not impressed.
  phone(posePhone),

  /// A glass of water.
  water(poseWater),

  /// Out at night with a lantern.
  lantern(poseLantern),

  /// A present for you.
  gift(poseGift),

  /// Smells a flower and gives it to you.
  flower(poseFlower),

  /// "Help yourself": a plate of dates.
  dates(poseDates),

  /// Watering the plants.
  pour(posePour),

  /// "Well done."
  thumb(poseThumb),

  /// Jumping for joy.
  jump(poseJump),

  /// Looking for something.
  search(poseSearch),

  /// "I'm listening."
  listen(poseListen),

  /// "Shh."
  hush(poseHush),

  /// "I don't know."
  shrug(poseShrug),

  /// Showing its muscles.
  strong(poseStrong),

  /// Sweeping the floor.
  sweep(poseSweep),

  /// On the phone with family.
  call(poseCall),

  /// Laughing.
  laugh(poseLaugh),

  /// Counting its coins.
  money(poseMoney),

  /// Brushing its teeth.
  brush(poseBrush),

  /// "Oh no."
  oops(poseOops),

  /// Before dawn in Ramadan: beating a small drum to wake the street.
  drum(poseDrum),

  /// Breaking the fast with a date.
  iftar(poseIftar),

  /// Sugar on the Eid biscuits.
  kahk(poseKahk),

  /// Eid money in an envelope, for you.
  eidi(poseEidi),

  /// Feeding the little sheep.
  clover(poseClover),

  /// Holding on to balloons.
  balloons(poseBalloons),

  /// A hand up, waiting for yours.
  highFive(poseHighFive),

  /// The cat in its arms.
  cat(poseCat),

  /// Praying on its rug, seen from the side when the whole coach is drawn.
  pray(posePray);

  final CoachPose Function(double t) pose;
  const CoachMood(this.pose);

  /// How long one loop of it takes.
  Duration get loop => switch (this) { pray => prayLoop, walk => coachLoop * 0.6, _ => coachLoop };
}

/// The moment of the loop that says the most, when nothing may move.
const coachStill = 0.42;

/// Keeps what is coloured in with crayon until its page turns, so a person can
/// move in front of it without colouring it in again at every beat.
class CrayonPage {
  ui.Picture? _picture;
  int? _page;

  void paint(Canvas canvas, double t, void Function(Canvas canvas) draw) {
    if (canvas is! CrayonCanvas) return draw(canvas);
    final page = (t * coachLoop.inMilliseconds / 200).floor(); // the hand changes with it
    if (page != _page) {
      final recorder = ui.PictureRecorder();
      draw(canvas.on(Canvas(recorder)));
      _picture = recorder.endRecording();
      _page = page;
    }
    canvas.plain.drawPicture(_picture!);
  }
}

/// The coach on its disc of light. [sky] is that light when it follows the
/// time of day; without colour there is no disc. [close] shows head and
/// shoulders, for small sizes; [full] the whole coach, down to the shoes, and [sits] has it sit on the floor or stand in a pose it
/// usually does the other way. [slope]: see [CoachPose.slope]. Meant for a loop of [coachLoop].
IlloPainterFn coachPainter(
  FigureStyle style, {
  CoachMood mood = CoachMood.calm,
  Color? sky,
  CoachLook look = const CoachLook(),
  bool close = false,
  bool full = false,
  bool? sits,
  double slope = 0,
}) {
  final her = style == FigureStyle.woman;
  // a girl whose hair shows puts her scarf on to pray
  if (her && look.head == CoachLook.plaits && mood == CoachMood.pray) look = look.copyWith(head: 0);
  final light = sky ?? (her ? const Color(0xFFF1E3E1) : const Color(0xFFDDE8E4));
  final disc = Rect.fromCircle(center: const Offset(50, 52), radius: 46);
  final behind = CrayonPage();
  return (canvas, size, t, done, c) {
    // The coach sits on its own light disc, also at night.
    if (canvas is CrayonCanvas) canvas = canvas.onLightPaper();
    final plain = canvas is CrayonCanvas ? canvas.plain : canvas;
    plain.save();
    if (light.a > 0) {
      behind.paint(canvas, t, (canvas) => canvas.drawOval(disc, fillP(light)));
      // the body ends with the disc; raised hands may leave it
      if (!full) {
        plain.clipPath(Path()
          ..addRect(const Rect.fromLTRB(-20, -20, 120, 56))
          ..addOval(disc)
          ..addRect(const Rect.fromLTRB(4, 50, 96, 56)));
      }
    }
    if (close) {
      plain.translate(50, 46);
      plain.scale(1.3);
      plain.translate(-50, -40);
    }
    final pose = mood.pose(t);
    if (sits != null) pose.sits = sits;
    pose.slope = slope;
    paintCoach(plain, pose, look, her: her, full: full);
    plain.restore();
    _sign(plain, mood, t, light, c);
    doneSparkles(canvas, done, c.accent, center: const Offset(50, 48), radius: 44);
  };
}

/// A small sign beside the coach, where the body alone doesn't say it.
void _sign(Canvas canvas, CoachMood mood, double t, Color light, IlloColors c) {
  switch (mood) {
    case CoachMood.cheer || CoachMood.clap || CoachMood.proud || CoachMood.jump || CoachMood.strong || CoachMood.thumb || CoachMood.balloons:
      final on = (1 - (t - 0.4).abs() * 2.6).clamp(0.0, 1.0);
      for (var i = 0; i < 5; i++) {
        if (i == 2) continue; // not over the head
        final p = (t * 5 + i * 0.37) % 1;
        sparkle(canvas, Offset(10.0 + i * 20, 22 + (i.isEven ? 6 : -8) - p * 12), 3.6 * math.sin(p * math.pi) * on,
            [c.accent, const Color(0xFFE8B04B), const Color(0xFFD9797F)][i % 3]);
      }
    case CoachMood.hug || CoachMood.care || CoachMood.happy || CoachMood.gift || CoachMood.flower || CoachMood.eidi || CoachMood.cat:
      // a heart or two let go
      for (var i = 0; i < 2; i++) {
        final p = ((t - 0.36 - i * 0.16) * 2.6).clamp(0.0, 1.0);
        final at = Offset((i == 0 ? 83.0 : 17.0) + math.sin(p * 7 + i) * 2, 42 - p * 30), r = 3.2 + p * 1.6;
        final heart = Path()
          ..moveTo(at.dx, at.dy + r)
          ..cubicTo(at.dx - r * 1.9, at.dy - r * 0.2, at.dx - r * 0.8, at.dy - r * 1.5, at.dx, at.dy - r * 0.4)
          ..cubicTo(at.dx + r * 0.8, at.dy - r * 1.5, at.dx + r * 1.9, at.dy - r * 0.2, at.dx, at.dy + r)
          ..close();
        final a = math.sin(p * math.pi);
        canvas
          ..drawPath(heart, fillP(const Color(0xFFE8787C).withValues(alpha: a)))
          ..drawPath(heart, strokeP(const Color(0xFF8E3A40).withValues(alpha: a), 0.7));
      }
    case CoachMood.think:
      final ink = strokeP(const Color(0xFF6A5A50), 0.6);
      void bubble(Path path) => canvas
        ..drawPath(path, fillP(Colors.white))
        ..drawPath(path, ink);
      bubble(Path()..addOval(Rect.fromCircle(center: const Offset(69, 25), radius: 1.6)));
      bubble(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(71, 7, 24, 13), const Radius.circular(6.5))));
      for (var i = 0; i < 3; i++) {
        final up = math.max(0.0, wave(t, 5, -i * 0.14));
        canvas.drawCircle(Offset(77 + i * 6.0, 14 - up * 1.6), 1.5, fillP(const Color(0xFF6A5A50)));
      }
    case CoachMood.sleepy:
      final ink = light.a > 0 && light.computeLuminance() < 0.4 ? const Color(0xFFFFF0C8) : const Color(0xFF6A5A50);
      for (var i = 0; i < 2; i++) {
        final p = (t * 2 + i * 0.5) % 1;
        final at = Offset(70 + p * 12, 28 - p * 18), r = 2.2 + p * 2.2;
        canvas.drawPath(
            Path()
              ..moveTo(at.dx - r, at.dy - r)
              ..lineTo(at.dx + r, at.dy - r)
              ..lineTo(at.dx - r, at.dy + r)
              ..lineTo(at.dx + r, at.dy + r),
            strokeP(ink.withValues(alpha: math.sin(p * math.pi)), 1.3));
      }
    case _:
      break;
  }
}
