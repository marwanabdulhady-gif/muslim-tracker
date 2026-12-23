import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'base.dart';
import 'crayon_canvas.dart';
import '../../logic/coach_look.dart';

/// Who the figure represents.
enum FigureStyle { man, woman, kid }

// -------------------------------------------------------------------------
// Praying figure (side view): qiyam → ruku → qiyam → sujood → jalsa → sujood
// -------------------------------------------------------------------------

class _SidePose {
  final Offset head, shoulder, hip, knee, foot, toe, elbow, hand;
  const _SidePose(this.head, this.shoulder, this.hip, this.knee, this.foot, this.toe, this.elbow, this.hand);

  _SidePose lerp(_SidePose o, double t) {
    Offset l(Offset a, Offset b) => Offset.lerp(a, b, t)!;
    return _SidePose(l(head, o.head), l(shoulder, o.shoulder), l(hip, o.hip), l(knee, o.knee), l(foot, o.foot),
        l(toe, o.toe), l(elbow, o.elbow), l(hand, o.hand));
  }
}

const _qiyam = _SidePose(Offset(50, 15), Offset(50, 27), Offset(50, 55), Offset(50, 73), Offset(50, 91), Offset(43, 91),
    Offset(44, 41), Offset(53, 37));
const _ruku = _SidePose(Offset(24, 51), Offset(33, 53), Offset(60, 53), Offset(60, 72), Offset(60, 91), Offset(53, 91),
    Offset(44, 62), Offset(58, 69));
const _sujood = _SidePose(Offset(30, 86), Offset(40, 80), Offset(66, 71), Offset(56, 88), Offset(72, 91), Offset(70, 85),
    Offset(42, 87), Offset(33, 91));
const _jalsa = _SidePose(Offset(57, 40), Offset(58, 52), Offset(61, 77), Offset(44, 88), Offset(63, 91), Offset(67, 91),
    Offset(52, 66), Offset(45, 79));

const _sequence = [_qiyam, _qiyam, _ruku, _ruku, _qiyam, _sujood, _sujood, _jalsa, _jalsa, _sujood, _sujood, _qiyam];

_SidePose _poseAt(double t) {
  final n = _sequence.length;
  final x = t * n;
  final i = x.floor() % n;
  final f = ease(x - x.floor());
  return _sequence[i].lerp(_sequence[(i + 1) % n], f);
}

IlloPainterFn prayerPainter(FigureStyle style) => (canvas, size, t, done, c) {
      // light from above when the prayers are complete
      glow(canvas, const Offset(50, 45), 50, c.accent, done);

      // prayer mat with fringe
      final mat = RRect.fromRectAndRadius(const Rect.fromLTRB(14, 91, 86, 97), const Radius.circular(2));
      canvas.drawRRect(mat, fillP(c.accent.withValues(alpha: 0.85)));
      canvas.drawLine(const Offset(18, 94), const Offset(82, 94), strokeP(c.paper.withValues(alpha: 0.6), 0.8));
      for (double x = 14; x <= 86; x += 72) {
        for (var k = 0; k < 4; k++) {
          canvas.drawLine(Offset(x, 92 + k * 1.5), Offset(x + (x < 50 ? -3 : 3), 92 + k * 1.5), strokeP(c.accent, 0.8));
        }
      }
      // mihrab arch on the mat's head end
      final arch = Path()
        ..moveTo(18, 97)
        ..lineTo(18, 93)
        ..quadraticBezierTo(22, 89, 26, 93)
        ..lineTo(26, 97);
      canvas.drawPath(arch, strokeP(c.paper.withValues(alpha: 0.8), 0.9));

      final p = _poseAt(t);
      _drawSideFigure(canvas, p, style, c);
      doneSparkles(canvas, done, c.accent, center: const Offset(50, 45), radius: 42);
    };

void _drawSideFigure(Canvas canvas, _SidePose p, FigureStyle style, IlloColors c) {
  final ink = c.ink;
  final kid = style == FigureStyle.kid;
  final woman = style == FigureStyle.woman;
  final cloth = kid ? c.accent : ink;

  // legs / lower robe
  final legW = woman ? 13.0 : (kid ? 7.5 : 10.0);
  canvas.drawPath(
    Path()
      ..moveTo(p.hip.dx, p.hip.dy)
      ..lineTo(p.knee.dx, p.knee.dy)
      ..lineTo(p.foot.dx, p.foot.dy),
    strokeP(kid ? ink : cloth, legW),
  );
  canvas.drawLine(p.foot, p.toe, strokeP(ink, 4.5));

  // torso
  canvas.drawLine(p.shoulder, p.hip, strokeP(cloth, woman ? 17 : (kid ? 13 : 14)));
  if (woman) {
    // abaya flowing from shoulder past the hip
    canvas.drawPath(
      Path()
        ..moveTo(p.shoulder.dx, p.shoulder.dy)
        ..quadraticBezierTo(p.hip.dx, p.hip.dy, p.knee.dx, p.knee.dy),
      strokeP(cloth, 15),
    );
  }

  // arm
  canvas.drawPath(
    Path()
      ..moveTo(p.shoulder.dx, p.shoulder.dy)
      ..lineTo(p.elbow.dx, p.elbow.dy)
      ..lineTo(p.hand.dx, p.hand.dy),
    strokeP(woman ? cloth : (kid ? c.accent : ink), woman ? 7.5 : 6.5),
  );
  canvas.drawCircle(p.hand, 2.6, fillP(ink));

  // head
  final hr = kid ? 8.5 : 7.0;
  if (woman) {
    // hijab: rounded head + drape to the shoulder, face opening toward qibla
    canvas.drawLine(p.head, p.shoulder, strokeP(cloth, 15));
    canvas.drawCircle(p.head, hr + 1.8, fillP(cloth));
    final dir = (p.head - p.shoulder);
    final n = dir / (dir.distance == 0 ? 1 : dir.distance);
    final facing = Offset(-n.dy, n.dx) * -1; // perpendicular, toward the front
    canvas.drawOval(
      Rect.fromCenter(center: p.head + facing * 3.4, width: 6.5, height: 8.5),
      fillP(c.paper.withValues(alpha: 0.9)),
    );
  } else {
    canvas.drawCircle(p.head, hr, fillP(ink));
    // kufi / kid cap
    final dir = (p.head - p.shoulder);
    final n = dir / (dir.distance == 0 ? 1 : dir.distance);
    final capC = p.head + n * (hr * 0.55);
    canvas.drawCircle(capC, hr * 0.62, fillP(kid ? c.accent : c.paper.withValues(alpha: 0.92)));
    canvas.drawCircle(capC, hr * 0.62, strokeP(ink, 1.2));
  }
}

// -------------------------------------------------------------------------
// Exercising figure (front view): jumping jacks + side stretches
// -------------------------------------------------------------------------

class _FrontPose {
  final List<Offset> pts; // head, neck, pelvis, lElbow, lHand, rElbow, rHand, lKnee, lFoot, rKnee, rFoot
  const _FrontPose(this.pts);
  _FrontPose lerp(_FrontPose o, double t) =>
      _FrontPose(List.generate(pts.length, (i) => Offset.lerp(pts[i], o.pts[i], t)!));
  _FrontPose mirror() => _FrontPose([
        Offset(100 - pts[0].dx, pts[0].dy),
        Offset(100 - pts[1].dx, pts[1].dy),
        Offset(100 - pts[2].dx, pts[2].dy),
        Offset(100 - pts[5].dx, pts[5].dy),
        Offset(100 - pts[6].dx, pts[6].dy),
        Offset(100 - pts[3].dx, pts[3].dy),
        Offset(100 - pts[4].dx, pts[4].dy),
        Offset(100 - pts[9].dx, pts[9].dy),
        Offset(100 - pts[10].dx, pts[10].dy),
        Offset(100 - pts[7].dx, pts[7].dy),
        Offset(100 - pts[8].dx, pts[8].dy),
      ]);
}

const _stand = _FrontPose([
  Offset(50, 15), Offset(50, 28), Offset(50, 56), //
  Offset(42, 42), Offset(40, 56), Offset(58, 42), Offset(60, 56),
  Offset(46, 74), Offset(45, 92), Offset(54, 74), Offset(55, 92),
]);
const _jack = _FrontPose([
  Offset(50, 14), Offset(50, 27), Offset(50, 56), //
  Offset(38, 19), Offset(35, 6), Offset(62, 19), Offset(65, 6),
  Offset(41, 74), Offset(33, 92), Offset(59, 74), Offset(67, 92),
]);
const _bend = _FrontPose([
  Offset(37, 19), Offset(42, 31), Offset(50, 56), //
  Offset(36, 46), Offset(37, 61), Offset(52, 14), Offset(32, 8),
  Offset(43, 74), Offset(37, 92), Offset(57, 74), Offset(63, 92),
]);

final _fitSeq = [_stand, _jack, _stand, _jack, _stand, _bend, _bend, _stand, _bend.mirror(), _bend.mirror(), _stand];

IlloPainterFn fitnessPainter(FigureStyle style) => (canvas, size, t, done, c) {
      glow(canvas, const Offset(50, 50), 48, c.accent, done);
      final n = _fitSeq.length;
      final x = t * n;
      final i = x.floor() % n;
      final pose = _fitSeq[i].lerp(_fitSeq[(i + 1) % n], ease(x - x.floor()));
      // little hop on the jacks
      final hop = (i == 0 || i == 2) ? -3 * pingPong(x - x.floor()) : 0.0;
      canvas.save();
      canvas.translate(0, hop);

      final p = pose.pts;
      final ink = c.ink;
      final kid = style == FigureStyle.kid;
      final woman = style == FigureStyle.woman;
      final shirt = kid ? c.accent : ink;

      // ground shadow
      canvas.restore();
      canvas.drawOval(Rect.fromCenter(center: const Offset(50, 94), width: 44 + hop * 2, height: 4),
          fillP(ink.withValues(alpha: 0.15)));
      canvas.save();
      canvas.translate(0, hop);

      final limb = strokeP(ink, kid ? 6.0 : 6.5);
      // legs
      canvas.drawPath(Path()..moveTo(p[2].dx, p[2].dy)..lineTo(p[7].dx, p[7].dy)..lineTo(p[8].dx, p[8].dy), limb);
      canvas.drawPath(Path()..moveTo(p[2].dx, p[2].dy)..lineTo(p[9].dx, p[9].dy)..lineTo(p[10].dx, p[10].dy), limb);
      // torso (woman: longer tunic)
      canvas.drawLine(p[1], woman ? Offset.lerp(p[1], p[2], 1.25)! : p[2], strokeP(shirt, woman ? 16 : 13));
      // arms
      final arm = strokeP(woman ? shirt : (kid ? c.accent : ink), 6);
      canvas.drawPath(Path()..moveTo(p[1].dx, p[1].dy)..lineTo(p[3].dx, p[3].dy)..lineTo(p[4].dx, p[4].dy), arm);
      canvas.drawPath(Path()..moveTo(p[1].dx, p[1].dy)..lineTo(p[5].dx, p[5].dy)..lineTo(p[6].dx, p[6].dy), arm);
      canvas.drawCircle(p[4], 2.6, fillP(ink));
      canvas.drawCircle(p[6], 2.6, fillP(ink));
      // head
      final hr = kid ? 8.5 : 7.0;
      if (woman) {
        canvas.drawLine(p[0], p[1], strokeP(shirt, 13));
        canvas.drawCircle(p[0], hr + 1.8, fillP(shirt));
        canvas.drawOval(Rect.fromCenter(center: p[0] + const Offset(0, 0.8), width: 7.5, height: 9),
            fillP(c.paper.withValues(alpha: 0.9)));
      } else {
        canvas.drawCircle(p[0], hr, fillP(ink));
        if (kid) {
          canvas.drawArc(Rect.fromCircle(center: p[0], radius: hr), 3.3, 2.8, true, fillP(c.accent));
        }
      }
      canvas.restore();
      doneSparkles(canvas, done, c.accent);
    };

/// Interpolates between two values (exposed for small painters).
double lerpD(double a, double b, double t) => lerpDouble(a, b, t)!;

// -------------------------------------------------------------------------
// The coach: flat, no outlines, faceless, muted colours — hands together at
// the chest in a greeting. Woman: hijab over a long dress. Man: kufi, short
// beard and a thobe with a placket.
// -------------------------------------------------------------------------

const _skin = Color(0xFFF2CDB0);
const _hair = Color(0xFF3B3431);

/// How the coach feels right now. It has no face, so it shows it with its
/// whole body: the tilt of the head, the hands, a hop, and little signs.
enum CoachMood {
  /// Breathing quietly, hands together.
  calm,

  /// Says hello: one hand up, waving.
  wave,

  /// Pleased: a happy sway, hearts float up.
  happy,

  /// Celebrating: both arms up, hopping, sparkles.
  cheer,

  /// Thinking: hand on the chin, head tilted, a thought bubble.
  think,

  /// Caring: hand on the heart, head bowed softly, a warm heart beside.
  care,

  /// Making dua: both palms raised.
  dua,

  /// Reading: an open book in both hands, a page turning now and then.
  read,

  /// Resting: a glass of tea, steaming.
  tea,

  /// Nodding off beside a lantern.
  sleepy,

  /// Busy writing: a pen going over an open notebook.
  write,

  /// Opening up again: a big key in one hand.
  key,
}

/// Colours of the coach's thobe or dress, by [CoachLook.clothes].
List<Color> coachClothes(bool woman) => woman
    ? const [Color(0xFFC98A98), Color(0xFF8E7FA8), Color(0xFF6F8FA6), Color(0xFF8FA58A), Color(0xFFC79A5B), Color(0xFFB5735A), Color(0xFF5F6675), Color(0xFFE5DBC8)]
    : const [Color(0xFF8FA58A), Color(0xFFEDE6D6), Color(0xFF6F8FA6), Color(0xFFB08D6E), Color(0xFFC79A5B), Color(0xFF8E7FA8), Color(0xFF5F6675), Color(0xFFB5735A)];

/// Colours of what's on its head, by [CoachLook.headColor].
List<Color> coachHeads(bool woman) => woman
    ? const [Color(0xFFE9D9C7), Color(0xFFFAF5EA), Color(0xFFD9A5AE), Color(0xFFA9BFA2), Color(0xFF9DB4C8), Color(0xFFBBAACB), Color(0xFF5F6675), Color(0xFFE0BE7E)]
    : const [Color(0xFFEDEAE1), Color(0xFFC9584C), Color(0xFF4F7D6B), Color(0xFF6F8FA6), Color(0xFFC79A5B), Color(0xFF8E7FA8), Color(0xFF4A4F5C), Color(0xFFB08D6E)];

Color _shaded(Color c, [double by = 0.2]) => Color.lerp(c, const Color(0xFF2A2320), by)!;


/// [sky] is the light behind the coach, when it follows the time of day.
IlloPainterFn coachPainter(FigureStyle style, [CoachMood mood = CoachMood.calm, Color? sky, CoachLook look = const CoachLook()]) => (canvas, size, t, done, c) {
      // The coach sits on its own light disc, also at night.
      if (canvas is CrayonCanvas) canvas = canvas.onLightPaper();
      final woman = style == FigureStyle.woman;
      final clothes = coachClothes(woman)[look.clothes], sleeve = _shaded(clothes);
      final head = coachHeads(woman)[look.headColor];

      // body language per mood: hop, head tilt
      final (double bob, double tilt) = switch (mood) {
        CoachMood.calm => (wave(t) * 1.0, wave(t, 1, 0.25) * 0.03),
        CoachMood.wave => (wave(t, 2) * 0.8, 0.08 + wave(t, 2) * 0.03),
        CoachMood.happy => (-(wave(t, 2).abs()) * 2.2, wave(t, 2) * 0.12),
        CoachMood.cheer => (-(wave(t, 3).abs()) * 5.0, wave(t, 3) * 0.06),
        CoachMood.think => (wave(t) * 0.6, -0.16 + wave(t) * 0.02),
        CoachMood.care => (wave(t) * 0.8, 0.13),
        CoachMood.dua => (wave(t) * 0.7, -0.04 + wave(t) * 0.015),
        CoachMood.read => (wave(t) * 0.6, 0.1 + wave(t) * 0.02),
        CoachMood.tea => (wave(t) * 0.8, wave(t, 1, 0.25) * 0.04),
        CoachMood.write => (wave(t) * 0.5, 0.14 + wave(t, 2) * 0.03),
        CoachMood.key => (wave(t, 2) * 0.8, -0.07 + wave(t, 2) * 0.03),
        CoachMood.sleepy => (wave(t) * 1.2, 0.17 + math.max(0, wave(t)) * 0.09),
      };

      // soft round backdrop
      canvas.drawCircle(const Offset(50, 52), 46, fillP(sky ?? (woman ? const Color(0xFFF1E3E1) : const Color(0xFFE3EBE2))));
      glow(canvas, const Offset(50, 48), 46, c.accent, mood == CoachMood.cheer ? 0.6 + wave(t, 3) * 0.2 : done);

      canvas.save();
      canvas.translate(0, bob);
      // arms behind the body for cheering, so sleeves come out of the shoulders
      if (mood == CoachMood.cheer) {
        final lift = wave(t, 3) * 3;
        _arm(canvas, const Offset(35, 70), Offset(22, 40 - lift), sleeve);
        _arm(canvas, const Offset(65, 70), Offset(78, 40 + lift), sleeve);
      }
      if (woman) {
        _coachWomanBody(canvas, clothes);
      } else {
        _coachManBody(canvas, clothes, sleeve);
      }
      // head turns around the neck
      final pivot = Offset(50, woman ? 66 : 58);
      canvas.save();
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate(tilt);
      canvas.translate(-pivot.dx, -pivot.dy);
      if (woman) {
        _coachWomanHead(canvas, look, head);
      } else {
        _coachManHead(canvas, look, head);
      }
      if (look.glasses) _glasses(canvas, Offset(50, woman ? 43 : 42));
      canvas.restore();

      // hands
      switch (mood) {
        case CoachMood.calm:
        case CoachMood.happy:
          _clasped(canvas, Offset(50, woman ? 81 : 80), sleeve);
        case CoachMood.wave:
          _arm(canvas, const Offset(64, 72), Offset(76 + wave(t, 2) * 4, 46), sleeve);
          _hand(canvas, const Offset(44, 82), sleeve);
        case CoachMood.cheer:
          break;
        case CoachMood.think:
          _arm(canvas, const Offset(62, 76), const Offset(55, 58), sleeve, bend: const Offset(66, 66));
          _hand(canvas, const Offset(42, 82), sleeve);
        case CoachMood.care:
          _arm(canvas, const Offset(36, 74), const Offset(44, 72), sleeve, bend: const Offset(38, 80));
          _hand(canvas, const Offset(58, 84), sleeve);
        case CoachMood.dua:
          _arm(canvas, const Offset(31, 74), const Offset(41, 73), sleeve, bend: const Offset(29, 90));
          _arm(canvas, const Offset(69, 74), const Offset(59, 73), sleeve, bend: const Offset(71, 90));
          _palm(canvas, const Offset(43, 72), 0.35);
          _palm(canvas, const Offset(57, 72), -0.35);
        case CoachMood.read:
          _arm(canvas, const Offset(31, 74), const Offset(36, 84), sleeve, bend: const Offset(27, 86));
          _arm(canvas, const Offset(69, 74), const Offset(64, 84), sleeve, bend: const Offset(73, 86));
          _book(canvas, const Offset(50, 80), t);
        case CoachMood.tea:
          _hand(canvas, const Offset(41, 84), sleeve);
          _arm(canvas, const Offset(66, 74), const Offset(62, 73), sleeve, bend: const Offset(74, 86));
          _teaGlass(canvas, const Offset(60, 70), t);
        case CoachMood.write:
          _notebook(canvas, const Offset(50, 88));
          final along = (t * 2) % 1;
          final tip = Offset(56 - along * 20, 87 + (t * 2).floor() * 3.0 + wave(t, 12) * 0.9);
          _arm(canvas, const Offset(33, 74), const Offset(33, 87), sleeve, bend: const Offset(25, 84));
          final hand = tip + const Offset(7, -5);
          _arm(canvas, const Offset(67, 74), hand, sleeve, bend: const Offset(78, 86));
          canvas.drawLine(tip, hand + const Offset(5, -9), strokeP(const Color(0xFF2F4E6E), 2.2));
        case CoachMood.key:
          _hand(canvas, const Offset(43, 83), sleeve);
          final at = Offset(76, 58 + wave(t, 2) * 1.5);
          _arm(canvas, const Offset(65, 73), at, sleeve, bend: const Offset(77, 76));
          _key(canvas, at, wave(t, 2) * 0.12);
        case CoachMood.sleepy:
          _clasped(canvas, Offset(50, woman ? 83 : 82), sleeve);
          _lantern(canvas, const Offset(83, 76), t);
      }
      canvas.restore();

      // the feeling, drawn beside the coach
      switch (mood) {
        case CoachMood.happy:
          for (var i = 0; i < 2; i++) {
            final p = (t * 2 + i * 0.5) % 1;
            _heart(canvas, Offset(i == 0 ? 78 : 22, 40 - p * 26), 5 * (1 - p * 0.4), const Color(0xFFE07A86).withValues(alpha: 1 - p));
          }
        case CoachMood.cheer:
          for (var i = 0; i < 5; i++) {
            final p = (t * 1.5 + i / 5) % 1;
            final x = 14.0 + i * 18;
            sparkle(canvas, Offset(x, 30 - p * 20), 3.5 * (1 - p), [c.accent, const Color(0xFFE8B04B), const Color(0xFFE07A86)][i % 3]);
          }
        case CoachMood.think:
          final dots = (t * 3).floor() % 3 + 1;
          canvas.drawCircle(const Offset(70, 26), 2, fillP(c.ink.withValues(alpha: 0.35)));
          canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(70, 6, 26, 14), const Radius.circular(7)), fillP(Colors.white.withValues(alpha: 0.9)));
          for (var i = 0; i < dots; i++) {
            canvas.drawCircle(Offset(76 + i * 7.0, 13), 1.8, fillP(c.ink.withValues(alpha: 0.7)));
          }
        case CoachMood.care:
          final beat = wave(t, 2) > 0.6 ? 1.18 : 1.0;
          _heart(canvas, const Offset(80, 30), 6 * beat, const Color(0xFFE07A86));
        case CoachMood.wave:
          final p = (t * 2) % 1;
          canvas.drawArc(Rect.fromCircle(center: const Offset(80, 44), radius: 10 + p * 4), -1.2, 0.9, false, strokeP(c.ink.withValues(alpha: 0.4 * (1 - p)), 1.4));
        case CoachMood.sleepy:
          for (var i = 0; i < 2; i++) {
            final p = (t + i * 0.5) % 1;
            final at = Offset(68 + p * 12, 30 - p * 20), r = 2.6 + p * 2.6;
            canvas.drawPath(
                Path()
                  ..moveTo(at.dx - r, at.dy - r)
                  ..lineTo(at.dx + r, at.dy - r)
                  ..lineTo(at.dx - r, at.dy + r)
                  ..lineTo(at.dx + r, at.dy + r),
                strokeP((sky != null && sky.computeLuminance() < 0.4 ? const Color(0xFFFFF0C8) : c.ink).withValues(alpha: 1 - p), 1.8));
          }
        case CoachMood.dua:
          for (var i = 0; i < 3; i++) {
            final p = (t + i / 3) % 1;
            sparkle(canvas, Offset(36.0 + i * 14, 62 - p * 14), 2.6 * (1 - p), const Color(0xFFE8B04B));
          }
        case CoachMood.key:
          final p = (t * 2) % 1;
          sparkle(canvas, Offset(90, 34 - p * 5), 3.4 * (1 - p), const Color(0xFFE8B04B));
        case CoachMood.calm:
        case CoachMood.read:
        case CoachMood.tea:
        case CoachMood.write:
          break;
      }
      doneSparkles(canvas, done, c.accent, center: const Offset(50, 48), radius: 44);
    };

void _clasped(Canvas canvas, Offset at, Color sleeve) {
  // two hands pressed together, sleeves meeting under them
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - 13, at.dy + 12)
        ..quadraticBezierTo(at.dx - 6, at.dy + 2, at.dx, at.dy + 4)
        ..quadraticBezierTo(at.dx + 6, at.dy + 2, at.dx + 13, at.dy + 12)
        ..close(),
      fillP(sleeve));
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - 3.2, at.dy + 6)
        ..quadraticBezierTo(at.dx - 3.6, at.dy - 5, at.dx, at.dy - 8)
        ..quadraticBezierTo(at.dx + 3.6, at.dy - 5, at.dx + 3.2, at.dy + 6)
        ..close(),
      fillP(_skin));
}

/// A sleeve from the shoulder to a hand, optionally through an elbow.
void _arm(Canvas canvas, Offset from, Offset to, Color sleeve, {Offset? bend}) {
  final path = Path()..moveTo(from.dx, from.dy);
  if (bend != null) {
    path.quadraticBezierTo(bend.dx, bend.dy, to.dx, to.dy);
  } else {
    path.lineTo(to.dx, to.dy);
  }
  canvas.drawPath(path, strokeP(sleeve, 7.5));
  canvas.drawCircle(to, 3.6, fillP(_skin));
}

/// One hand resting at the waist.
void _hand(Canvas canvas, Offset at, Color sleeve) {
  canvas.drawCircle(at + const Offset(0, -3), 4.2, fillP(sleeve));
  canvas.drawCircle(at, 3.4, fillP(_skin));
}

/// An open palm facing up, leaning by [turn].
void _palm(Canvas canvas, Offset at, double turn) {
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(turn);
  canvas.drawOval(Rect.fromCenter(center: const Offset(0, -3), width: 8, height: 12), fillP(_skin));
  canvas.restore();
}

/// An open book seen from behind, with a page lifting once a loop.
void _book(Canvas canvas, Offset at, double t) {
  const cover = Color(0xFF4F8472), page = Color(0xFFFFFBF2);
  for (final s in const [-1.0, 1.0]) {
    canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - 6)
          ..quadraticBezierTo(at.dx + s * 8, at.dy - 11, at.dx + s * 17, at.dy - 8)
          ..lineTo(at.dx + s * 17, at.dy + 8)
          ..quadraticBezierTo(at.dx + s * 8, at.dy + 5, at.dx, at.dy + 10)
          ..close(),
        fillP(cover));
  }
  final lift = (t * 2.5).clamp(0.0, 1.0);
  if (lift < 1) {
    final x = 15 * (1 - 2 * ease(lift));
    canvas.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - 6)
          ..quadraticBezierTo(at.dx + x * 0.5, at.dy - 17, at.dx + x, at.dy - 13)
          ..lineTo(at.dx + x, at.dy - 7)
          ..lineTo(at.dx, at.dy - 4)
          ..close(),
        fillP(page));
  }
}

void _teaGlass(Canvas canvas, Offset at, double t) {
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - 4.5, at.dy - 6)
        ..quadraticBezierTo(at.dx - 2.4, at.dy, at.dx - 4, at.dy + 6)
        ..lineTo(at.dx + 4, at.dy + 6)
        ..quadraticBezierTo(at.dx + 2.4, at.dy, at.dx + 4.5, at.dy - 6)
        ..close(),
      fillP(const Color(0xFFC26A35)));
  for (var i = 0; i < 2; i++) {
    final p = (t * 1.5 + i * 0.5) % 1;
    final x = at.dx - 2 + i * 4.0, y = at.dy - 9 - p * 9;
    canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 2.4, y - 2.5, x, y - 5)
          ..quadraticBezierTo(x - 2.4, y - 7.5, x, y - 10),
        strokeP(const Color(0xFF7D8696).withValues(alpha: 0.8 * (1 - p)), 1.4));
  }
}

void _lantern(Canvas canvas, Offset at, double t) {
  glow(canvas, at, 20, const Color(0xFFFFD36B), 1.1 + wave(t, 3) * 0.2);
  canvas.drawArc(Rect.fromCircle(center: at + const Offset(0, -10), radius: 3), math.pi, math.pi, false, strokeP(const Color(0xFF8A6A48), 1.4));
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - 5, at.dy - 7)
        ..lineTo(at.dx + 5, at.dy - 7)
        ..lineTo(at.dx + 6.5, at.dy + 7)
        ..lineTo(at.dx - 6.5, at.dy + 7)
        ..close(),
      fillP(const Color(0xFFFFD877)));
  canvas.drawLine(at + const Offset(-7, 8), at + const Offset(7, 8), strokeP(const Color(0xFF8A6A48), 2.4));
  canvas.drawLine(at + const Offset(-5, -8), at + const Offset(5, -8), strokeP(const Color(0xFF8A6A48), 2.2));
}

void _heart(Canvas canvas, Offset c, double r, Color color) {
  final p = Path()
    ..moveTo(c.dx, c.dy + r * 0.9)
    ..cubicTo(c.dx - r * 1.6, c.dy - r * 0.2, c.dx - r * 0.7, c.dy - r * 1.3, c.dx, c.dy - r * 0.45)
    ..cubicTo(c.dx + r * 0.7, c.dy - r * 1.3, c.dx + r * 1.6, c.dy - r * 0.2, c.dx, c.dy + r * 0.9)
    ..close();
  canvas.drawPath(p, fillP(color));
}

void _coachManBody(Canvas canvas, Color thobe, Color placket) {
  // body: long tunic, slightly flared
  canvas.drawPath(
      Path()
        ..moveTo(26, 100)
        ..quadraticBezierTo(25, 72, 33, 66)
        ..quadraticBezierTo(50, 60, 67, 66)
        ..quadraticBezierTo(75, 72, 74, 100)
        ..close(),
      fillP(thobe));
  canvas.drawRect(const Rect.fromLTWH(48.6, 64, 2.8, 36), fillP(placket));
  // neck
  canvas.drawRect(const Rect.fromLTWH(45.5, 56, 9, 8), fillP(_skin));
  canvas.drawPath(
      Path()
        ..moveTo(44, 63)
        ..quadraticBezierTo(50, 68, 56, 63)
        ..lineTo(56, 65)
        ..quadraticBezierTo(50, 70, 44, 65)
        ..close(),
      fillP(placket));
}

void _coachManHead(Canvas canvas, CoachLook look, Color cloth) {
  final ghutra = look.head == 1;
  if (ghutra) {
    // the cloth falling behind the shoulders
    canvas.drawPath(
        Path()
          ..moveTo(35, 30)
          ..quadraticBezierTo(29, 50, 27, 72)
          ..quadraticBezierTo(50, 78, 73, 72)
          ..quadraticBezierTo(71, 50, 65, 30)
          ..close(),
        fillP(_shaded(cloth, 0.1)));
    canvas.drawRect(const Rect.fromLTWH(45.5, 54, 9, 9), fillP(_skin));
  }
  // head (no features), ears
  canvas.drawOval(Rect.fromCenter(center: const Offset(50, 42), width: 25, height: 29), fillP(_skin));
  canvas.drawOval(Rect.fromCenter(center: const Offset(37.6, 44), width: 4.5, height: 7), fillP(_skin));
  canvas.drawOval(Rect.fromCenter(center: const Offset(62.4, 44), width: 4.5, height: 7), fillP(_skin));
  // short beard along the jaw
  if (look.beard) canvas.drawPath(
      Path()
        ..moveTo(38.6, 46)
        ..quadraticBezierTo(39.5, 55.5, 50, 56.5)
        ..quadraticBezierTo(60.5, 55.5, 61.4, 46)
        ..quadraticBezierTo(58, 52.5, 50, 53.2)
        ..quadraticBezierTo(42, 52.5, 38.6, 46)
        ..close(),
      fillP(_hair.withValues(alpha: 0.92)));
  if (ghutra) {
    // over the head and down both sides, with the black cord around it
    canvas.drawPath(
        Path()
          ..moveTo(33, 62)
          ..quadraticBezierTo(33, 24, 50, 20)
          ..quadraticBezierTo(67, 24, 67, 62)
          ..quadraticBezierTo(63, 60, 62.5, 44)
          ..quadraticBezierTo(61, 33, 50, 32)
          ..quadraticBezierTo(39, 33, 37.5, 44)
          ..quadraticBezierTo(37, 60, 33, 62)
          ..close(),
        fillP(cloth));
    canvas.drawPath(
        Path()
          ..moveTo(37.5, 31)
          ..quadraticBezierTo(50, 25.5, 62.5, 31),
        strokeP(const Color(0xFF26262B), 2.6));
    return;
  }
  // hair, under the cap or on its own
  final bare = look.head == 2;
  canvas.drawPath(
      Path()
        ..moveTo(37.6, 40)
        ..quadraticBezierTo(bare ? 36 : 38, bare ? 22 : 31, 50, bare ? 23 : 30)
        ..quadraticBezierTo(bare ? 64 : 62, bare ? 22 : 31, 62.4, 40)
        ..lineTo(60, 35)
        ..quadraticBezierTo(50, bare ? 31 : 36, 40, 35)
        ..close(),
      fillP(_hair));
  if (bare) return;
  // kufi
  canvas.drawPath(
      Path()
        ..moveTo(38, 33)
        ..quadraticBezierTo(39, 21, 50, 20.5)
        ..quadraticBezierTo(61, 21, 62, 33)
        ..quadraticBezierTo(50, 30.5, 38, 33)
        ..close(),
      fillP(cloth));
  canvas.drawPath(
      Path()
        ..moveTo(38, 33)
        ..quadraticBezierTo(50, 30.5, 62, 33)
        ..lineTo(62, 34.6)
        ..quadraticBezierTo(50, 32, 38, 34.6)
        ..close(),
      fillP(_shaded(cloth, 0.12)));
}

/// Round glasses: the coach has no eyes, so they're only two rings.
void _glasses(Canvas canvas, Offset at) {
  final line = strokeP(const Color(0xFF3B3431), 1.5);
  canvas.drawCircle(at + const Offset(-5.4, 0), 4, line);
  canvas.drawCircle(at + const Offset(5.4, 0), 4, line);
  canvas.drawLine(at + const Offset(-1.4, -0.4), at + const Offset(1.4, -0.4), line);
}

void _notebook(Canvas canvas, Offset at) {
  canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at + const Offset(0, 1), width: 48, height: 19), const Radius.circular(2)), fillP(const Color(0xFF7A5232)));
  for (final s in const [-1.0, 1.0]) {
    canvas.drawRect(Rect.fromCenter(center: at + Offset(s * 11, 0), width: 20, height: 15), fillP(const Color(0xFFFFFBF2)));
  }
  for (var i = 0; i < 3; i++) {
    canvas.drawLine(at + Offset(4, -4 + i * 4.0), at + Offset(18, -4 + i * 4.0), strokeP(const Color(0xFF8AA6BE), 0.8));
  }
}

void _key(Canvas canvas, Offset at, double turn) {
  const brass = Color(0xFFD9A441);
  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(turn);
  canvas.drawLine(const Offset(0, 2), const Offset(0, -20), strokeP(brass, 3.4));
  canvas.drawLine(const Offset(0, -18), const Offset(6, -18), strokeP(brass, 3));
  canvas.drawLine(const Offset(0, -12.5), const Offset(4.5, -12.5), strokeP(brass, 3));
  canvas.drawCircle(const Offset(0, 7), 5.5, strokeP(brass, 3));
  canvas.restore();
}

void _coachWomanBody(Canvas canvas, Color dress) {
  // long dress
  canvas.drawPath(
      Path()
        ..moveTo(24, 100)
        ..quadraticBezierTo(26, 74, 34, 68)
        ..quadraticBezierTo(50, 62, 66, 68)
        ..quadraticBezierTo(74, 74, 76, 100)
        ..close(),
      fillP(dress));
}

void _coachWomanHead(Canvas canvas, CoachLook look, Color hijab) {
  final hijabShade = _shaded(hijab, 0.1);
  if (look.head == 1) {
    // a long khimar over the shoulders
    canvas.drawPath(
        Path()
          ..moveTo(33, 40)
          ..quadraticBezierTo(20, 66, 21, 92)
          ..quadraticBezierTo(50, 101, 79, 92)
          ..quadraticBezierTo(80, 66, 67, 40)
          ..close(),
        fillP(hijabShade));
  }
  // hijab: round over the head, framing the face, draping onto the chest
  canvas.drawPath(
      Path()
        ..moveTo(29, 70)
        ..quadraticBezierTo(25, 48, 33, 33)
        ..quadraticBezierTo(41, 22, 50, 22)
        ..quadraticBezierTo(59, 22, 67, 33)
        ..quadraticBezierTo(75, 48, 71, 70)
        ..quadraticBezierTo(62, 78, 50, 84)
        ..quadraticBezierTo(38, 78, 29, 70)
        ..close(),
      fillP(hijab));
  // soft shade where the scarf folds under the chin
  canvas.drawPath(
      Path()
        ..moveTo(37, 55)
        ..quadraticBezierTo(50, 66, 63, 55)
        ..quadraticBezierTo(50, 61, 37, 55)
        ..close(),
      fillP(hijabShade));
  // face (no features)
  canvas.drawOval(Rect.fromCenter(center: const Offset(50, 43), width: 22, height: 25), fillP(_skin));
  // the scarf's edge around the face
  canvas.drawOval(Rect.fromCenter(center: const Offset(50, 43), width: 22, height: 25),
      Paint()
        ..color = hijabShade
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6);
  if (look.head == 2) {
    canvas.drawPath(
        Path()
          ..moveTo(37, 34)
          ..quadraticBezierTo(50, 24.5, 63, 34),
        strokeP(_shaded(hijab, 0.4), 3));
  }
}
