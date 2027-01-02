import 'package:flutter/material.dart';

import '../../data/docs/kid_room.dart';
import '../../data/docs/relatives.dart';
import '../../logic/coach_look.dart';
import '../../logic/family_look.dart';
import '../../logic/family_tree.dart';
import '../illustrations/base.dart';
import '../illustrations/coach.dart';
import '../illustrations/figures.dart';
import '../illustrations/room.dart' show KeptLampPainter;
import '../kid/kid_room_art.dart' show kidLook;

/// How someone on the tree is drawn: as they were dressed in «أهلي», or as
/// whoever stands in their place.
(CoachLook, bool) faceOf(Kin k, {KidRoomDoc? room}) {
  if (k.person case final p?) return (lookOf(p), k.her);
  if (k.id == FamilyTree.kid) return (kidLook(k.her, plaits: room?.plaits ?? false), k.her);
  return (lookOf(Relative(id: '', name: '', relation: k.her ? 'mother' : 'father')), k.her);
}

/// A face and shoulders in a round. [waiting]: only its pencil line, for
/// someone who hasn't been added.
class FaceRound extends StatelessWidget {
  final CoachLook look;
  final bool her, waiting, kept;
  final double size, seed;
  final Color light, ring;
  final CoachMood mood;
  const FaceRound(this.look, {super.key, required this.her, required this.size, this.seed = 0.3, this.light = const Color(0xFFFFF6E0), this.ring = const Color(0xFF8A6A4E), this.mood = CoachMood.calm, this.waiting = false, this.kept = false});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _Face(look, her, seed, light, ring, mood, waiting)))),
          if (kept) Positioned(right: -size * 0.1, bottom: -size * 0.04, width: size * 0.34, height: size * 0.5, child: const CustomPaint(painter: KeptLampPainter())),
        ]),
      );
}

class _Face extends CustomPainter {
  final CoachLook look;
  final bool her, waiting;
  final double seed;
  final Color light, ring;
  final CoachMood mood;
  const _Face(this.look, this.her, this.seed, this.light, this.ring, this.mood, this.waiting);

  @override
  void paint(Canvas canvas, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2 - 1.5;
    if (waiting) {
      canvas.drawCircle(m, r, Paint()..color = light.withValues(alpha: 0.55));
      final line = Path()..addOval(Rect.fromCircle(center: m, radius: r));
      for (final metric in line.computeMetrics()) {
        for (var d = 0.0; d < metric.length; d += 8) {
          canvas.drawPath(metric.extractPath(d, d + 4.6), strokeP(ring.withValues(alpha: 0.75), 2));
        }
      }
      // someone's outline, in pencil
      final pen = strokeP(ring.withValues(alpha: 0.45), s.width / 34);
      canvas
        ..drawCircle(m - Offset(0, r * 0.22), r * 0.32, pen)
        ..drawArc(Rect.fromCenter(center: m + Offset(0, r * 0.82), width: r * 1.25, height: r * 1.2), 3.5, 2.43, false, pen);
      return;
    }
    canvas
      ..drawCircle(
          m + const Offset(0, 2),
          r,
          Paint()
            ..color = const Color(0x40352A20)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5))
      ..drawCircle(m, r, Paint()..color = light)
      ..save()
      ..clipPath(Path()..addOval(Rect.fromCircle(center: m, radius: r - 0.6)))
      ..scale(s.width / 100)
      ..translate(0, 5);
    coachPainter(her ? FigureStyle.woman : FigureStyle.man, mood: mood, sky: const Color(0x00000000), look: look)(
        canvas, const Size(100, 100), seed, 0, const IlloColors(ink: Color(0xFF2B2430), accent: Color(0xFFE2AC48), paper: Color(0xFFFFFBF2), soft: Color(0x33E2AC48), kid: true));
    canvas
      ..restore()
      ..drawCircle(m, r, strokeP(ring, s.width > 120 ? 6 : 2.6));
  }

  @override
  bool shouldRepaint(_Face old) => old.look != look || old.her != her || old.seed != seed || old.light != light || old.ring != ring || old.mood != mood || old.waiting != waiting;
}
