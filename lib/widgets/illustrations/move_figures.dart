import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/sport_moves.dart' show MoveFigure;
import 'base.dart';

/// How each move of the sport plans is done: a small person going from its
/// first position to its last and back, seen from the side. The joints between
/// are worked out, so an arm or a leg never changes its length.

const _skin = Color(0xFFE8B48C), _wood = Color(0xFFB98A5A), _iron = Color(0xFF6E7687), _water = Color(0xFF9FD3E3);
const _thigh = 17.5, _arm = 13.0, _floor = 91.0;

/// Where the body is. Facing right, on a floor at 91.
class _At {
  final Offset hip, neck, foot, foot2, hand, hand2;
  final Offset head; // from the neck
  final Offset knee, knee2, elbow; // which way they bend
  final double curve; // of the back, up
  const _At({
    this.hip = const Offset(50, 56),
    this.neck = const Offset(50, 30),
    this.foot = const Offset(54, 89),
    this.foot2 = const Offset(47, 89),
    this.hand = const Offset(54, 54),
    Offset? hand2,
    this.head = const Offset(1.5, -11.5),
    this.knee = const Offset(1, 0),
    Offset? knee2,
    this.elbow = const Offset(-1, 0.6),
    this.curve = 0,
  })  : hand2 = hand2 ?? hand,
        knee2 = knee2 ?? knee;

  static _At mix(_At a, _At b, double t) {
    Offset o(Offset x, Offset y) => Offset.lerp(x, y, t)!;
    return _At(
        hip: o(a.hip, b.hip), neck: o(a.neck, b.neck), foot: o(a.foot, b.foot), foot2: o(a.foot2, b.foot2), hand: o(a.hand, b.hand), hand2: o(a.hand2, b.hand2),
        head: o(a.head, b.head), knee: o(a.knee, b.knee), knee2: o(a.knee2, b.knee2), elbow: o(a.elbow, b.elbow), curve: a.curve + (b.curve - a.curve) * t);
  }
}

const _onFours = _At(hip: Offset(38, 67), neck: Offset(63, 66), foot: Offset(20, 89), foot2: Offset(22, 89), hand: Offset(64, 89), hand2: Offset(62, 89), head: Offset(10, -6), knee: Offset(0.4, 1));
const _seated = _At(hip: Offset(40, 68), neck: Offset(38, 42), foot: Offset(60, 89), foot2: Offset(57, 89), hand: Offset(48, 48));

(_At, _At) _between(MoveFigure f) => switch (f) {
      MoveFigure.squat => (
          const _At(hand: Offset(70, 40)),
          const _At(hip: Offset(37, 72), neck: Offset(50, 49), foot: Offset(52, 89), foot2: Offset(47, 89), hand: Offset(72, 50)),
        ),
      MoveFigure.lunge => (
          const _At(hand: Offset(55, 56)),
          const _At(hip: Offset(50, 69), neck: Offset(50, 43), foot: Offset(66, 89), foot2: Offset(26, 87), hand: Offset(56, 68), knee2: Offset(0.3, 1)),
        ),
      MoveFigure.hinge => (
          const _At(hand: Offset(56, 55)),
          const _At(hip: Offset(39, 58), neck: Offset(62, 46), hand: Offset(60, 71), head: Offset(9, -8), elbow: Offset(-1, 0)),
        ),
      MoveFigure.bridge => (
          const _At(hip: Offset(48, 86), neck: Offset(24, 86), foot: Offset(68, 89), foot2: Offset(65, 89), hand: Offset(46, 90), head: Offset(-11, -2), knee: Offset(0.2, -1), elbow: Offset(0, 1)),
          const _At(hip: Offset(48, 70), neck: Offset(26, 86), foot: Offset(68, 89), foot2: Offset(65, 89), hand: Offset(48, 90), head: Offset(-11, -2), knee: Offset(0.2, -1), elbow: Offset(0, 1)),
        ),
      MoveFigure.push => (
          const _At(hip: Offset(43, 72), neck: Offset(66, 63), foot: Offset(12, 87), foot2: Offset(14, 87), hand: Offset(68, 89), head: Offset(10, -5), elbow: Offset(-1, 0)),
          const _At(hip: Offset(43, 82), neck: Offset(67, 80), foot: Offset(12, 87), foot2: Offset(14, 87), hand: Offset(68, 89), head: Offset(11, -3), elbow: Offset(-1, -0.4)),
        ),
      MoveFigure.wallPush => (
          const _At(hip: Offset(45, 58), neck: Offset(57, 35), foot: Offset(34, 89), foot2: Offset(30, 89), hand: Offset(82, 37), elbow: Offset(0, 1)),
          const _At(hip: Offset(51, 61), neck: Offset(68, 41), foot: Offset(34, 89), foot2: Offset(30, 89), hand: Offset(82, 41), elbow: Offset(-0.4, 1)),
        ),
      MoveFigure.press => (_seated, const _At(hip: Offset(40, 68), neck: Offset(38, 42), foot: Offset(60, 89), foot2: Offset(57, 89), hand: Offset(63, 44), elbow: Offset(0, 1))),
      MoveFigure.pressOut => (const _At(hand: Offset(58, 41)), const _At(hand: Offset(75, 40), elbow: Offset(0, 1))),
      MoveFigure.overhead => (
          const _At(hip: Offset(40, 68), neck: Offset(38, 42), foot: Offset(60, 89), foot2: Offset(57, 89), hand: Offset(51, 36), elbow: Offset(0.4, 1)),
          const _At(hip: Offset(40, 68), neck: Offset(38, 42), foot: Offset(60, 89), foot2: Offset(57, 89), hand: Offset(47, 18), elbow: Offset(1, 0)),
        ),
      MoveFigure.pull => (
          const _At(hip: Offset(40, 68), neck: Offset(38, 42), foot: Offset(60, 89), foot2: Offset(57, 89), hand: Offset(50, 19), elbow: Offset(1, 0)),
          const _At(hip: Offset(40, 68), neck: Offset(37, 42), foot: Offset(60, 89), foot2: Offset(57, 89), hand: Offset(51, 41), elbow: Offset(0, 1)),
        ),
      MoveFigure.row => (
          const _At(hip: Offset(32, 78), neck: Offset(34, 52), foot: Offset(64, 80), foot2: Offset(64, 82), hand: Offset(59, 58), knee: Offset(0, -1), elbow: Offset(0, 1)),
          const _At(hip: Offset(32, 78), neck: Offset(31, 52), foot: Offset(64, 80), foot2: Offset(64, 82), hand: Offset(43, 64), knee: Offset(0, -1), elbow: Offset(-1, 0.4)),
        ),
      MoveFigure.raise => (const _At(hand: Offset(53, 55)), const _At(hand: Offset(74, 33), hand2: Offset(26, 33), elbow: Offset(0, 1))),
      MoveFigure.plank => (
          const _At(hip: Offset(43, 74), neck: Offset(67, 71), foot: Offset(11, 87), foot2: Offset(13, 87), hand: Offset(80, 89), head: Offset(11, -4), elbow: Offset(-0.6, 1)),
          const _At(hip: Offset(43, 75.5), neck: Offset(67, 71.6), foot: Offset(11, 87), foot2: Offset(13, 87), hand: Offset(80, 89), head: Offset(11, -4), elbow: Offset(-0.6, 1)),
        ),
      MoveFigure.deadBug => (
          const _At(hip: Offset(52, 85), neck: Offset(27, 85), foot: Offset(70, 66), foot2: Offset(68, 68), hand: Offset(30, 60), head: Offset(-11, -2), knee: Offset(0, -1), elbow: Offset(-1, 0)),
          const _At(hip: Offset(52, 85), neck: Offset(27, 85), foot: Offset(86, 79), foot2: Offset(68, 68), hand: Offset(30, 60), hand2: Offset(5, 70), head: Offset(-11, -2), knee: Offset(0, -1), elbow: Offset(-1, 0)),
        ),
      MoveFigure.birdDog => (
          _onFours,
          const _At(hip: Offset(38, 67), neck: Offset(63, 66), foot: Offset(20, 89), foot2: Offset(4, 62), hand: Offset(64, 89), hand2: Offset(88, 60), head: Offset(10, -5), knee: Offset(0.4, 1)),
        ),
      MoveFigure.legs => (
          const _At(hip: Offset(38, 76), neck: Offset(22, 56), foot: Offset(60, 68), foot2: Offset(60, 72), hand: Offset(36, 72), head: Offset(-3, -11), knee: Offset(0.2, -1)),
          const _At(hip: Offset(38, 76), neck: Offset(22, 56), foot: Offset(69, 62), foot2: Offset(69, 66), hand: Offset(36, 72), head: Offset(-3, -11), knee: Offset(0.2, -1)),
        ),
      MoveFigure.catCamel => (
          const _At(hip: Offset(38, 67), neck: Offset(63, 67), foot: Offset(20, 89), foot2: Offset(22, 89), hand: Offset(64, 89), hand2: Offset(62, 89), head: Offset(9, -9), knee: Offset(0.4, 1), curve: -9),
          const _At(hip: Offset(38, 67), neck: Offset(62, 67), foot: Offset(20, 89), foot2: Offset(22, 89), hand: Offset(64, 89), hand2: Offset(62, 89), head: Offset(10, 4), knee: Offset(0.4, 1), curve: 12),
        ),
      MoveFigure.foldForward => (
          const _At(hip: Offset(28, 85), neck: Offset(30, 59), foot: Offset(62, 88), foot2: Offset(60, 89), hand: Offset(48, 72), knee: Offset(0, -1)),
          const _At(hip: Offset(28, 85), neck: Offset(47, 68), foot: Offset(62, 88), foot2: Offset(60, 89), hand: Offset(62, 82), head: Offset(9, -7), knee: Offset(0, -1)),
        ),
      MoveFigure.quad => (
          const _At(foot2: Offset(40, 84), hand: Offset(74, 40), hand2: Offset(44, 62)),
          const _At(foot2: Offset(35, 63), hand: Offset(74, 40), hand2: Offset(36, 61), knee2: Offset(0.6, 1), elbow: Offset(-1, 0.4)),
        ),
      MoveFigure.chest => (
          const _At(hand: Offset(38, 22), hand2: Offset(52, 55), elbow: Offset(-1, 0)),
          const _At(hip: Offset(54, 56), neck: Offset(56, 30), foot: Offset(64, 89), hand: Offset(38, 21), hand2: Offset(58, 55), elbow: Offset(-1, 0.2)),
        ),
      MoveFigure.hips => (
          const _At(hip: Offset(38, 67), neck: Offset(37, 41), foot: Offset(55, 89), foot2: Offset(58, 69), hand: Offset(54, 62), knee2: Offset(-0.2, 1)),
          const _At(hip: Offset(38, 67), neck: Offset(45, 42), foot: Offset(55, 89), foot2: Offset(58, 69), hand: Offset(59, 64), head: Offset(5, -10), knee2: Offset(-0.2, 1)),
        ),
      MoveFigure.child => (
          const _At(hip: Offset(28, 77), neck: Offset(51, 80), foot: Offset(20, 89), foot2: Offset(22, 89), hand: Offset(75, 89), head: Offset(9, 1), knee: Offset(1, 0.4), elbow: Offset(0, 1), curve: 5),
          const _At(hip: Offset(26, 79), neck: Offset(50, 82), foot: Offset(20, 89), foot2: Offset(22, 89), hand: Offset(75, 89), head: Offset(9, 1), knee: Offset(1, 0.4), elbow: Offset(0, 1), curve: 7),
        ),
      _ => (const _At(), const _At()),
    };

/// One stride of [reach], at [t] of the loop.
_At _stride(double t, double reach, double lift, {double lean = 0, double swing = 13, double rise = 0}) {
  final a = t * 2 * math.pi;
  Offset foot(double a) => Offset(50 + math.cos(a) * reach, 89 - math.max(0.0, -math.sin(a)) * lift - math.cos(a) * rise);
  Offset hand(double a) => Offset(52 + lean + math.cos(a) * swing, 50 - math.cos(a).abs() * (lift > 8 ? 8 : 2) - (lift > 8 ? 4 : 0));
  final bob = math.sin(a * 2).abs() * (lift > 8 ? 2.4 : 1);
  return _At(hip: Offset(50, 57.5 - bob), neck: Offset(50 + lean, 31.5 - bob), foot: foot(a), foot2: foot(a + math.pi), hand: hand(a + math.pi), hand2: hand(a));
}

_At _pose(MoveFigure f, double t) {
  switch (f) {
    case MoveFigure.walk:
      return _stride(t * 2 % 1, 11, 6);
    case MoveFigure.run:
      return _stride(t * 3 % 1, 16, 17, lean: 5, swing: 14);
    case MoveFigure.climb:
      return _stride(t * 2 % 1, 11, 9, lean: 3, rise: 4);
    case MoveFigure.circles:
      final a = t * 4 * math.pi;
      return _At(hand: const Offset(50, 41) + Offset(math.cos(a) * 11, math.sin(a) * 11), hand2: const Offset(50, 41) + Offset(math.cos(a + 0.3) * 11, math.sin(a + 0.3) * 11), elbow: Offset(math.cos(a), math.sin(a)));
    case MoveFigure.swim:
      final a = t * 4 * math.pi, k = math.sin(a * 3) * 3.5;
      Offset stroke(double a) => const Offset(64, 58) + Offset(math.cos(a) * 23, math.sin(a) * 14);
      return _At(hip: const Offset(40, 61), neck: const Offset(65, 58), foot: Offset(6, 62 + k), foot2: Offset(7, 62 - k), hand: stroke(a), hand2: stroke(a + math.pi), head: const Offset(11, -3), knee: const Offset(0, 1), elbow: const Offset(0, -1));
    default:
      final (from, to) = _between(f);
      // down in a breath, held a little, and back
      final s = t < 0.4 ? t / 0.4 : (t < 0.55 ? 1.0 : (t < 0.92 ? 1 - (t - 0.55) / 0.37 : 0.0));
      return _At.mix(from, to, Curves.easeInOut.transform(s.clamp(0.0, 1.0)));
  }
}

/// The joint between [a] and [b] when both parts are [part] long, on the side
/// that looks towards [way].
Offset _joint(Offset a, Offset b, double part, Offset way) {
  final d = b - a, l = d.distance;
  if (l < 0.01) return a + way * part;
  final mid = a + d / 2, h = math.sqrt(math.max(0.0, part * part - l * l / 4)), n = Offset(-d.dy, d.dx) / l;
  final side = n.dx * way.dx + n.dy * way.dy >= 0 ? 1 : -1;
  return mid + n * h * side.toDouble();
}

void _props(Canvas canvas, MoveFigure f, _At p, IlloColors c, {required bool behind}) {
  final ink = strokeP(c.ink, 2), wood = strokeP(_wood, 3.4), iron = strokeP(_iron, 2.6);
  void seat(double x, double y, {bool back = true}) {
    canvas.drawLine(Offset(x - 11, y), Offset(x + 9, y), wood);
    canvas.drawLine(Offset(x - 9, y), Offset(x - 10, _floor), wood);
    canvas.drawLine(Offset(x + 7, y), Offset(x + 8, _floor), wood);
    if (back) canvas.drawLine(Offset(x - 11, y), Offset(x - 13, y - 24), wood);
  }

  void weight(Offset at) {
    canvas.drawLine(at - const Offset(6, 0), at + const Offset(6, 0), iron);
    for (final x in const [-6.0, 6.0]) {
      canvas.drawLine(at + Offset(x, -4), at + Offset(x, 4), strokeP(_iron, 4));
    }
  }

  if (behind) {
    if (f == MoveFigure.swim) return;
    if (f == MoveFigure.climb) {
      canvas.drawLine(const Offset(18, 97), const Offset(84, 81), strokeP(c.accent, 2.6));
    } else {
      canvas.drawLine(const Offset(5, _floor + 1.5), const Offset(95, _floor + 1.5), strokeP(c.accent, 2.6));
    }
    switch (f) {
      case MoveFigure.squat:
        seat(26, 77);
      case MoveFigure.press || MoveFigure.overhead || MoveFigure.hips || MoveFigure.pull:
        seat(38, 74, back: f != MoveFigure.pull);
      case MoveFigure.wallPush || MoveFigure.quad:
        final x = f == MoveFigure.quad ? 77.0 : 85.0;
        canvas.drawLine(Offset(x, 10), Offset(x, _floor), strokeP(_wood, 4));
      case MoveFigure.chest:
        canvas.drawLine(const Offset(36, 8), const Offset(36, _floor), strokeP(_wood, 4));
      case MoveFigure.row:
        canvas.drawLine(const Offset(22, 84), const Offset(46, 84), wood);
        canvas.drawLine(const Offset(68, 70), const Offset(68, _floor), wood);
        canvas.drawLine(p.hand, const Offset(92, 60), strokeP(_iron, 1.6));
      case MoveFigure.pressOut:
        canvas.drawLine(p.hand, const Offset(98, 40), strokeP(_iron, 1.6));
      case MoveFigure.legs:
        canvas.drawLine(const Offset(12, 44), const Offset(32, 82), wood);
        canvas.drawLine(const Offset(28, 82), const Offset(48, 82), wood);
        canvas.drawLine(p.foot + const Offset(2, -9), p.foot + const Offset(6, 12), strokeP(_iron, 4));
      default:
        break;
    }
    return;
  }
  switch (f) {
    case MoveFigure.hinge || MoveFigure.overhead:
      weight(p.hand);
    case MoveFigure.press:
      canvas.drawLine(p.hand + const Offset(1, -7), p.hand + const Offset(1, 7), strokeP(_iron, 4));
    case MoveFigure.pull:
      canvas.drawLine(p.hand - const Offset(11, 0), p.hand + const Offset(11, 0), strokeP(_iron, 3.4));
      canvas.drawLine(p.hand, Offset(p.hand.dx, 2), strokeP(_iron, 1.6));
    case MoveFigure.raise:
      weight(p.hand);
      weight(p.hand2);
    case MoveFigure.swim:
      canvas.drawRect(const Rect.fromLTRB(2, 64, 98, 92), fillP(_water.withValues(alpha: 0.55)));
      for (final (i, y) in const [64.0, 76.0].indexed) {
        final wave = Path()..moveTo(4 + i * 10.0, y);
        for (var x = 0; x < (i == 0 ? 6 : 4); x++) {
          wave.relativeQuadraticBezierTo(7.5, x.isEven ? -5 : 5, 15, 0);
        }
        canvas.drawPath(wave, strokeP(const Color(0xFF4E9DB8), 2));
      }
    default:
      break;
  }
  if (f == MoveFigure.wallPush) canvas.drawLine(p.hand + const Offset(1.5, -4), p.hand + const Offset(1.5, 4), ink);
}

/// The move [f], done by a man or a woman in loose sports clothes.
IlloPainterFn movePainter(MoveFigure f, {required bool her}) => (canvas, size, t, done, c) {
      final p = _pose(f, t);
      final top = her ? const Color(0xFFB98AC9) : c.accent, under = her ? const Color(0xFF6E5A8A) : const Color(0xFF55617A);
      void limb(Offset a, Offset j, Offset b, Color upper, Color lower, double w) {
        final path = Path()
          ..moveTo(a.dx, a.dy)
          ..lineTo(j.dx, j.dy)
          ..lineTo(b.dx, b.dy);
        canvas.drawPath(path, strokeP(c.ink, w + 2.6));
        canvas.drawLine(a, j, strokeP(upper, w));
        canvas.drawLine(j, b, strokeP(lower, w));
      }

      void leg(Offset foot, Offset way) {
        final reach = foot - p.hip, l = reach.distance, to = l > _thigh * 2 - 0.4 ? p.hip + reach / l * (_thigh * 2 - 0.4) : foot;
        final knee = _joint(p.hip, to, _thigh, way);
        limb(p.hip, knee, to, her ? top : under, under, her ? 7.6 : 6.4); // hers under a long shirt
        final along = to - knee, toe = f == MoveFigure.swim ? along / along.distance : Offset(along.dy.abs() / along.distance, along.dy < 0 ? -0.6 : 0.1);
        canvas.drawLine(to, to + toe * 5.5, strokeP(c.ink, 5));
      }

      void arm(Offset hand) {
        final reach = hand - p.neck, l = reach.distance, to = l > _arm * 2 - 0.3 ? p.neck + reach / l * (_arm * 2 - 0.3) : hand;
        final elbow = _joint(p.neck, to, _arm, p.elbow);
        limb(p.neck, elbow, to, top, her ? top : _skin, 4.8);
        canvas.drawCircle(to, 2.9, fillP(_skin));
        canvas.drawCircle(to, 2.9, strokeP(c.ink, 1.4));
      }

      canvas.drawCircle(const Offset(50, 50), 46, fillP(Color.lerp(c.accent, c.paper, 0.84)!));
      _props(canvas, f, p, c, behind: true);
      arm(p.hand2);
      leg(p.foot2, p.knee2);
      leg(p.foot, p.knee);
      // the body, in a loose shirt
      final mid = (p.hip + p.neck) / 2 - Offset(0, p.curve * 1.6), body = Path()
        ..moveTo(p.neck.dx, p.neck.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, p.hip.dx, p.hip.dy);
      canvas.drawPath(body, strokeP(c.ink, her ? 16 : 14.4));
      canvas.drawPath(body, strokeP(top, her ? 13 : 11.6));
      final head = p.neck + p.head;
      canvas.drawLine(p.neck, head, strokeP(her ? top : _skin, 6));
      if (her) {
        // the scarf, to the shoulders
        canvas.drawLine(p.neck, head, strokeP(c.ink, 14));
        canvas.drawLine(p.neck, head, strokeP(const Color(0xFFD9A6C2), 11.4));
        canvas.drawCircle(head, 9.6, fillP(const Color(0xFFD9A6C2)));
        final face = head + (f == MoveFigure.bridge || f == MoveFigure.deadBug ? const Offset(-1, -3.4) : (f == MoveFigure.child ? const Offset(1, 3.4) : const Offset(3.4, 0.6)));
        canvas.drawCircle(face, 5.8, fillP(_skin));
        canvas.drawCircle(head, 9.6, strokeP(c.ink, 1.8));
      } else {
        canvas.drawCircle(head, 9, fillP(_skin));
        canvas.drawCircle(head, 9, strokeP(c.ink, 1.8));
        final up = p.head / p.head.distance, back = Offset(up.dy, -up.dx) * (up.dx < -0.5 ? -1 : 1);
        final a = math.atan2((up + back * 0.6).dy, (up + back * 0.6).dx);
        canvas.drawPath(Path()..addArc(Rect.fromCircle(center: head, radius: 9), a - 1.35, 2.7), fillP(const Color(0xFF4A342A)));
      }
      arm(p.hand);
      _props(canvas, f, p, c, behind: false);
      doneSparkles(canvas, done, c.accent);
    };

/// How hard it was: at ease, working, or close to the limit.
void effortFace(Canvas canvas, Offset at, double r, int effort, Color ink, Color fill) {
  canvas.drawCircle(at, r, fillP(fill));
  canvas.drawCircle(at, r, strokeP(ink, 1.8));
  final e = r * 0.36, pen = strokeP(ink, 1.8);
  for (final x in [-e, e]) {
    if (effort == 1) {
      canvas.drawArc(Rect.fromCenter(center: at + Offset(x, -r * 0.12), width: r * 0.42, height: r * 0.34), 0, math.pi, false, pen);
    } else {
      canvas.drawCircle(at + Offset(x, -r * 0.14), r * 0.09, fillP(ink));
      if (effort == 3) canvas.drawLine(at + Offset(x * 1.6, -r * 0.5), at + Offset(x * 0.5, -r * 0.34), pen);
    }
  }
  final y = at.dy + r * (effort == 3 ? 0.42 : 0.24);
  canvas.drawPath(
      Path()
        ..moveTo(at.dx - e, y)
        ..quadraticBezierTo(at.dx, y + r * (effort == 3 ? 0.02 : 0.36), at.dx + e, y),
      pen);
  if (effort > 1) {
    final d = at + Offset(r * 0.86, -r * 0.55);
    canvas.drawPath(
        Path()
          ..moveTo(d.dx, d.dy - r * 0.3)
          ..quadraticBezierTo(d.dx + r * 0.26, d.dy + r * 0.1, d.dx, d.dy + r * 0.16)
          ..quadraticBezierTo(d.dx - r * 0.26, d.dy + r * 0.1, d.dx, d.dy - r * 0.3),
        fillP(const Color(0xFF6FB6D9)));
  }
}
