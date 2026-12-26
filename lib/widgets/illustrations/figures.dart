import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'base.dart';

/// Who the figure represents.
enum FigureStyle { man, woman, kid }

/// What the coach wears on their head.
///
/// Hijab is not one thing and neither is men's dress — the research on modest
/// representation is explicit that a single preset is tokenism. These are the
/// variants that actually change the drawing; anything that would not look
/// different is not offered as a choice, because a choice that changes nothing
/// is worse than no choice at all.
enum CoachHeadwear {
  /// طرحة — a scarf framing the face (the app's original drawing).
  scarf,

  /// خمار — longer, falling past the shoulders.
  khimar,

  /// أميرة — a two-piece amira, rounder and closer to the head.
  amira,

  /// مكشوف — no head cover. Offered deliberately: forcing one is as
  /// disrespectful as refusing to offer any.
  bare,

  /// طاقية / كوفية — the cap the man figure already wore.
  kufi,

  /// شماغ — the red-and-white Gulf cloth, draped.
  shemagh,

  /// غترة — the plain white Gulf cloth.
  ghutra,

  /// عمامة — a turban.
  imama,

  /// شعر بس — hair, nothing on the head.
  hairOnly,
}

/// How the coach is dressed: headwear plus the colour of the garment.
class CoachDress {
  final CoachHeadwear head;
  final Color body;
  final Color bodyShade;
  final Color headColor;
  final Color headShade;
  const CoachDress({
    required this.head,
    required this.body,
    required this.bodyShade,
    required this.headColor,
    required this.headShade,
  });
}

const _cream = Color(0xFFE9D9C7);
const _creamShade = Color(0xFFD9C6B1);

/// The drawing for one of the look ids the user can pick in onboarding.
///
/// Kept here rather than in the logic layer so the painter stays free of any
/// dependency on the app's models. The ids are stable strings; renaming one
/// would silently reset somebody's chosen appearance.
CoachDress coachDressFor(String? id) {
  switch (id) {
    // ---- women ----
    case 'khimar':
      return const CoachDress(
          head: CoachHeadwear.khimar, body: Color(0xFF8E6F86), bodyShade: Color(0xFF745A6D), headColor: Color(0xFF6E5A72), headShade: Color(0xFF584760));
    case 'amira':
      return const CoachDress(
          head: CoachHeadwear.amira, body: Color(0xFFB08594), bodyShade: Color(0xFF93697A), headColor: Color(0xFFCFD9D2), headShade: Color(0xFFB3C0B7));
    case 'plain':
      return const CoachDress(
          head: CoachHeadwear.bare, body: Color(0xFFC98A98), bodyShade: Color(0xFFA96F7D), headColor: _cream, headShade: _creamShade);
    case 'abaya':
      return const CoachDress(
          head: CoachHeadwear.khimar, body: Color(0xFF3F3A46), bodyShade: Color(0xFF2E2A34), headColor: Color(0xFF4A4451), headShade: Color(0xFF37323D));
    case 'jalabiya':
      return const CoachDress(
          head: CoachHeadwear.scarf, body: Color(0xFF9DB4C2), bodyShade: Color(0xFF7F98A8), headColor: Color(0xFFE7E0D2), headShade: Color(0xFFD2C9B7));
    case 'jellabaF':
      return const CoachDress(
          head: CoachHeadwear.scarf, body: Color(0xFFD9A441), bodyShade: Color(0xFFB9873A), headColor: Color(0xFFEFE6D5), headShade: Color(0xFFD9CCB4));
    case 'qaftan':
      return const CoachDress(
          head: CoachHeadwear.amira, body: Color(0xFF2E7D6B), bodyShade: Color(0xFF226154), headColor: Color(0xFFE4D9C4), headShade: Color(0xFFCFC1A8));
    case 'blousa':
      return const CoachDress(
          head: CoachHeadwear.scarf, body: Color(0xFF6E86A8), bodyShade: Color(0xFF566C8B), headColor: Color(0xFFEDE3D3), headShade: Color(0xFFD6C9B4));
    case 'jebba':
      return const CoachDress(
          head: CoachHeadwear.scarf, body: Color(0xFFB4553F), bodyShade: Color(0xFF93432F), headColor: Color(0xFFF0E5D2), headShade: Color(0xFFDCCDB4));
    case 'libyanDress':
      return const CoachDress(
          head: CoachHeadwear.scarf, body: Color(0xFF4E7A5C), bodyShade: Color(0xFF3A5E46), headColor: Color(0xFFE9DCC6), headShade: Color(0xFFD3C2A8));
    case 'thob':
      return const CoachDress(
          head: CoachHeadwear.scarf, body: Color(0xFF3E5C86), bodyShade: Color(0xFF2E4666), headColor: Color(0xFFDFE6EC), headShade: Color(0xFFC3CED8));
    case 'shawl':
      return const CoachDress(
          head: CoachHeadwear.khimar, body: Color(0xFF9B7BA8), bodyShade: Color(0xFF7D6288), headColor: Color(0xFFB9A2C4), headShade: Color(0xFF9B83A8));
    // ---- men ----
    case 'plainM':
      return const CoachDress(
          head: CoachHeadwear.hairOnly, body: Color(0xFF7C8A99), bodyShade: Color(0xFF606E7C), headColor: _hair, headShade: _hair);
    case 'beard':
      return const CoachDress(
          head: CoachHeadwear.kufi, body: Color(0xFF8FA58A), bodyShade: Color(0xFF6E8569), headColor: Color(0xFFEDEAE1), headShade: Color(0xFFD8D2C4));
    case 'thobeShemagh':
      return const CoachDress(
          head: CoachHeadwear.shemagh, body: Color(0xFFF2EFE7), bodyShade: Color(0xFFD9D4C6), headColor: Color(0xFFC0483F), headShade: Color(0xFF8E332C));
    case 'thobeGhutra':
      return const CoachDress(
          head: CoachHeadwear.ghutra, body: Color(0xFFF4F1EA), bodyShade: Color(0xFFDDD8CC), headColor: Color(0xFFFAF8F3), headShade: Color(0xFFDED8CB));
    case 'galabiya':
      return const CoachDress(
          head: CoachHeadwear.kufi, body: Color(0xFFB9C4A8), bodyShade: Color(0xFF95A283), headColor: Color(0xFFEDEAE1), headShade: Color(0xFFD8D2C4));
    case 'jellabaM':
      return const CoachDress(
          head: CoachHeadwear.kufi, body: Color(0xFF5B7C8D), bodyShade: Color(0xFF45606E), headColor: Color(0xFFE4DED0), headShade: Color(0xFFCDC5B2));
    case 'gandora':
      return const CoachDress(
          head: CoachHeadwear.kufi, body: Color(0xFF7E8AA8), bodyShade: Color(0xFF626D89), headColor: Color(0xFFEDEAE1), headShade: Color(0xFFD8D2C4));
    case 'jebbaM':
      return const CoachDress(
          head: CoachHeadwear.kufi, body: Color(0xFFC9B79A), bodyShade: Color(0xFFA69378), headColor: Color(0xFFEFE7D6), headShade: Color(0xFFD8CCB4));
    case 'libyanM':
      return const CoachDress(
          head: CoachHeadwear.kufi, body: Color(0xFF6E8A72), bodyShade: Color(0xFF556D59), headColor: Color(0xFFE9E3D5), headShade: Color(0xFFD2CBB9));
    case 'shemagh':
      return const CoachDress(
          head: CoachHeadwear.shemagh, body: Color(0xFF6E7A8A), bodyShade: Color(0xFF565F6C), headColor: Color(0xFFC0483F), headShade: Color(0xFF8E332C));
    case 'imama':
      return const CoachDress(
          head: CoachHeadwear.imama, body: Color(0xFF4F5B6B), bodyShade: Color(0xFF3C4551), headColor: Color(0xFFE8E2D4), headShade: Color(0xFFCFC7B5));
    case 'scarf':
    default:
      return const CoachDress(
          head: CoachHeadwear.scarf, body: Color(0xFFC98A98), bodyShade: Color(0xFFA96F7D), headColor: _cream, headShade: _creamShade);
  }
}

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
}

IlloPainterFn coachPainter(FigureStyle style,
        [CoachMood mood = CoachMood.calm, CoachDress? dress]) =>
    (canvas, size, t, done, c) {
      final woman = style == FigureStyle.woman;
      final d = dress ?? coachDressFor(null);
      final sleeve = d.bodyShade;

      // body language per mood: hop, head tilt
      final (double bob, double tilt) = switch (mood) {
        CoachMood.calm => (wave(t) * 1.0, wave(t, 1, 0.25) * 0.03),
        CoachMood.wave => (wave(t, 2) * 0.8, 0.08 + wave(t, 2) * 0.03),
        CoachMood.happy => (-(wave(t, 2).abs()) * 2.2, wave(t, 2) * 0.12),
        CoachMood.cheer => (-(wave(t, 3).abs()) * 5.0, wave(t, 3) * 0.06),
        CoachMood.think => (wave(t) * 0.6, -0.16 + wave(t) * 0.02),
        CoachMood.care => (wave(t) * 0.8, 0.13),
      };

      // soft round backdrop
      canvas.drawCircle(const Offset(50, 52), 46, fillP(woman ? const Color(0xFFF1E3E1) : const Color(0xFFE3EBE2)));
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
        _coachWomanBody(canvas, d);
      } else {
        _coachManBody(canvas, d);
      }
      // head turns around the neck
      final pivot = Offset(50, woman ? 66 : 58);
      canvas.save();
      canvas.translate(pivot.dx, pivot.dy);
      canvas.rotate(tilt);
      canvas.translate(-pivot.dx, -pivot.dy);
      if (woman) {
        _coachWomanHead(canvas, d);
      } else {
        _coachManHead(canvas, d);
      }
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
        case CoachMood.calm:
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

void _heart(Canvas canvas, Offset c, double r, Color color) {
  final p = Path()
    ..moveTo(c.dx, c.dy + r * 0.9)
    ..cubicTo(c.dx - r * 1.6, c.dy - r * 0.2, c.dx - r * 0.7, c.dy - r * 1.3, c.dx, c.dy - r * 0.45)
    ..cubicTo(c.dx + r * 0.7, c.dy - r * 1.3, c.dx + r * 1.6, c.dy - r * 0.2, c.dx, c.dy + r * 0.9)
    ..close();
  canvas.drawPath(p, fillP(color));
}

void _coachManBody(Canvas canvas, CoachDress d) {
  // body: long tunic, slightly flared, in the colour of his garment
  canvas.drawPath(
      Path()
        ..moveTo(26, 100)
        ..quadraticBezierTo(25, 72, 33, 66)
        ..quadraticBezierTo(50, 60, 67, 66)
        ..quadraticBezierTo(75, 72, 74, 100)
        ..close(),
      fillP(d.body));
  canvas.drawRect(const Rect.fromLTWH(48.6, 64, 2.8, 36), fillP(d.bodyShade));
  // neck
  canvas.drawRect(const Rect.fromLTWH(45.5, 56, 9, 8), fillP(_skin));
  canvas.drawPath(
      Path()
        ..moveTo(44, 63)
        ..quadraticBezierTo(50, 68, 56, 63)
        ..lineTo(56, 65)
        ..quadraticBezierTo(50, 70, 44, 65)
        ..close(),
      fillP(d.bodyShade));
}

void _coachManHead(Canvas canvas, CoachDress d) {
  final hc = d.headColor;
  final hs = d.headShade;
  // head (no features), ears
  canvas.drawOval(Rect.fromCenter(center: const Offset(50, 42), width: 25, height: 29), fillP(_skin));
  canvas.drawOval(Rect.fromCenter(center: const Offset(37.6, 44), width: 4.5, height: 7), fillP(_skin));
  canvas.drawOval(Rect.fromCenter(center: const Offset(62.4, 44), width: 4.5, height: 7), fillP(_skin));

  // beard along the jaw, kept for every male look: the beard is not what is
  // being chosen here, the headwear is.
  if (d.head != CoachHeadwear.hairOnly) {
    canvas.drawPath(
        Path()
          ..moveTo(38.6, 46)
          ..quadraticBezierTo(39.5, 55.5, 50, 56.5)
          ..quadraticBezierTo(60.5, 55.5, 61.4, 46)
          ..quadraticBezierTo(58, 52.5, 50, 53.2)
          ..quadraticBezierTo(42, 52.5, 38.6, 46)
          ..close(),
        fillP(_hair.withValues(alpha: 0.92)));
  }

  // hair showing
  canvas.drawPath(
      Path()
        ..moveTo(37.6, 40)
        ..quadraticBezierTo(38, 31, 50, 30)
        ..quadraticBezierTo(62, 31, 62.4, 40)
        ..lineTo(60, 36)
        ..lineTo(40, 36)
        ..close(),
      fillP(_hair));

  switch (d.head) {
    case CoachHeadwear.hairOnly:
      canvas.drawPath(
          Path()
            ..moveTo(36, 42)
            ..quadraticBezierTo(35, 26, 50, 25)
            ..quadraticBezierTo(65, 26, 64, 42)
            ..quadraticBezierTo(60, 33, 50, 32.5)
            ..quadraticBezierTo(40, 33, 36, 42)
            ..close(),
          fillP(_hair));
    case CoachHeadwear.shemagh:
    case CoachHeadwear.ghutra:
      // the cloth: over the head and falling at both sides
      canvas.drawPath(
          Path()
            ..moveTo(34, 62)
            ..quadraticBezierTo(30, 38, 40, 26)
            ..quadraticBezierTo(50, 18, 60, 26)
            ..quadraticBezierTo(70, 38, 66, 62)
            ..lineTo(61, 60)
            ..quadraticBezierTo(64, 42, 60, 33)
            ..quadraticBezierTo(50, 28, 40, 33)
            ..quadraticBezierTo(36, 42, 39, 60)
            ..close(),
          fillP(hc));
      // the عقال, the black cord that holds it
      canvas.drawPath(
          Path()
            ..moveTo(37, 31)
            ..quadraticBezierTo(50, 26, 63, 31)
            ..lineTo(63, 34)
            ..quadraticBezierTo(50, 29, 37, 34)
            ..close(),
          fillP(const Color(0xFF3A3A3A)));
      if (d.head == CoachHeadwear.shemagh) {
        // the checks, as a few strokes rather than a pattern tile
        final stroke = Paint()
          ..color = hs
          ..strokeWidth = 1.6;
        for (var i = 0; i < 3; i++) {
          final y = 36.0 + i * 8;
          canvas.drawLine(Offset(33.5, y), Offset(38.5, y), stroke);
          canvas.drawLine(Offset(61.5, y), Offset(66.5, y), stroke);
        }
      }
    case CoachHeadwear.imama:
      canvas.drawPath(
          Path()
            ..moveTo(35, 34)
            ..quadraticBezierTo(37, 18, 50, 17)
            ..quadraticBezierTo(63, 18, 65, 34)
            ..quadraticBezierTo(50, 30, 35, 34)
            ..close(),
          fillP(hc));
      for (var i = 0; i < 2; i++) {
        final y = 22.0 + i * 5;
        canvas.drawPath(
            Path()
              ..moveTo(37, y)
              ..quadraticBezierTo(50, y - 3, 63, y)
              ..lineTo(63, y + 1.6)
              ..quadraticBezierTo(50, y - 1.4, 37, y + 1.6)
              ..close(),
            fillP(hs));
      }
    case CoachHeadwear.kufi:
    case CoachHeadwear.scarf:
    case CoachHeadwear.khimar:
    case CoachHeadwear.amira:
    case CoachHeadwear.bare:
      // The cap, which is what this figure always wore. The women's headwear
      // values can only reach here if a look id and a gender disagree, and a
      // plain cap is a better answer to that than a crash.
      canvas.drawPath(
          Path()
            ..moveTo(38, 33)
            ..quadraticBezierTo(39, 21, 50, 20.5)
            ..quadraticBezierTo(61, 21, 62, 33)
            ..quadraticBezierTo(50, 30.5, 38, 33)
            ..close(),
          fillP(hc));
      canvas.drawPath(
          Path()
            ..moveTo(38, 33)
            ..quadraticBezierTo(50, 30.5, 62, 33)
            ..lineTo(62, 34.6)
            ..quadraticBezierTo(50, 32, 38, 34.6)
            ..close(),
          fillP(hs));
  }
}

void _coachWomanBody(Canvas canvas, CoachDress d) {
  // long dress, in the colour of whatever she chose to wear
  canvas.drawPath(
      Path()
        ..moveTo(24, 100)
        ..quadraticBezierTo(26, 74, 34, 68)
        ..quadraticBezierTo(50, 62, 66, 68)
        ..quadraticBezierTo(74, 74, 76, 100)
        ..close(),
      fillP(d.body));
  // a fold, so the garment reads as cloth rather than a block of colour
  canvas.drawPath(
      Path()
        ..moveTo(50, 66)
        ..quadraticBezierTo(46, 80, 47, 100)
        ..lineTo(53, 100)
        ..quadraticBezierTo(54, 80, 50, 66)
        ..close(),
      fillP(d.bodyShade.withValues(alpha: 0.55)));
}

void _coachWomanHead(Canvas canvas, CoachDress d) {
  final hc = d.headColor;
  final hs = d.headShade;

  // With no cover, the hair is drawn and nothing goes over it. Some women do
  // not wear one, and a coach that only ever comes wearing one tells them they
  // were not thought about.
  if (d.head == CoachHeadwear.bare) {
    canvas.drawPath(
        Path()
          ..moveTo(31, 58)
          ..quadraticBezierTo(28, 34, 38, 25)
          ..quadraticBezierTo(50, 16, 62, 25)
          ..quadraticBezierTo(72, 34, 69, 58)
          ..quadraticBezierTo(66, 46, 62, 42)
          ..quadraticBezierTo(50, 38, 38, 42)
          ..quadraticBezierTo(34, 46, 31, 58)
          ..close(),
        fillP(_hair));
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 43), width: 22, height: 25), fillP(_skin));
    return;
  }

  if (d.head == CoachHeadwear.amira) {
    // Amira: a close cap, rounder to the head, with a short shoulder fall.
    canvas.drawPath(
        Path()
          ..moveTo(32, 62)
          ..quadraticBezierTo(28, 42, 36, 30)
          ..quadraticBezierTo(50, 20, 64, 30)
          ..quadraticBezierTo(72, 42, 68, 62)
          ..quadraticBezierTo(60, 70, 50, 72)
          ..quadraticBezierTo(40, 70, 32, 62)
          ..close(),
        fillP(hc));
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 43), width: 23, height: 26), fillP(_skin));
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 43), width: 23, height: 26),
        Paint()
          ..color = hs
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4);
    canvas.drawPath(
        Path()
          ..moveTo(37, 55)
          ..quadraticBezierTo(50, 65, 63, 55)
          ..quadraticBezierTo(50, 60, 37, 55)
          ..close(),
        fillP(hs));
    return;
  }

  // Scarf and khimar share a shape; the khimar simply falls further, which is
  // the actual difference between them.
  final khimar = d.head == CoachHeadwear.khimar;
  final fall = khimar ? 92.0 : 84.0;
  final shoulder = khimar ? 80.0 : 70.0;
  canvas.drawPath(
      Path()
        ..moveTo(29, shoulder)
        ..quadraticBezierTo(25, 48, 33, 33)
        ..quadraticBezierTo(41, 22, 50, 22)
        ..quadraticBezierTo(59, 22, 67, 33)
        ..quadraticBezierTo(75, 48, 71, shoulder)
        ..quadraticBezierTo(62, shoulder + 8, 50, fall)
        ..quadraticBezierTo(38, shoulder + 8, 29, shoulder)
        ..close(),
      fillP(hc));
  canvas.drawPath(
      Path()
        ..moveTo(37, 55)
        ..quadraticBezierTo(50, 66, 63, 55)
        ..quadraticBezierTo(50, 61, 37, 55)
        ..close(),
      fillP(hs));
  canvas.drawOval(Rect.fromCenter(center: const Offset(50, 43), width: 22, height: 25), fillP(_skin));
  canvas.drawOval(Rect.fromCenter(center: const Offset(50, 43), width: 22, height: 25),
      Paint()
        ..color = hs
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6);
}
