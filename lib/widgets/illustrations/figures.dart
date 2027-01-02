import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'base.dart';

export 'coach.dart';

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
