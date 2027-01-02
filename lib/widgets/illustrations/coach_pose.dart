import 'dart:math' as math;

import 'package:flutter/material.dart';

/// How the coach's body stands at one instant, and how it moves. Each pose is
/// one loop of [coachLoop], from 0 to 1, that starts and ends at rest.
const coachLoop = Duration(milliseconds: 7000);

double _lerp(double a, double b, double x) => a + (b - a) * x;
Offset _mix(Offset a, Offset b, double x) => Offset.lerp(a, b, x)!;

/// 0 to 1 between [a] and [b], slow at both ends.
double _ease(double t, double a, double b) {
  final x = ((t - a) / (b - a)).clamp(0.0, 1.0);
  return x * x * x * (x * (x * 6 - 15) + 10);
}

/// Up between [a] and [b], held, and down between [c] and [d].
double _hold(double t, double a, double b, double c, double d) => _ease(t, a, b) - _ease(t, c, d);

double _sin(double t, int cycles, [double phase = 0]) => math.sin((t * cycles + phase) * 2 * math.pi);

enum Hand { rest, open, grip, point, thumb }

enum Held {
  nothing,
  glass,
  water,
  phone,
  lantern,
  watch,
  gift(behind: true),
  flower,
  dates(behind: true),
  can,
  broom,
  call,
  money,
  brush,
  drum,
  iftar,
  kahk(behind: true),
  envelope,
  clover,
  balloons,
  cat,
  rug(behind: true),
  jug,
  book(behind: true),
  notebook(behind: true),
  key(behind: true),

  /// The notebook on a low wooden table in front of it.
  lapDesk(behind: true),

  /// A small weight in each hand.
  dumbbells,

  /// A laptop on the knees, its lid towards whoever looks.
  laptop,

  /// A lantern hanging from the right fist, its flame as high as [CoachPose.light].
  carried(behind: true);

  final bool behind; // the hands close over it
  const Held({this.behind = false});
}

class CoachPose {
  double lean = 0; // the chest over the hips, radians
  double breath = 0; // 0 to 1
  double hop = 0; // off the ground
  double turn = 0; // head: -1 to its right, 1 to its left
  double tilt = 0; // head, radians
  double nod = 0; // head: positive looks down
  Offset left = const Offset(44.5, 87), right = const Offset(56, 86.4); // wrists, as seen
  Offset? leftElbow, rightElbow; // when the joint doesn't follow by itself
  double leftHand = 0.22, rightHand = math.pi - 0.22; // where the fingers point
  Hand leftShape = Hand.rest, rightShape = Hand.rest;
  bool rightOver = true;
  Held held = Held.nothing;
  double full = 1; // the glass
  double act = 0; // what the held thing does: tipping, or how far the pen got
  double light = 1; // the carried lantern's flame

  // Only seen when the whole coach is drawn.
  bool sits = false; // cross-legged on the floor
  bool chair = false; // on a chair, the feet down on the floor
  Offset leftFoot = Offset.zero, rightFoot = Offset.zero; // moved from where they stand; up is negative
  SideStance? side; // seen from the side, on its rug, instead of all of the above
  double slope = 0; // the floor falls to the right by this, as in the room, where there's a rug already

  /// Weight on both feet in turn, [by] units off the ground, [step] from -1 to 1.
  void tread(double step, double by, [double apart = 0]) {
    leftFoot = Offset(-apart, -math.max(0.0, step) * by);
    rightFoot = Offset(apart, -math.max(0.0, -step) * by);
  }
}

/// The body from its side, facing left on a floor at 150, by its joints.
class SideStance {
  final Offset ankle, knee, hip, shoulder, head, elbow, wrist;
  final double face; // how far the head bows, radians
  final double foot, hand; // where the toes and the fingers point
  const SideStance({required this.ankle, required this.knee, required this.hip, required this.shoulder, required this.head, required this.elbow, required this.wrist, required this.face, required this.foot, required this.hand});

  static const stand = SideStance(ankle: Offset(68, 145), knee: Offset(67, 126), hip: Offset(68, 104), shoulder: Offset(66, 67), head: Offset(63, 38), elbow: Offset(75, 86), wrist: Offset(62.5, 80), face: 0.22, foot: math.pi, hand: math.pi + 0.16);
  static const raise = SideStance(ankle: Offset(68, 145), knee: Offset(67, 126), hip: Offset(68, 104), shoulder: Offset(66, 67), head: Offset(64, 37.4), elbow: Offset(58, 85), wrist: Offset(57, 62), face: 0.1, foot: math.pi, hand: math.pi * 1.5);
  static const bow = SideStance(ankle: Offset(68, 145), knee: Offset(68, 126), hip: Offset(75, 104), shoulder: Offset(40, 99), head: Offset(12, 98), elbow: Offset(50, 115), wrist: Offset(62, 122), face: 1.42, foot: math.pi, hand: 1.9);
  static const kneel = SideStance(ankle: Offset(76, 142), knee: Offset(50, 142), hip: Offset(56, 118), shoulder: Offset(47, 82), head: Offset(41, 54), elbow: Offset(50, 104), wrist: Offset(43, 121), face: 0.45, foot: 1.9, hand: 1.9);
  static const prostrate = SideStance(ankle: Offset(76, 142), knee: Offset(54, 142), hip: Offset(64, 117), shoulder: Offset(33, 124), head: Offset(9.5, 133.5), elbow: Offset(38, 139), wrist: Offset(22, 147), face: 1.8, foot: 1.7, hand: math.pi);
  static const sit = SideStance(ankle: Offset(79, 144), knee: Offset(45, 142), hip: Offset(69, 131), shoulder: Offset(63, 95), head: Offset(59, 66), elbow: Offset(66, 116), wrist: Offset(52, 128), face: 0.3, foot: 1.2, hand: math.pi - 0.2);

  /// On a floor that falls to the right by [slope]: only the places move, so
  /// the body keeps its shape.
  SideStance on(double slope) {
    Offset at(Offset o, [double down = 0]) => o + Offset(0, (o.dx - 56) * slope + down * slope);
    // a bowing back still looks level
    final bow = (1 - (face - 1.42).abs() / 1.42).clamp(0.0, 1.0) * ((117 - hip.dy) / 13).clamp(0.0, 1.0);
    return SideStance(
        ankle: at(ankle),
        knee: at(knee),
        hip: at(hip),
        shoulder: at(shoulder, bow * 17),
        head: at(head, bow * 34),
        elbow: at(elbow, bow * 6),
        wrist: at(wrist),
        face: face - slope * 0.6 * (face / 1.8).clamp(0, 1),
        foot: foot,
        hand: hand);
  }

  SideStance to(SideStance b, double x) => SideStance(
      ankle: _mix(ankle, b.ankle, x),
      knee: _mix(knee, b.knee, x),
      hip: _mix(hip, b.hip, x),
      shoulder: _mix(shoulder, b.shoulder, x),
      head: _mix(head, b.head, x),
      elbow: _mix(elbow, b.elbow, x),
      wrist: _mix(wrist, b.wrist, x),
      face: _lerp(face, b.face, x),
      foot: _lerp(foot, b.foot, x),
      hand: _lerp(hand, b.hand, x));
}

/// Where the elbow falls, for a shoulder and a wrist. [out] picks the side.
Offset elbowFor(Offset s, Offset w, double out) {
  const upper = 22.5, fore = 21.5;
  final d = w - s;
  final len = d.distance.clamp(upper - fore + 0.5, upper + fore - 0.05);
  final a = math.acos(((upper * upper + len * len - fore * fore) / (2 * upper * len)).clamp(-1.0, 1.0));
  return s + Offset.fromDirection(d.direction + a * out, upper);
}

/// The quiet movement under every pose: breathing, a slow shift of weight,
/// and small turns of the head that never line up.
CoachPose _alive(double t) => CoachPose()
  ..breath = 0.5 - 0.5 * math.cos(t * 2 * 2 * math.pi)
  ..lean = _sin(t, 1) * 0.014
  ..turn = _sin(t, 1, 0.15) * 0.3 + _sin(t, 2, 0.4) * 0.1
  ..tilt = _sin(t, 1, 0.3) * 0.03 + _sin(t, 3, 0.1) * 0.008
  ..nod = _sin(t, 2, 0.2) * 0.3;

/// Hands folded, looking around, with a small nod of hello.
CoachPose poseCalm(double t) {
  final p = _alive(t);
  p.nod += _hold(t, 0.56, 0.61, 0.62, 0.68) * 1.6;
  return p;
}

/// Raises a hand, waves from the elbow with the wrist trailing, and lets it
/// down again.
CoachPose poseWave(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.06, 0.2, 0.62, 0.78);
  final gather = _hold(t, 0.02, 0.06, 0.08, 0.14); // dips before it goes up
  final on = _hold(t, 0.18, 0.24, 0.52, 0.62);
  final swing = math.sin((t - 0.2) * 2 * math.pi * 7) * on;
  final trail = math.sin((t - 0.218) * 2 * math.pi * 7) * on;
  final elbow = Offset(_lerp(78.5, 80, up), _lerp(84.5, 80, up));
  final raised = elbow + Offset.fromDirection(-math.pi / 2 + 0.16 + swing * 0.2, 21);
  p
    ..rightElbow = elbow
    ..right = _mix(const Offset(56, 86.4), raised, up) + Offset(math.sin(up * math.pi) * 9, gather * 1.6)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 + 0.05, up) + trail * 0.32
    ..rightShape = up > 0.45 ? Hand.open : Hand.rest
    ..left = _mix(p.left, const Offset(43, 89.6), up)
    ..turn = _lerp(p.turn, 0.25, up)
    ..tilt = p.tilt + up * 0.11 + swing * 0.022
    ..hop = _sin(t, 7).abs() * on * 0.9
    ..nod = p.nod + gather * 1.4
    ..lean = p.lean - up * 0.022;
  return p;
}

/// Lifts the glass, sips with the head back a little, and enjoys it.
CoachPose poseTea(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.18, 0.36, 0.58, 0.74);
  final sip = _hold(t, 0.36, 0.42, 0.52, 0.58);
  final after = _hold(t, 0.6, 0.7, 0.8, 0.94);
  return p
    ..sits = true
    ..held = Held.glass
    ..act = sip
    ..rightElbow = Offset(_lerp(79, 77, up), _lerp(84.5, 78, up))
    ..right = _mix(const Offset(63, 81), const Offset(56.8, 53.4), up) + Offset(math.sin(up * math.pi) * 3, 0)
    ..rightHand = _lerp(math.pi + 0.3, math.pi + 0.78, up)
    ..rightShape = Hand.grip
    ..left = const Offset(43, 89)
    ..nod = p.nod * (1 - up) + up * 0.8 - sip * 2.2 + after * 0.8
    ..turn = _lerp(p.turn, 0.2, up)
    ..tilt = p.tilt * (1 - up) + after * 0.07
    ..breath = _lerp(p.breath, 1, _hold(t, 0.6, 0.68, 0.72, 0.84));
}

/// Pleased: a hand to the chest and a warm bow of the head.
CoachPose poseHappy(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.08, 0.24, 0.74, 0.9);
  final bow = _hold(t, 0.26, 0.38, 0.5, 0.62);
  return p
    ..right = _mix(p.right, const Offset(58.6, 71.6), up)
    ..rightElbow = Offset(_lerp(78.5, 78, up), _lerp(84.5, 82.6, up))
    ..rightHand = _lerp(math.pi - 0.22, math.pi + 0.34, up)
    ..left = _mix(p.left, const Offset(43, 89.6), up)
    ..nod = p.nod + bow * 3
    ..tilt = p.tilt + up * 0.1
    ..lean = p.lean + bow * 0.024;
}

/// A hand on the heart, held: "I'm with you".
CoachPose poseCare(double t) {
  final p = _alive(t);
  final pat = _sin(t, 5).abs() * _hold(t, 0.3, 0.36, 0.6, 0.66);
  return p
    ..right = Offset(58.6 + pat * 0.6, 71.6 + pat * 0.8)
    ..rightElbow = const Offset(78, 82.6)
    ..rightHand = math.pi + 0.34
    ..left = const Offset(43, 89.6)
    ..tilt = 0.15 + p.tilt * 0.6
    ..nod = 0.8 + p.nod;
}

/// One rak'ah on the rug, unhurried: meant for a loop of [prayLoop].
CoachPose posePray(double t) {
  const steps = [
    (0.0, 0.05, SideStance.raise),
    (0.07, 0.11, SideStance.stand),
    (0.3, 0.35, SideStance.bow),
    (0.44, 0.48, SideStance.stand),
    (0.52, 0.56, SideStance.kneel),
    (0.555, 0.6, SideStance.prostrate),
    (0.7, 0.74, SideStance.sit),
    (0.79, 0.83, SideStance.prostrate),
    (0.92, 0.955, SideStance.kneel),
    (0.95, 1.0, SideStance.stand),
  ];
  var at = SideStance.stand;
  for (final (from, to, stance) in steps) {
    if (t > from) at = at.to(stance, _ease(t, from, to));
  }
  return CoachPose()
    ..breath = 0.5 - 0.5 * math.cos(t * 6 * 2 * math.pi)
    ..nod = 1.6
    ..left = const Offset(45.5, 80)
    ..right = const Offset(55, 78.6)
    ..side = at;
}

const prayLoop = Duration(seconds: 26);

/// Opens its arms wide, brings both hands to the heart, and rocks gently.
CoachPose poseHug(double t) {
  final p = _alive(t);
  final open = _hold(t, 0.03, 0.15, 0.24, 0.38), hug = _hold(t, 0.24, 0.38, 0.8, 0.94);
  final rock = _sin(t, 3) * _hold(t, 0.36, 0.44, 0.72, 0.82);
  Offset wrist(Offset rest, double side) =>
      rest * (1 - open - hug) + Offset(50 + side * 36, 61) * open + Offset(50 + side * 10.5 + rock * 0.4, 73 - side) * hug;
  Offset elbow(double side) => Offset(50 + side * 28.5, 84.5) * (1 - open - hug) + Offset(50 + side * 32, 78) * open + Offset(50 + side * 27.5, 84) * hug;
  return p
    ..right = wrist(p.right, 1)
    ..left = wrist(p.left, -1)
    ..rightElbow = elbow(1)
    ..leftElbow = elbow(-1)
    ..rightHand = (math.pi - 0.22) * (1 - open - hug) + (3 * math.pi / 2 + 0.75) * open + (math.pi + 0.4) * hug
    ..leftHand = 0.22 * (1 - open - hug) + (-math.pi / 2 - 0.75) * open - 0.4 * hug
    ..rightShape = open > 0.4 ? Hand.open : Hand.rest
    ..leftShape = open > 0.4 ? Hand.open : Hand.rest
    ..hop = open * 1.6
    ..turn = p.turn * (1 - hug)
    ..tilt = p.tilt * (1 - hug) + hug * 0.13 + rock * 0.03
    ..nod = p.nod * (1 - hug) - open * 0.8 + hug * 1.8
    ..lean = p.lean + rock * 0.028;
}

/// Both hands up, with a bounce that settles.
CoachPose poseCheer(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.04, 0.14, 0.7, 0.86);
  final shake = _sin(t, 8) * _hold(t, 0.14, 0.2, 0.55, 0.68);
  Offset raise(double side) => Offset(50 + side * (31 + shake * 1.4 * side), 34 - shake * 2.4);
  return p
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(80, 55), up)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(20, 55), up)
    ..right = _mix(p.right, raise(1), up) + Offset(math.sin(up * math.pi) * 10, 0)
    ..left = _mix(p.left, raise(-1), up) - Offset(math.sin(up * math.pi) * 10, 0)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 + 0.1, up)
    ..leftHand = _lerp(0.22, -math.pi / 2 - 0.1, up)
    ..rightShape = up > 0.45 ? Hand.open : Hand.rest
    ..leftShape = up > 0.45 ? Hand.open : Hand.rest
    ..breath = _lerp(p.breath, 1, up)
    ..hop = shake.abs() * 6
    ..leftFoot = Offset(-3.0 * up, -shake.abs() * 2)
    ..rightFoot = Offset(3.0 * up, -shake.abs() * 1)
    ..nod = p.nod - up * 1.2
    ..lean = p.lean + shake * 0.012;
}

/// Chin on the hand, eyes somewhere above.
CoachPose poseThink(double t) {
  final p = _alive(t);
  final tap = _sin(t, 6).abs() * _hold(t, 0.4, 0.46, 0.62, 0.7);
  return p
    ..right = Offset(58, 59.6 + tap)
    ..rightElbow = const Offset(74, 82)
    ..rightHand = 3 * math.pi / 2 - 0.5
    ..rightShape = Hand.grip
    ..left = const Offset(60, 86.6)
    ..leftHand = 0.05
    ..turn = 0.45 + p.turn * 0.7
    ..tilt = -0.07 + p.tilt
    ..nod = -0.8 + p.nod;
}

/// Palms up before the chest, head bowed.
CoachPose poseDua(double t) {
  final p = _alive(t);
  final sway = _sin(t, 2) * 0.5;
  return p
    ..sits = true
    ..right = Offset(58.4, 79 - sway)
    ..left = Offset(41.6, 79 - sway)
    ..rightElbow = const Offset(76, 91)
    ..leftElbow = const Offset(24, 91)
    ..rightHand = 3 * math.pi / 2 - 0.2
    ..leftHand = 3 * math.pi / 2 + 0.2
    ..rightShape = Hand.open
    ..leftShape = Hand.open
    ..turn = p.turn * 0.25
    ..tilt = p.tilt * 0.5
    ..nod = 1.8 + p.nod;
}

/// A book in both hands; the head follows the lines.
CoachPose poseRead(double t) {
  final p = _alive(t);
  final line = (t * 4) % 1;
  return p
    ..sits = true
    ..held = Held.book
    ..right = const Offset(66.6, 86)
    ..left = const Offset(33.4, 86)
    ..rightElbow = const Offset(79, 92)
    ..leftElbow = const Offset(21, 92)
    ..rightHand = 3 * math.pi / 2 - 0.35
    ..leftHand = 3 * math.pi / 2 + 0.35
    ..rightShape = Hand.grip
    ..leftShape = Hand.grip
    ..turn = 0.3 - _ease(line, 0, 0.85) * 0.6 + _ease(line, 0.85, 1) * 0.6
    ..tilt = p.tilt * 0.6
    ..nod = 1.7 + p.nod * 0.5;
}

/// Writing: the pen crosses the page, lifts, and starts the next line.
CoachPose poseWrite(double t) {
  final p = _alive(t);
  final line = (t * 3) % 1, row = (t * 3).floor();
  final along = _ease(line, 0, 0.8) - _ease(line, 0.8, 1), lift = _hold(line, 0.78, 0.84, 0.94, 1);
  final tip = Offset(60 - along * 15, 86.6 + row * 2.2 - lift * 2 + math.sin(t * 2 * math.pi * 40) * 0.35 * (1 - lift));
  return p
    ..sits = true
    ..held = Held.notebook
    ..act = t
    ..right = tip + const Offset(10, -3.4)
    ..rightElbow = Offset(80 - along * 1.5, 88)
    ..rightHand = math.pi - 0.15
    ..rightShape = Hand.grip
    ..left = const Offset(31, 88)
    ..leftElbow = const Offset(20, 91)
    ..leftHand = 0.15
    ..turn = 0.25 - along * 0.5
    ..tilt = 0.05 + p.tilt * 0.6
    ..nod = 1.9 + p.nod * 0.4;
}

/// Working on a laptop on its knees: typing, a look at the screen, a pause.
CoachPose poseLaptop(double t) {
  final p = _alive(t);
  final pause = _hold(t, 0.62, 0.68, 0.8, 0.86);
  final tap = (1 - pause) * math.sin(t * 2 * math.pi * 12).abs();
  return p
    ..sits = true
    ..chair = true
    ..held = Held.laptop
    ..act = t
    ..right = Offset(58 + tap * 1.2, 86.5 - tap * 0.8)
    ..rightElbow = const Offset(74, 84)
    ..rightHand = math.pi + 0.2
    ..left = Offset(42 - tap * 1.0, 86.5 - (1 - tap) * 0.6)
    ..leftElbow = const Offset(26, 84)
    ..leftHand = -0.2
    ..turn = p.turn * 0.3
    ..tilt = 0.03 + pause * 0.04
    ..nod = 1.3 - pause * 0.9 + p.nod * 0.3;
}

/// At the door: lifts the key to show it.
CoachPose poseKey(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.06, 0.2, 0.74, 0.9), shake = _sin(t, 9) * _hold(t, 0.24, 0.3, 0.42, 0.5);
  return p
    ..held = Held.key
    ..act = shake
    ..rightElbow = Offset(_lerp(78.5, 80, up), _lerp(86, 82, up))
    ..right = _mix(const Offset(67, 82), Offset(76 + shake, 62), up)
    ..rightHand = _lerp(math.pi + 0.4, 3 * math.pi / 2 - 0.1, up) + shake * 0.12
    ..rightShape = Hand.grip
    ..left = const Offset(43, 89)
    ..tilt = p.tilt + up * 0.07
    ..turn = _lerp(p.turn, 0.3, up);
}

/// Nodding off: the head sinks, wakes with a start, and sinks again.
CoachPose poseSleepy(double t) {
  final p = _alive(t);
  final sink = _ease(t, 0.1, 0.72) - _ease(t, 0.72, 0.79);
  return p
    ..sits = true
    ..turn = p.turn * (1 - sink)
    ..tilt = 0.05 + sink * 0.13
    ..nod = 0.4 + sink * 3.2
    ..lean = p.lean + sink * 0.02
    ..breath = 0.5 - 0.5 * math.cos(t * 2 * math.pi);
}

/// Sitting quietly and breathing, hands at rest.
CoachPose poseBreathe(double t) => _alive(t)
  ..sits = true
  ..breath = 0.5 - 0.5 * math.cos(t * 2 * math.pi);

/// Waking up: a long stretch to one side and the other, then a yawn behind
/// the hand.
CoachPose poseStretch(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.04, 0.18, 0.5, 0.62), yawn = _hold(t, 0.6, 0.7, 0.84, 0.94);
  final side = math.sin((t - 0.18) / 0.32 * 2 * math.pi) * _hold(t, 0.18, 0.24, 0.44, 0.5);
  Offset out(Offset rest, double way) => _mix(rest, Offset(50 + way * 34, 31 + way * side * 3), up) + Offset(way * math.sin(up * math.pi) * 9, 0);
  return p
    ..right = _mix(out(p.right, 1), const Offset(59.4, 57), yawn)
    ..left = _mix(out(p.left, -1), const Offset(43, 89.6), yawn)
    ..rightElbow = _mix(_mix(const Offset(78.5, 84.5), const Offset(82, 52), up), const Offset(76, 82), yawn)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(18, 52), up)
    ..rightHand = _lerp(_lerp(math.pi - 0.22, 3 * math.pi / 2 - 0.3, up), 3 * math.pi / 2 - 0.75, yawn)
    ..leftHand = _lerp(0.22, -math.pi / 2 + 0.3, up)
    ..rightShape = up > 0.4 ? Hand.grip : (yawn > 0.4 ? Hand.open : Hand.rest)
    ..leftShape = up > 0.4 ? Hand.grip : Hand.rest
    ..lean = p.lean + side * 0.085
    ..tilt = p.tilt + side * 0.06 + yawn * 0.1
    ..nod = p.nod - up * 1.8 - yawn * 1.4
    ..breath = math.max(up, yawn)
    ..hop = up * 1.2;
}

/// Clapping, in two bursts, with a bounce at the knees.
CoachPose poseClap(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.03, 0.12, 0.8, 0.92);
  final on = _hold(t, 0.12, 0.15, 0.4, 0.44) + _hold(t, 0.5, 0.53, 0.74, 0.78);
  final apart = 1.2 + (0.5 - 0.5 * math.cos(t * 2 * math.pi * 21)) * 8.5 * on;
  return p
    ..right = _mix(p.right, Offset(56.4 + apart, 76), up)
    ..left = _mix(p.left, Offset(43.6 - apart, 76.6), up)
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(77, 88), up)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(23, 88), up)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 - 0.5, up)
    ..leftHand = _lerp(0.22, -math.pi / 2 + 0.5, up)
    ..rightShape = up > 0.45 ? Hand.open : Hand.rest
    ..leftShape = up > 0.45 ? Hand.open : Hand.rest
    ..hop = _sin(t, 7).abs() * on * 1.6
    ..tilt = p.tilt + _sin(t, 4) * 0.05 * on
    ..nod = p.nod + _sin(t, 7).abs() * on * 0.8;
}

/// Proud: hands on the hips, chest out, rocking on the feet.
CoachPose poseProud(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.03, 0.14, 0.86, 0.97), rock = _sin(t, 3) * up;
  return p
    ..right = _mix(p.right, const Offset(70.5, 91), up)
    ..left = _mix(p.left, const Offset(29.5, 91), up)
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(86.5, 78.5), up)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(13.5, 78.5), up)
    ..rightHand = math.pi - _lerp(0.22, 0.75, up)
    ..leftHand = _lerp(0.22, 0.75, up)
    ..breath = _lerp(p.breath, 1, up)
    ..nod = p.nod - up * 1.1 + _hold(t, 0.4, 0.46, 0.5, 0.58) * 3
    ..lean = p.lean + rock * 0.02
    ..tilt = p.tilt - rock * 0.03
    ..tread(rock * 0.6, 2.4, 3);
}

/// "Look at this": points up beside it, with two small pushes.
CoachPose posePoint(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.05, 0.18, 0.72, 0.88), push = _sin(t, 7).abs() * _hold(t, 0.22, 0.26, 0.5, 0.56);
  return p
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(83, 79), up)
    ..right = _mix(p.right, Offset(89 + push * 1.6, 60 - push * 2.4), up) + Offset(math.sin(up * math.pi) * 6, 0)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 + 0.4, up)
    ..rightShape = up > 0.4 ? Hand.point : Hand.rest
    ..left = _mix(p.left, const Offset(29.5, 91), up)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(13.5, 78.5), up)
    ..leftHand = _lerp(0.22, 0.75, up)
    ..turn = _lerp(p.turn, 0.9, up * (1 - _hold(t, 0.46, 0.52, 0.62, 0.68)))
    ..tilt = p.tilt + up * 0.07
    ..lean = p.lean + up * 0.02;
}

/// Time is short: taps the watch, and a foot taps along.
CoachPose poseWatch(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.04, 0.16, 0.84, 0.96);
  final tap = _sin(t, 7).abs() * (_hold(t, 0.18, 0.2, 0.38, 0.42) + _hold(t, 0.58, 0.6, 0.74, 0.78));
  final look = _hold(t, 0.42, 0.46, 0.54, 0.58); // up at you
  return p
    ..held = Held.watch
    ..rightOver = true
    ..left = _mix(p.left, const Offset(52, 78), up)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(26, 88), up)
    ..leftHand = _lerp(0.22, -0.2, up)
    ..leftShape = up > 0.4 ? Hand.grip : Hand.rest
    ..right = _mix(p.right, Offset(63 + tap * 0.6, 68 - tap * 3), up)
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(80, 82), up)
    ..rightHand = _lerp(math.pi - 0.22, math.pi - 0.62, up)
    ..rightShape = up > 0.4 ? Hand.point : Hand.rest
    ..turn = p.turn * (1 - up)
    ..tilt = p.tilt + look * 0.1
    ..nod = p.nod * (1 - up) + up * 1.7 - look * 2.6
    ..rightFoot = Offset(2 * up, -_sin(t, 14).abs() * 2.2 * up * (1 - look));
}

/// "Come on!": waves you over, stepping from one foot to the other.
CoachPose poseCome(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.04, 0.15, 0.78, 0.92), on = _hold(t, 0.14, 0.18, 0.72, 0.78);
  final pull = (0.5 - 0.5 * math.cos((t - 0.14) * 2 * math.pi * 8)) * on, late = (0.5 - 0.5 * math.cos((t - 0.16) * 2 * math.pi * 8)) * on;
  return p
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(82, 81), up)
    ..right = _mix(p.right, Offset(88 - pull * 13, 61.5 - pull * 0.6), up) + Offset(math.sin(up * math.pi) * 6, 0)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 + 0.35 - late * 1.1, up)
    ..rightShape = up > 0.4 ? Hand.open : Hand.rest
    ..left = _mix(p.left, const Offset(29.5, 91), up)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(13.5, 78.5), up)
    ..leftHand = _lerp(0.22, 0.75, up)
    ..lean = p.lean - _sin(t, 4) * 0.03 * on
    ..tilt = p.tilt + 0.1 * up + _sin(t, 4) * 0.04 * on
    ..tread(_sin(t, 4) * on, 4, 2);
}

/// Walking towards you: arms and feet in turn, the body over the standing leg.
CoachPose poseWalk(double t) => _go(t, 6, 8, 9, 0.04);

/// Trotting on the spot, elbows bent.
CoachPose poseRun(double t) => _go(t, 14, 11, 12, 0.03, run: true);

CoachPose _go(double t, int strides, double lift, double arms, double sway, {bool run = false}) {
  final p = _alive(t);
  final s = _sin(t, strides), late = _sin(t, strides, -0.06);
  Offset wrist(double side) => run ? Offset(50 + side * (21 + late * side * 3), 76 - late * side * arms) : Offset(50 + side * (30 - late * side), 97 + late * side * arms * 0.5);
  return p
    ..right = wrist(1)
    ..left = wrist(-1)
    ..rightElbow = Offset(run ? 82 : 79, (run ? 86 : 83) - late * 1.4)
    ..leftElbow = Offset(run ? 18 : 21, (run ? 86 : 83) + late * 1.4)
    ..rightHand = run ? 3 * math.pi / 2 - 0.5 : math.pi / 2 + 0.12
    ..leftHand = run ? 3 * math.pi / 2 + 0.5 : math.pi / 2 - 0.12
    ..rightShape = run ? Hand.grip : Hand.rest
    ..leftShape = run ? Hand.grip : Hand.rest
    ..hop = (1 - s.abs()) * (run ? 3.4 : 1.2)
    ..lean = -s * sway
    ..tilt = p.tilt + late * 0.03
    ..tread(s, lift);
}

/// Reads something on the phone, shakes its head at it, and looks back at you.
CoachPose posePhone(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.05, 0.18, 0.62, 0.78), no = _sin(t, 9) * _hold(t, 0.42, 0.46, 0.56, 0.6);
  return p
    ..held = Held.phone
    ..act = up
    ..rightElbow = _mix(const Offset(79, 84.5), const Offset(80, 85), up)
    ..right = _mix(const Offset(76, 92), const Offset(68, 73), up)
    ..rightHand = _lerp(math.pi / 2 + 0.9, 3 * math.pi / 2 - 0.35, up)
    ..rightShape = Hand.grip
    ..left = const Offset(43, 89)
    ..turn = _lerp(p.turn, 0.75, up) + no * 0.7
    ..tilt = p.tilt + up * 0.05
    ..nod = p.nod * (1 - up) + up * 1.7;
}

/// Raises a glass of water to the user first, then drinks it down.
CoachPose poseWater(double t) {
  final p = _alive(t);
  final cheers = _hold(t, 0.06, 0.18, 0.3, 0.42), drink = _hold(t, 0.3, 0.42, 0.72, 0.86), sip = _hold(t, 0.42, 0.5, 0.68, 0.74);
  final up = math.max(cheers, drink), after = _hold(t, 0.72, 0.8, 0.88, 0.97);
  const low = Offset(66, 80), out = Offset(84, 57), mouth = Offset(62.5, 53.5);
  return p
    ..held = Held.water
    ..full = 1 - _ease(t, 0.46, 0.7) * 0.85 + _ease(t, 0.93, 1) * 0.85
    ..act = sip * 1.5
    ..rightElbow = _mix(const Offset(79, 84.5), _mix(const Offset(82, 78), const Offset(79, 75), drink), up)
    ..right = low + (out - low) * cheers + (mouth - low) * drink
    ..rightHand = _lerp(math.pi + 0.3, _lerp(3 * math.pi / 2 - 0.2, math.pi + 0.9, drink), up)
    ..rightShape = Hand.grip
    ..left = const Offset(43, 89)
    ..nod = p.nod * (1 - up) - cheers * 0.6 - sip * 2.4 + after
    ..turn = _lerp(p.turn, 0.35, up)
    ..tilt = p.tilt * (1 - up) + cheers * 0.08 + after * 0.07;
}

/// Out in the night with a lantern, lighting one side and the other.
CoachPose poseLantern(double t) {
  final p = _alive(t);
  final look = _sin(t, 1);
  return p
    ..held = Held.lantern
    ..act = _sin(t, 2, -0.1) * 0.16
    ..rightElbow = Offset(83, 80 - look)
    ..right = Offset(87 + look * 1.5, 62 - look)
    ..rightHand = 3 * math.pi / 2 + 0.3
    ..rightShape = Hand.grip
    ..left = const Offset(43, 89)
    ..turn = 0.2 + look * 0.8
    ..tilt = p.tilt + 0.04
    ..lean = p.lean - look * 0.02;
}

/// Carries its lantern by its side, lit, and looks at who is there.
CoachPose poseCarry(double t) => _carry(_alive(t), 0, 1, _sin(t, 2, -0.1));

/// Sets the lantern down with a bow of the head, and its flame goes out:
/// good night. Plays once.
CoachPose posePutOut(double t) => _carry(_alive(t * 0.5), _ease(t, 0.06, 0.5), 1 - _ease(t, 0.62, 0.92), 0);

CoachPose _carry(CoachPose p, double down, double light, double swing) => p
  ..held = Held.carried
  ..light = light
  ..act = swing * 0.05
  ..rightOver = true
  ..rightElbow = _mix(const Offset(79, 88), const Offset(81, 85), down)
  ..right = _mix(const Offset(82.5, 79), const Offset(82, 104), down)
  ..rightHand = _lerp(0.5, math.pi / 2 - 0.25, down)
  ..rightShape = Hand.grip
  ..left = const Offset(45, 88)
  ..leftHand = 0.15
  ..turn = _lerp(p.turn * 0.5 + 0.3, 0.7, down)
  ..tilt = _lerp(p.tilt * 0.6 + 0.04, 0.2, down)
  ..nod = _lerp(p.nod, 2.6, down)
  ..lean = _lerp(p.lean, 0.1, down);

/// An open hand towards what hangs beside it: "which one?"
CoachPose poseShow(double t) {
  final p = _alive(t);
  return p
    ..rightElbow = const Offset(81.5, 80)
    ..right = Offset(87 + p.turn, 61)
    ..rightHand = 3 * math.pi / 2 + 0.25 + _sin(t, 2, 0.1) * 0.06
    ..rightShape = Hand.open
    ..left = const Offset(43, 89.6)
    ..turn = 0.85 + p.turn * 0.2
    ..tilt = 0.08 + p.tilt * 0.5;
}

/// Leaning out from behind the edge of the screen, a hand on it. The phone
/// turns the whole picture (see tuckAway in FloatingCoach.kt).
CoachPose posePeek(double t) {
  final p = _alive(t);
  return p
    ..rightElbow = const Offset(81, 86)
    ..right = const Offset(59, 71)
    ..rightHand = math.pi + 0.12
    ..leftElbow = const Offset(16, 86)
    ..left = const Offset(20, 104)
    ..leftHand = math.pi / 2
    ..turn = 0.85 + p.turn * 0.25
    ..tilt = -0.16 + p.tilt * 0.5
    ..nod = 0.4 + p.nod;
}

/// The left hand on the hip, by [up].
void _hip(CoachPose p, double up) => p
  ..left = _mix(p.left, const Offset(29.5, 91), up)
  ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(13.5, 78.5), up)
  ..leftHand = _lerp(0.22, 0.75, up);

/// Holds out a present with both hands, and a small bow.
CoachPose poseGift(double t) {
  final p = _alive(t);
  final out = _hold(t, 0.08, 0.24, 0.76, 0.92), shake = _sin(t, 8) * _hold(t, 0.34, 0.38, 0.5, 0.56);
  return p
    ..held = Held.gift
    ..act = shake * 0.06
    ..right = Offset(63.5, 86 - out * 6 + shake * 0.6)
    ..left = Offset(36.5, 86 - out * 6 - shake * 0.6)
    ..rightElbow = Offset(80, 89 - out * 2)
    ..leftElbow = Offset(20, 89 - out * 2)
    ..rightHand = math.pi + 0.25
    ..leftHand = -0.25
    ..rightShape = Hand.grip
    ..leftShape = Hand.grip
    ..tilt = p.tilt + out * 0.12
    ..nod = p.nod + _hold(t, 0.24, 0.32, 0.36, 0.46) * 2.4
    ..hop = shake.abs() * 1.4;
}

/// Smells a flower, then holds it out to you.
CoachPose poseFlower(double t) {
  final p = _alive(t);
  final smell = _hold(t, 0.06, 0.18, 0.32, 0.42), give = _hold(t, 0.34, 0.46, 0.8, 0.94);
  return p
    ..held = Held.flower
    ..rightElbow = _mix(_mix(const Offset(79, 85), const Offset(77, 81), smell), const Offset(83, 82), give)
    ..right = _mix(_mix(const Offset(67, 82), const Offset(60, 68), smell), const Offset(86, 68), give)
    ..rightHand = _lerp(_lerp(3 * math.pi / 2 - 0.5, 3 * math.pi / 2 - 0.35, smell), 3 * math.pi / 2 + 0.3, give)
    ..rightShape = Hand.grip
    ..left = _mix(const Offset(43, 89), const Offset(41.6, 73), give)
    ..leftHand = _lerp(0.22, -0.34, give)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(22, 83), give)
    ..nod = p.nod * (1 - smell) + smell * 1.8
    ..breath = _lerp(p.breath, 1, smell)
    ..tilt = p.tilt + smell * 0.06 + give * 0.14
    ..lean = p.lean + give * 0.03;
}

/// "Help yourself": a plate of dates, offered to one side and the other.
CoachPose poseDates(double t) {
  final p = _alive(t);
  final side = _sin(t, 2) * _hold(t, 0.02, 0.12, 0.88, 0.98);
  return p
    ..held = Held.dates
    ..right = Offset(64 + side * 3, 82)
    ..left = Offset(36 + side * 3, 82)
    ..rightElbow = Offset(80 + side, 89)
    ..leftElbow = Offset(20 + side, 89)
    ..rightHand = math.pi + 0.1
    ..leftHand = -0.1
    ..rightShape = Hand.grip
    ..leftShape = Hand.grip
    ..turn = side * 0.8
    ..tilt = p.tilt + side * 0.07
    ..lean = side * 0.03
    ..nod = p.nod + side.abs() * 1.2;
}

/// Tips a watering can.
CoachPose posePour(double t) {
  final p = _alive(t);
  final tip = _hold(t, 0.12, 0.26, 0.74, 0.88);
  return _with(p, (p) => _hip(p, 1))
    ..held = Held.can
    ..act = tip
    ..rightElbow = const Offset(84, 82)
    ..right = Offset(87, 74 - tip * 3)
    ..rightHand = 0.2
    ..rightShape = Hand.grip
    ..turn = 0.3 + tip * 0.6
    ..tilt = p.tilt + tip * 0.1
    ..nod = p.nod * 0.5 + 0.8 + tip * 0.8
    ..lean = p.lean + tip * 0.03;
}

/// The prayer has been called: its rug rolled up under the arm, it looks to
/// one side, towards the qibla, and back.
CoachPose poseRug(double t) {
  final p = _alive(t);
  final look = _hold(t, 0.2, 0.36, 0.62, 0.78);
  return p
    ..held = Held.rug
    ..left = const Offset(33, 92)
    ..leftElbow = const Offset(19, 82)
    ..leftHand = 0.5
    ..leftShape = Hand.grip
    ..right = _mix(const Offset(60, 84), const Offset(54, 78), look)
    ..rightElbow = const Offset(79, 88)
    ..rightHand = math.pi + 0.35
    ..rightShape = Hand.open
    ..turn = _lerp(p.turn * 0.4, -1, look)
    ..tilt = p.tilt - look * 0.05
    ..nod = p.nod * 0.5 + look * 0.4;
}

/// Counting its tasbih on the fingers of the right hand.
CoachPose poseTasbih(double t) {
  final p = _alive(t);
  final beat = (t * 5) % 1, press = _hold(beat, 0.1, 0.3, 0.55, 0.8);
  return p
    ..sits = true
    ..right = Offset(59, 76 - press * 1.6)
    ..rightElbow = const Offset(78, 91)
    ..rightHand = 3 * math.pi / 2 - 0.25
    ..rightShape = const [Hand.point, Hand.open, Hand.thumb, Hand.open, Hand.grip][(t * 5).floor() % 5]
    ..left = const Offset(38, 95)
    ..leftElbow = const Offset(22, 91)
    ..leftHand = 0.1
    ..turn = 0.25 + p.turn * 0.2
    ..tilt = 0.04 + p.tilt * 0.5
    ..nod = 1.4 + press * 0.5;
}

/// Wudu: tips a jug of water over the other hand.
CoachPose poseWudu(double t) {
  final p = _alive(t);
  final tip = _hold(t, 0.12, 0.28, 0.76, 0.9), rub = _sin(t, 6) * tip;
  return p
    ..held = Held.jug
    ..act = tip
    ..right = Offset(67, 72 - tip * 2)
    ..rightElbow = const Offset(82, 84)
    ..rightHand = math.pi + 0.5
    ..rightShape = Hand.grip
    ..left = Offset(41 + rub, 90)
    ..leftElbow = const Offset(20, 87)
    ..leftHand = 0.05
    ..leftShape = Hand.open
    ..turn = p.turn * 0.3 - tip * 0.3
    ..nod = p.nod * 0.4 + 0.9 + tip * 0.8;
}

CoachPose _with(CoachPose p, void Function(CoachPose p) change) {
  change(p);
  return p;
}

/// Walks the streets before dawn in Ramadan, beating a small drum.
CoachPose poseDrum(double t) {
  final p = _alive(t);
  final on = _hold(t, 0.03, 0.1, 0.9, 0.98), step = _sin(t, 4);
  final beat = math.pow(_sin(t, 7).abs(), 3).toDouble() * on; // two short beats and up again
  return p
    ..held = Held.drum
    ..act = beat
    ..left = const Offset(33, 87)
    ..leftElbow = const Offset(18, 82)
    ..leftHand = 0.1
    ..leftShape = Hand.grip
    ..rightElbow = Offset(81, 80 - beat * 1.5)
    ..right = Offset(66 + beat * 3, 72 - beat * 7)
    ..rightHand = math.pi + 0.5
    ..rightShape = Hand.grip
    ..turn = p.turn + _hold(t, 0.4, 0.5, 0.68, 0.78) * 0.9
    ..nod = p.nod + beat * 0.8 - _hold(t, 0.44, 0.5, 0.66, 0.74) * 1.6
    ..lean = p.lean + step * 0.02
    ..tread(step, 3);
}

/// Breaks the fast: a date from the plate, slowly, and thanks for it.
CoachPose poseIftar(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.14, 0.3, 0.42, 0.54), chew = _sin(t, 12) * _hold(t, 0.36, 0.4, 0.62, 0.68);
  final after = _hold(t, 0.62, 0.7, 0.86, 0.96);
  return p
    ..sits = true
    ..held = Held.iftar
    ..act = t > 0.13 && t < 0.38 ? 1 : 0
    ..left = const Offset(35, 84)
    ..leftElbow = const Offset(20, 86)
    ..leftHand = -0.05
    ..leftShape = Hand.grip
    ..rightElbow = _mix(_mix(const Offset(76, 88), const Offset(77, 78), up), const Offset(78, 82.6), after)
    ..right = _mix(_mix(const Offset(49, 80), const Offset(57.5, 54.5), up), const Offset(58.6, 71.6), after)
    ..rightHand = _lerp(_lerp(math.pi, math.pi + 0.8, up), math.pi + 0.34, after)
    ..rightShape = after > 0.5 ? Hand.rest : Hand.grip
    ..nod = p.nod * 0.5 + 0.8 - up * 1.4 + chew * 0.35 + after * 1.2
    ..tilt = p.tilt + after * 0.1;
}

/// Dusts a tray of kahk with sugar.
CoachPose poseKahk(double t) {
  final p = _alive(t);
  final dust = _hold(t, 0.12, 0.2, 0.6, 0.68), shake = _sin(t, 14) * dust, show = _hold(t, 0.68, 0.78, 0.9, 0.98);
  return p
    ..held = Held.kahk
    ..act = dust
    ..left = Offset(34, 85 - show * 4)
    ..leftElbow = const Offset(18, 85)
    ..leftHand = 0
    ..leftShape = Hand.grip
    ..rightElbow = _mix(const Offset(80, 87), const Offset(82, 74), dust)
    ..right = _mix(Offset(66, 85 - show * 4), Offset(57 + _sin(t, 2) * 7 + shake, 66 + shake.abs() * 1.6), dust)
    ..rightHand = _lerp(math.pi, math.pi - 0.7, dust)
    ..rightShape = Hand.grip
    ..turn = p.turn * 0.4
    ..tilt = p.tilt + show * 0.12
    ..nod = 1.4 * (1 - show) + p.nod
    ..hop = show * 1.2;
}

/// An Eid gift of money in its envelope: a peek inside, then it's yours.
CoachPose poseEidi(double t) {
  final p = _alive(t);
  final peek = _hold(t, 0.08, 0.16, 0.28, 0.36), out = _hold(t, 0.32, 0.46, 0.84, 0.96), wag = _sin(t, 8) * _hold(t, 0.5, 0.54, 0.66, 0.7);
  return p
    ..held = Held.envelope
    ..act = wag
    ..full = peek
    ..rightElbow = _mix(const Offset(79, 84), const Offset(83, 80), out)
    ..right = _mix(Offset(60, 78 - peek * 4), Offset(80 + wag * 0.8, 66), out)
    ..rightHand = _lerp(3 * math.pi / 2 - 0.25, 3 * math.pi / 2 + 0.15, out)
    ..rightShape = Hand.grip
    ..left = _mix(const Offset(43, 89), const Offset(41.6, 73), out)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(22, 83), out)
    ..leftHand = _lerp(0.22, -0.34, out)
    ..nod = p.nod + peek * 1.6 - out * 0.3
    ..tilt = p.tilt + out * 0.13
    ..hop = wag.abs() * 1.6;
}

/// Holds out a bunch of clover, low, for whoever is hungry.
CoachPose poseClover(double t) {
  final p = _alive(t);
  final out = _hold(t, 0.05, 0.18, 0.8, 0.94), nibble = _sin(t, 10) * _hold(t, 0.26, 0.32, 0.66, 0.74);
  return _with(p, (p) => _hip(p, out))
    ..held = Held.clover
    ..act = nibble * 0.09
    ..rightElbow = _mix(const Offset(80, 85), const Offset(85, 86), out)
    ..right = _mix(const Offset(66, 82), Offset(91, 96 + nibble * 0.7), out)
    ..rightHand = _lerp(3 * math.pi / 2, 0.5, out)
    ..rightShape = Hand.grip
    ..turn = out * 0.8
    ..tilt = p.tilt + out * 0.1
    ..nod = p.nod * 0.5 + out * 1.8
    ..lean = p.lean + out * 0.09;
}

/// Holds on to its balloons, which would rather go up.
CoachPose poseBalloons(double t) {
  final p = _alive(t);
  final pull = _sin(t, 3), up = math.max(0.0, pull);
  return p
    ..held = Held.balloons
    ..act = _sin(t, 2, 0.1)
    ..rightElbow = Offset(83, 76 - up)
    ..right = Offset(82 + pull * 0.6, 57 - up * 3)
    ..rightHand = 3 * math.pi / 2
    ..rightShape = Hand.grip
    ..left = const Offset(43, 89.6)
    ..turn = 0.35 + p.turn * 0.4
    ..nod = p.nod - 0.9
    ..tilt = p.tilt + 0.06
    ..hop = up * 3.4
    ..leftFoot = Offset(-1.4 * up, 0)
    ..rightFoot = Offset(1.4 * up, -up);
}

/// A hand up, waiting for yours.
CoachPose poseHighFive(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.03, 0.12, 0.84, 0.95), push = _sin(t, 5).abs() * _hold(t, 0.2, 0.24, 0.72, 0.8);
  return _with(p, (p) => _hip(p, up))
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(83, 74), up)
    ..right = _mix(p.right, Offset(82 + push, 50 - push * 3), up) + Offset(math.sin(up * math.pi) * 8, 0)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2, up)
    ..rightShape = up > 0.45 ? Hand.open : Hand.rest
    ..turn = 0.15 + p.turn * 0.4
    ..tilt = p.tilt + up * 0.13
    ..nod = p.nod - push * 0.8
    ..hop = push * 1.8;
}

/// The cat in its arms, stroked.
CoachPose poseCat(double t) {
  final p = _alive(t);
  final stroke = _sin(t, 4), rock = _sin(t, 2);
  return p
    ..held = Held.cat
    ..act = stroke
    ..left = const Offset(38, 88)
    ..leftElbow = const Offset(20, 87)
    ..leftHand = 0.05
    ..rightElbow = Offset(79 + stroke, 82)
    ..right = Offset(60 + stroke * 4.6, 75 - stroke * 0.6)
    ..rightHand = math.pi + 0.05
    ..turn = -0.25
    ..tilt = -0.12 + rock * 0.02
    ..nod = 1.7
    ..lean = rock * 0.02;
}

/// "Well done": a thumb up, pushed twice.
CoachPose poseThumb(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.05, 0.17, 0.78, 0.92), push = _sin(t, 6).abs() * _hold(t, 0.17, 0.2, 0.46, 0.5);
  return _with(p, (p) => _hip(p, up))
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(82, 83), up)
    ..right = _mix(p.right, Offset(83 + push, 65 - push * 3), up) + Offset(math.sin(up * math.pi) * 6, 0)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 - 0.15, up)
    ..rightShape = up > 0.4 ? Hand.thumb : Hand.rest
    ..tilt = p.tilt + up * 0.12
    ..nod = p.nod + push * 1.2
    ..hop = push * 1.2;
}

/// Three big jumps, arms and legs apart in the air.
CoachPose poseJump(double t) {
  final p = _alive(t);
  final on = _hold(t, 0.04, 0.1, 0.8, 0.88), beat = (t * 5) % 1;
  final air = math.max(0.0, math.sin((beat - 0.25) / 0.6 * math.pi)) * (beat > 0.25 && beat < 0.85 ? 1 : 0) * on;
  final crouch = _hold(beat, 0.0, 0.12, 0.18, 0.26) * on;
  Offset hand(double side) => _mix(Offset(50 + side * 29, 88 + crouch * 5), Offset(50 + side * 37, 36), air);
  return p
    ..right = _mix(p.right, hand(1), on)
    ..left = _mix(p.left, hand(-1), on)
    ..rightElbow = _mix(const Offset(78.5, 84.5), _mix(const Offset(82, 84), const Offset(84, 56), air), on)
    ..leftElbow = _mix(const Offset(21.5, 84.5), _mix(const Offset(18, 84), const Offset(16, 56), air), on)
    ..rightHand = _lerp(math.pi - 0.22, _lerp(2.4, -0.9 + 2 * math.pi, air), on)
    ..leftHand = _lerp(0.22, _lerp(0.74, -2.24, air), on)
    ..rightShape = air > 0.3 ? Hand.open : Hand.rest
    ..leftShape = air > 0.3 ? Hand.open : Hand.rest
    ..hop = air * 9 - crouch * 2
    ..leftFoot = Offset(-air * 8, -air * 2)
    ..rightFoot = Offset(air * 8, -air * 2)
    ..nod = p.nod + crouch * 2 - air * 1.6;
}

/// A hand over the brow, looking for something far away.
CoachPose poseSearch(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.04, 0.16, 0.84, 0.96), look = _sin(t, 2, -0.08) * up;
  return _with(p, (p) => _hip(p, up))
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(86, 49), up)
    ..right = _mix(p.right, Offset(69.5 + look, 28.5), up) + Offset(math.sin(up * math.pi) * 12, 0)
    ..rightHand = _lerp(math.pi - 0.22, math.pi + 0.25, up)
    ..turn = _lerp(p.turn, look * 1.1, up)
    ..lean = p.lean + look * 0.045
    ..nod = p.nod - up * 0.4
    ..tread(look, 2.6, 2);
}

/// "I'm listening": a hand behind the ear.
CoachPose poseListen(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.05, 0.18, 0.82, 0.95), yes = _hold(t, 0.4, 0.44, 0.46, 0.5) + _hold(t, 0.52, 0.56, 0.58, 0.63);
  return p
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(84, 66), up)
    ..right = _mix(p.right, const Offset(71.5, 49), up) + Offset(math.sin(up * math.pi) * 9, 0)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 - 0.12, up)
    ..rightShape = up > 0.5 ? Hand.open : Hand.rest
    ..left = _mix(p.left, const Offset(43, 89.6), up)
    ..turn = _lerp(p.turn, -0.5, up)
    ..tilt = p.tilt + up * 0.16
    ..lean = p.lean + up * 0.035
    ..nod = p.nod + yes * 2.4;
}

/// "Shh": a finger before the mouth.
CoachPose poseHush(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.06, 0.2, 0.78, 0.92);
  return p
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(75, 82), up)
    ..right = _mix(p.right, const Offset(54.6, 61.5), up)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 - 0.22, up)
    ..rightShape = up > 0.4 ? Hand.point : Hand.rest
    ..left = _mix(p.left, const Offset(43, 89.6), up)
    ..tilt = p.tilt + up * 0.1
    ..turn = p.turn * (1 - up) + _sin(t, 2) * 0.35 * up
    ..nod = p.nod + up * 0.8
    ..breath = p.breath * 0.5;
}

/// "I don't know": palms up, shoulders up.
CoachPose poseShrug(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.1, 0.2, 0.42, 0.54) + _hold(t, 0.58, 0.66, 0.78, 0.9);
  return p
    ..right = _mix(p.right, const Offset(85, 72), up)
    ..left = _mix(p.left, const Offset(15, 72), up)
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(77, 87), up)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(23, 87), up)
    ..rightHand = _lerp(math.pi - 0.22, 2 * math.pi - 0.45, up)
    ..leftHand = _lerp(0.22, -math.pi + 0.45, up)
    ..rightShape = up > 0.4 ? Hand.open : Hand.rest
    ..leftShape = up > 0.4 ? Hand.open : Hand.rest
    ..breath = _lerp(p.breath * 0.4, 3.4, up)
    ..tilt = p.tilt + up * 0.17
    ..nod = p.nod * (1 - up);
}

/// Shows its muscles, one arm and then both.
CoachPose poseStrong(double t) {
  final p = _alive(t);
  final one = _hold(t, 0.05, 0.16, 0.8, 0.93), two = _hold(t, 0.38, 0.48, 0.8, 0.93);
  final squeeze = _sin(t, 8).abs() * one * 1.4;
  return _with(p, (p) => _hip(p, one))
    ..rightElbow = _mix(const Offset(78.5, 84.5), Offset(91, 62 - squeeze * 0.5), one)
    ..right = _mix(p.right, Offset(83 - squeeze, 42 + squeeze), one) + Offset(math.sin(one * math.pi) * 9, 0)
    ..rightHand = _lerp(math.pi - 0.22, 3 * math.pi / 2 - 0.55, one)
    ..rightShape = one > 0.4 ? Hand.grip : Hand.rest
    ..left = _mix(p.left, Offset(17 + squeeze, 42 + squeeze), two)
    ..leftElbow = _mix(p.leftElbow!, Offset(9, 62 - squeeze * 0.5), two)
    ..leftHand = _lerp(p.leftHand, -math.pi / 2 + 0.55, two)
    ..leftShape = two > 0.4 ? Hand.grip : Hand.rest
    ..breath = _lerp(p.breath, 1.6, one)
    ..turn = _lerp(p.turn, 0.8, one * (1 - two))
    ..nod = p.nod - two * 1;
}

/// Sweeping the floor, humming along.
CoachPose poseSweep(double t) {
  final p = _alive(t);
  final s = _sin(t, 5);
  return p
    ..held = Held.broom
    ..act = s
    ..right = Offset(66 + s * 4, 74)
    ..left = Offset(58 + s * 6, 89)
    ..rightElbow = Offset(82, 88 + s)
    ..leftElbow = Offset(27 + s * 2, 88)
    ..rightHand = math.pi - 0.5
    ..leftHand = -0.15
    ..rightShape = Hand.grip
    ..leftShape = Hand.grip
    ..lean = s * 0.045
    ..tilt = p.tilt - s * 0.05
    ..turn = s * 0.4
    ..nod = 1 + p.nod
    ..tread(s, 2.4, 1);
}

/// On the phone with someone dear, talking with the other hand.
CoachPose poseCall(double t) {
  final p = _alive(t);
  final talk = _sin(t, 4) * _hold(t, 0.1, 0.18, 0.5, 0.58), yes = _hold(t, 0.64, 0.68, 0.7, 0.75) + _hold(t, 0.76, 0.8, 0.82, 0.88);
  return p
    ..held = Held.call
    ..rightElbow = const Offset(85, 70)
    ..right = const Offset(71, 52)
    ..rightHand = 3 * math.pi / 2 - 0.2
    ..rightShape = Hand.grip
    ..left = Offset(30 - talk * 3, 76 - talk * 2)
    ..leftElbow = const Offset(21, 90)
    ..leftHand = -math.pi / 2 + 0.2 - talk * 0.35
    ..leftShape = Hand.open
    ..turn = 0.2 + p.turn
    ..tilt = 0.13 + p.tilt + talk * 0.03
    ..nod = p.nod + yes * 2.2
    ..tread(_sin(t, 2), 1.6);
}

/// Brushing its teeth: to and fro, a rest, and again.
CoachPose poseBrush(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.02, 0.12, 0.88, 0.98);
  final go = _sin(t, 14) * (_hold(t, 0.12, 0.15, 0.44, 0.48) + _hold(t, 0.54, 0.58, 0.84, 0.88));
  return p
    ..held = Held.brush
    ..act = up
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(84, 71), up)
    ..right = _mix(const Offset(66, 88), Offset(70.5 + go * 2.4, 51.5), up)
    ..rightHand = _lerp(math.pi + 0.3, math.pi + 0.12, up)
    ..rightShape = Hand.grip
    ..left = _mix(p.left, const Offset(29.5, 91), up)
    ..leftElbow = _mix(const Offset(21.5, 84.5), const Offset(13.5, 78.5), up)
    ..leftHand = _lerp(0.22, 0.75, up)
    ..turn = p.turn * (1 - up) + up * 0.15
    ..tilt = p.tilt + up * (0.05 + _hold(t, 0.48, 0.56, 0.8, 0.9) * -0.12)
    ..nod = p.nod * (1 - up)
    ..tread(_sin(t, 3), 1.2 * up);
}

/// Laughing, a hand on the belly.
CoachPose poseLaugh(double t) {
  final p = _alive(t);
  final on = _hold(t, 0.06, 0.16, 0.74, 0.9), ha = _sin(t, 16).abs() * _hold(t, 0.14, 0.18, 0.66, 0.74);
  final back = _hold(t, 0.14, 0.24, 0.36, 0.44), over = _hold(t, 0.4, 0.5, 0.66, 0.78);
  return p
    ..right = _mix(p.right, Offset(59, 84 + ha), on)
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(80, 88), on)
    ..left = _mix(p.left, Offset(42, 86.5 + ha), on)
    ..breath = p.breath * (1 - on) + ha * 2
    ..hop = ha * 1.2
    ..nod = p.nod * (1 - on) - back * 2.4 + over * 2.6 + ha * 0.8
    ..tilt = p.tilt + back * 0.12 - over * 0.12
    ..lean = p.lean - back * 0.03 + over * 0.05;
}

/// Counting its coins into the hand.
CoachPose poseMoney(double t) {
  final p = _alive(t);
  final drop = (t * 5) % 1;
  final lift = _hold(drop, 0.0, 0.35, 0.5, 0.75);
  return p
    ..held = Held.money
    ..act = t
    ..left = const Offset(38, 84)
    ..leftElbow = const Offset(21, 90)
    ..leftHand = -0.1
    ..leftShape = Hand.open
    ..right = Offset(63 + lift * 4, 74 - lift * 6)
    ..rightElbow = const Offset(82, 87)
    ..rightHand = math.pi - 0.55
    ..rightShape = Hand.grip
    ..turn = -0.2 + lift * 0.3
    ..tilt = p.tilt + 0.05
    ..nod = 1.5 + p.nod * 0.5 + _hold(drop, 0.75, 0.82, 0.86, 0.95) * 0.7;
}

/// "Oh no": a hand to the forehead, a shake of the head, and it's fine.
CoachPose poseOops(double t) {
  final p = _alive(t);
  final up = _hold(t, 0.08, 0.17, 0.6, 0.74), no = _sin(t, 7) * _hold(t, 0.26, 0.32, 0.46, 0.54);
  return p
    ..rightElbow = _mix(const Offset(78.5, 84.5), const Offset(82, 66), up)
    ..right = _mix(p.right, Offset(62.5 + no * 1.4, 40), up) + Offset(math.sin(up * math.pi) * 10, 0)
    ..rightHand = _lerp(math.pi - 0.22, math.pi + 0.55, up)
    ..rightShape = up > 0.5 ? Hand.open : Hand.rest
    ..left = _mix(p.left, const Offset(43, 89.6), up)
    ..turn = p.turn * (1 - up) + no * 0.7
    ..nod = p.nod + up * 1.8
    ..tilt = p.tilt - up * 0.07 + no * 0.04
    ..breath = p.breath * (1 - up * 0.7);
}

// ------------------------------------------------------------------- things

Paint _fill(Color c) => Paint()..color = c;
Paint _pen(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Path _curveTo(Offset a, Offset by, Offset b) => Path()
  ..moveTo(a.dx, a.dy)
  ..quadraticBezierTo(by.dx, by.dy, b.dx, b.dy);

/// What the coach holds, placed from its hands.
void paintHeld(Canvas canvas, CoachPose p) {
  switch (p.held) {
    case Held.nothing:
      return;
    case Held.glass || Held.water:
      final water = p.held == Held.water;
      final at = p.right + Offset.fromDirection(p.rightHand, 7.4);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(-p.act * 0.55);
      canvas.scale(water ? 1.55 : 1.3); // clear water is easily missed, and so is a small glass
      final glass = Path()
        ..moveTo(-3.2, -6)
        ..quadraticBezierTo(-2, -1, -2.8, 4.8)
        ..quadraticBezierTo(0, 5.8, 2.8, 4.8)
        ..quadraticBezierTo(2, -1, 3.2, -6)
        ..close();
      canvas.drawPath(glass, _fill(water ? const Color(0xE6F1FAFF) : const Color(0xCCFDF6EA)));
      canvas.save();
      canvas.clipPath(glass);
      if (water) {
        canvas.rotate(p.act * 0.4); // stays level as the glass tips
        canvas.translate(0, (1 - p.full) * 8.4);
      }
      canvas.drawRect(const Rect.fromLTRB(-9, -3.2, 9, 12), _fill(water ? const Color(0xFF6FC0E6) : const Color(0xFFC9682F)));
      canvas.drawRect(const Rect.fromLTRB(0.8, -3.2, 9, 12), _fill(water ? const Color(0xFF45A3D3) : const Color(0xFFA64E22)));
      canvas.drawLine(const Offset(-1.6, -4.8), const Offset(-1.3, 3), _pen(const Color(0x99FFFFFF), 0.7));
      canvas.restore();
      canvas.drawPath(glass, _pen(water ? const Color(0xFF2F6E93) : const Color(0xFF6A5548), 0.5));
      canvas.restore();
    case Held.gift:
      final m = (p.left + p.right) / 2 + const Offset(0, -6);
      canvas.save();
      canvas.translate(m.dx, m.dy);
      canvas.rotate(p.act);
      const red = Color(0xFFD9706B), gold = Color(0xFFF0C25A), ink = Color(0xFF6B2F35);
      const box = Rect.fromLTRB(-12, -7, 12, 11), lid = Rect.fromLTRB(-13.6, -11, 13.6, -5.6);
      canvas.drawRect(box, _fill(red));
      canvas.drawRect(const Rect.fromLTRB(-2.2, -7, 2.2, 11), _fill(gold));
      canvas.drawRect(box, _pen(ink, 0.7));
      canvas.drawRect(lid, _fill(red));
      canvas.drawRect(const Rect.fromLTRB(-2.2, -11, 2.2, -5.6), _fill(gold));
      canvas.drawRect(lid, _pen(ink, 0.7));
      for (final s in const [-1.0, 1.0]) {
        final bow = Path()
          ..moveTo(0, -11)
          ..cubicTo(s * 3, -19, s * 11, -18, s * 8, -13)
          ..quadraticBezierTo(s * 5, -10.4, 0, -11)
          ..close();
        canvas.drawPath(bow, _fill(gold));
        canvas.drawPath(bow, _pen(const Color(0xFF8E6420), 0.6));
      }
      canvas.restore();
    case Held.flower:
      final at = p.right + Offset.fromDirection(p.rightHand, 5);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(p.rightHand + math.pi / 2);
      const green = Color(0xFF5E8F63), ink = Color(0xFF7E3340);
      canvas.drawLine(const Offset(0, 9), const Offset(0, -15), _pen(green, 1.5));
      canvas.drawPath(Path()..moveTo(0, -5)..quadraticBezierTo(6, -7, 7, -12)..quadraticBezierTo(1, -11, 0, -5)..close(), _fill(green));
      for (var i = 0; i < 6; i++) {
        final petal = const Offset(0, -18) + Offset.fromDirection(i * math.pi / 3, 3.7);
        canvas.drawCircle(petal, 3, _fill(const Color(0xFFEF9AA2)));
        canvas.drawCircle(petal, 3, _pen(ink, 0.5));
      }
      canvas.drawCircle(const Offset(0, -18), 2.5, _fill(const Color(0xFFF3C657)));
      canvas.drawCircle(const Offset(0, -18), 2.5, _pen(ink, 0.5));
      canvas.restore();
    case Held.dates:
      final m = (p.left + p.right) / 2;
      const ink = Color(0xFF4F6F86);
      for (final (x, y) in const [(-8.0, -4.4), (-2.8, -5.0), (2.8, -5.0), (8.0, -4.4), (-5.2, -8.4), (0.0, -9.0), (5.2, -8.4), (-2.2, -12.4), (2.6, -12.2)]) {
        final date = Rect.fromCenter(center: m + Offset(x, y), width: 6.4, height: 4.8);
        canvas.drawOval(date, _fill(const Color(0xFF7A4226)));
        canvas.drawOval(date, _pen(const Color(0xFF3B1D12), 0.5));
        canvas.drawLine(m + Offset(x - 1.4, y - 1), m + Offset(x + 0.8, y - 1.2), _pen(const Color(0xAAE0A070), 0.6));
      }
      final plate = Path()
        ..moveTo(m.dx - 15, m.dy - 3)
        ..lineTo(m.dx + 15, m.dy - 3)
        ..quadraticBezierTo(m.dx + 11, m.dy + 5, m.dx, m.dy + 5)
        ..quadraticBezierTo(m.dx - 11, m.dy + 5, m.dx - 15, m.dy - 3)
        ..close();
      canvas.drawPath(plate, _fill(const Color(0xFFF4F8FA)));
      canvas.drawPath(plate, _pen(ink, 0.7));
      canvas.drawLine(m + const Offset(-11, 0.4), m + const Offset(11, 0.4), _pen(const Color(0xFF6FA0C0), 1));
    case Held.can:
      final at = p.right + const Offset(6, 4);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(p.act * 0.5);
      const tin = Color(0xFF7FA88B), ink = Color(0xFF36543F);
      final can = Path()..addPolygon(const [Offset(-5, 0), Offset(7, 0), Offset(8, 13), Offset(-6, 13)], true);
      canvas.drawArc(const Rect.fromLTRB(-5, -7, 7, 7), math.pi, math.pi, false, _pen(ink, 1.6));
      canvas.drawLine(const Offset(7, 10), const Offset(17, 0), _pen(ink, 3.2));
      canvas.drawLine(const Offset(7, 10), const Offset(17, 0), _pen(tin, 2));
      canvas.drawPath(can, _fill(tin));
      canvas.drawPath(can, _pen(ink, 0.7));
      canvas.restore();
      if (p.act > 0.6) {
        final rose = at + Offset(17 * math.cos(0.5 * p.act) , 17 * math.sin(0.5 * p.act));
        for (var i = 0; i < 6; i++) {
          final fall = (i / 6 + p.breath * 2) % 1;
          canvas.drawLine(rose + Offset(1 + i % 3 * 1.6, 3 + fall * 22), rose + Offset(1.4 + i % 3 * 1.6, 6 + fall * 22), _pen(const Color(0xFF6FB4D6), 1));
        }
      }
    case Held.broom:
      final d = (p.left - p.right) / (p.left - p.right).distance, top = p.right - d * 14, end = p.right + d * 62;
      canvas.drawLine(top, end, _pen(const Color(0xFF5E3F2A), 2.6));
      canvas.drawLine(top, end, _pen(const Color(0xFFB98A5C), 1.6));
      final n = Offset(-d.dy, d.dx);
      final straw = Path()..addPolygon([end + n * 3, end - n * 3, end + d * 14 - n * 8, end + d * 14 + n * 8], true);
      canvas.drawPath(straw, _fill(const Color(0xFFE5BE6C)));
      canvas.drawPath(straw, _pen(const Color(0xFF7A5A22), 0.7));
      for (final i in const [-1.0, 0.0, 1.0]) {
        canvas.drawLine(end + n * i * 1.6 + d * 2, end + d * 13 + n * i * 4.4, _pen(const Color(0xFF9A7430), 0.6));
      }
      canvas.drawLine(end + n * 3.4 + d * 2, end - n * 3.4 + d * 2, _pen(const Color(0xFFB8564B), 1.8));
    case Held.call:
      final at = p.right + Offset.fromDirection(p.rightHand, 6);
      canvas.save();
      canvas.translate(at.dx - 1.6, at.dy);
      canvas.rotate(-0.1);
      final body = RRect.fromRectAndRadius(const Rect.fromLTRB(-2.4, -11, 2.4, 9), const Radius.circular(1.6));
      canvas.drawRRect(body, _fill(const Color(0xFF3D4654)));
      canvas.drawRRect(body, _pen(const Color(0xFF20252E), 0.6));
      canvas.restore();
    case Held.brush:
      canvas.save();
      canvas.translate(p.right.dx - 3, p.right.dy);
      canvas.rotate(p.rightHand - math.pi);
      final stick = RRect.fromRectAndRadius(const Rect.fromLTRB(-20, -4.6, 7, -1.8), const Radius.circular(1.2));
      canvas.drawRRect(stick, _fill(const Color(0xFF4E9BB5)));
      canvas.drawRRect(stick, _pen(const Color(0xFF2B5C6E), 0.6));
      final hair = RRect.fromRectAndRadius(const Rect.fromLTRB(-19.6, -2, -11.6, 1.8), const Radius.circular(0.8));
      canvas.drawRRect(hair, _fill(Colors.white));
      canvas.drawRRect(hair, _pen(const Color(0xFF2B5C6E), 0.5));
      canvas.restore();
      if (p.act > 0.95) {
        // foam, where the brush is
        for (final (dx, dy, r) in const [(-20.0, 2.6, 2.2), (-16.0, 3.8, 1.7), (-23.4, 0.6, 1.6)]) {
          canvas.drawCircle(p.right + Offset(dx, dy), r, _fill(Colors.white));
          canvas.drawCircle(p.right + Offset(dx, dy), r, _pen(const Color(0xFF9CC3D4), 0.5));
        }
      }
    case Held.drum:
      const m = Offset(43, 86), skin = Color(0xFFFBEBCB), wood = Color(0xFFB8564B), ink = Color(0xFF5A2A26);
      canvas.drawPath(Path()..moveTo(31, 62)..quadraticBezierTo(33, 72, 32, 80), _pen(const Color(0xFF7A5536), 1.6));
      canvas.drawPath(Path()..moveTo(63, 61)..quadraticBezierTo(60, 72, 55, 80), _pen(const Color(0xFF7A5536), 1.6));
      final body = Path()
        ..moveTo(m.dx - 14, m.dy - 5)
        ..quadraticBezierTo(m.dx - 13, m.dy + 12, m.dx - 5, m.dy + 13)
        ..lineTo(m.dx + 5, m.dy + 13)
        ..quadraticBezierTo(m.dx + 13, m.dy + 12, m.dx + 14, m.dy - 5)
        ..close();
      canvas.drawPath(body, _fill(wood));
      canvas.drawPath(body, _pen(ink, 0.7));
      for (var i = -2; i <= 2; i++) {
        canvas.drawLine(m + Offset(i * 5.6, -1), m + Offset(i * 3.6, 11), _pen(const Color(0xFFF0C25A), 0.9));
      }
      final top = Rect.fromCenter(center: m + const Offset(0, -5), width: 28, height: 9);
      canvas.drawOval(top, _fill(skin));
      canvas.drawOval(top, _pen(ink, 0.8));
      final tip = m + Offset(5 + p.act * 2, -5.4 - p.act * 13);
      canvas.drawLine(p.right + const Offset(3, -1), tip, _pen(ink, 2.4));
      canvas.drawLine(p.right + const Offset(3, -1), tip, _pen(const Color(0xFFD9A35C), 1.4));
      canvas.drawCircle(tip, 1.9, _fill(const Color(0xFFD9A35C)));
      canvas.drawCircle(tip, 1.9, _pen(ink, 0.5));
      if (p.act < 0.2 && p.right.dx > 60) {
        for (final (x, y, a) in const [(-19.0, -10.0, 3.6), (0.0, -15.0, 4.71), (19.0, -10.0, 5.8)]) {
          canvas.drawLine(m + Offset(x, y), m + Offset(x, y) + Offset.fromDirection(a, 4), _pen(const Color(0xFFE2AC48), 1.2));
        }
      }
    case Held.iftar:
      final m = p.left + const Offset(9, 2);
      void date(Offset at) {
        final r = Rect.fromCenter(center: at, width: 6.2, height: 4.6);
        canvas.drawOval(r, _fill(const Color(0xFF7A4226)));
        canvas.drawOval(r, _pen(const Color(0xFF3B1D12), 0.5));
      }
      for (final (x, y) in const [(-6.0, -4.0), (0.0, -4.4), (6.0, -4.0), (-3.0, -7.6), (3.0, -7.6)]) {
        date(m + Offset(x, y));
      }
      final plate = Path()..moveTo(m.dx - 12, m.dy - 2.6)..lineTo(m.dx + 12, m.dy - 2.6)..quadraticBezierTo(m.dx + 8, m.dy + 4, m.dx, m.dy + 4)..quadraticBezierTo(m.dx - 8, m.dy + 4, m.dx - 12, m.dy - 2.6)..close();
      canvas.drawPath(plate, _fill(const Color(0xFFF4F8FA)));
      canvas.drawPath(plate, _pen(const Color(0xFF4F6F86), 0.7));
      if (p.act > 0.5) date(p.right + Offset.fromDirection(p.rightHand, 8));
    case Held.kahk:
      final m = Offset((p.left.dx + 66) / 2, p.left.dy - 1);
      const tin = Color(0xFF8E9AA6), ink = Color(0xFF7A4F24);
      final tray = Path()..addPolygon([m + const Offset(-19, -8), m + const Offset(19, -8), m + const Offset(22, 4), m + const Offset(-22, 4)], true);
      canvas.drawPath(tray, _fill(tin));
      canvas.drawPath(tray, _pen(const Color(0xFF4A5460), 0.8));
      for (var row = 0; row < 2; row++) {
        for (var i = 0; i < 4; i++) {
          final at = m + Offset((i - 1.5) * (9 + row * 1.0), -4.8 + row * 5.6), r = Rect.fromCenter(center: at, width: 8.2, height: 5.2);
          canvas.drawOval(r, _fill(const Color(0xFFE3B06A)));
          canvas.drawOval(r, _pen(ink, 0.6));
          canvas.drawOval(r.deflate(1.4), _fill(const Color(0xFFFFFDF6)));
          canvas.drawCircle(at, 0.7, _fill(ink));
        }
      }
      if (p.act > 0.5) {
        final from = p.right + Offset.fromDirection(p.rightHand, 8);
        for (var i = 0; i < 7; i++) {
          final fall = (i / 7 + p.breath * 3) % 1;
          canvas.drawCircle(from + Offset((i % 4 - 1.5) * 2.4 * (0.5 + fall), 2 + fall * 13), 0.9, _fill(Colors.white));
          canvas.drawCircle(from + Offset((i % 4 - 1.5) * 2.4 * (0.5 + fall), 2 + fall * 13), 0.9, _pen(const Color(0xFFB9AE97), 0.3));
        }
      }
    case Held.envelope:
      final at = p.right + Offset.fromDirection(p.rightHand, 9);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(p.rightHand + math.pi / 2 + p.act * 0.12);
      const green = Color(0xFF3F8A72), ink = Color(0xFF1F4A3D), gold = Color(0xFFF0C25A);
      const paper = Rect.fromLTRB(-11.5, -11, 11.5, 5);
      if (p.full > 0.02) {
        final note = Rect.fromLTRB(-9, -11 - p.full * 7, 9, -2);
        canvas.drawRect(note, _fill(const Color(0xFFCFE3B8)));
        canvas.drawRect(note, _pen(const Color(0xFF5E7D46), 0.6));
        canvas.drawCircle(Offset(0, -8 - p.full * 5), 2, _pen(const Color(0xFF5E7D46), 0.6));
      }
      canvas.drawRect(paper, _fill(green));
      canvas.drawRect(paper, _pen(ink, 0.8));
      canvas.drawPath(Path()..moveTo(-11.5, -11)..lineTo(0, -2)..lineTo(11.5, -11), _pen(ink, 0.7));
      canvas.drawCircle(const Offset(0, -2.4), 3, _fill(gold));
      canvas.drawCircle(const Offset(0, -2.4), 3, _pen(const Color(0xFF8E6420), 0.5));
      canvas.restore();
    case Held.clover:
      final at = p.right + Offset.fromDirection(p.rightHand, 5);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(p.rightHand + math.pi / 2 + p.act);
      const green = Color(0xFF6E9A5E), ink = Color(0xFF3D6138);
      for (var i = -2; i <= 2; i++) {
        final tip = Offset(i * 4.0, -13 - (2 - i.abs()) * 2.4);
        canvas.drawLine(const Offset(0, 6), tip, _pen(ink, 1));
        for (var k = 0; k < 3; k++) {
          final leaf = tip + Offset.fromDirection(-math.pi / 2 + (k - 1) * 1.5, 2.3);
          canvas.drawCircle(leaf, 2.1, _fill(i.isEven ? green : const Color(0xFF8DB171)));
          canvas.drawCircle(leaf, 2.1, _pen(ink, 0.4));
        }
      }
      canvas.drawLine(const Offset(-2.4, 0), const Offset(2.4, 0), _pen(const Color(0xFFB8564B), 1.8));
      canvas.restore();
    case Held.balloons:
      final hand = p.right + const Offset(0, -4);
      for (final (i, (dx, dy, col)) in const [(-12.0, -29.0, Color(0xFFD9706B)), (10.0, -31.0, Color(0xFFF0C25A)), (-1.0, -41.0, Color(0xFF5E9A82))].indexed) {
        final at = hand + Offset(dx + p.act * (2 + i), dy + (i - 1) * p.act);
        canvas.drawPath(Path()..moveTo(at.dx, at.dy + 9)..quadraticBezierTo(at.dx, hand.dy - 8, hand.dx, hand.dy), _pen(const Color(0xFF6A5548), 0.6));
        final r = Rect.fromCenter(center: at, width: 15, height: 18);
        canvas.drawOval(r, _fill(col));
        canvas.drawOval(r, _pen(const Color(0xFF5A3A36), 0.6));
        canvas.drawArc(r.deflate(3), math.pi, 1.1, false, _pen(const Color(0xBBFFFFFF), 1.2));
      }
    case Held.cat:
      const m = Offset(49, 84), fur = Color(0xFFE0934F), stripe = Color(0xFFA85F2E), ink = Color(0xFF6B3D1E);
      canvas.drawPath(Path()..moveTo(m.dx + 13, m.dy + 2)..quadraticBezierTo(m.dx + 22, m.dy + 6, m.dx + 18 + p.act * 2, m.dy + 15), _pen(ink, 5));
      canvas.drawPath(Path()..moveTo(m.dx + 13, m.dy + 2)..quadraticBezierTo(m.dx + 22, m.dy + 6, m.dx + 18 + p.act * 2, m.dy + 15), _pen(fur, 3.8));
      final body = Rect.fromCenter(center: m + const Offset(3, 0), width: 29, height: 17);
      canvas.drawOval(body, _fill(fur));
      canvas.drawOval(body, _pen(ink, 0.7));
      for (var i = 0; i < 3; i++) {
        canvas.drawLine(m + Offset(3.0 + i * 4.4, -7.6 + i * 0.5), m + Offset(4.0 + i * 4.4, -2.4), _pen(stripe, 1.5));
      }
      final h = m + const Offset(-12, -4);
      for (final x in const [-1.0, 1.0]) {
        final ear = Path()..addPolygon([h + Offset(x * 7, -2), h + Offset(x * 6, -10.4), h + Offset(x * 1.2, -6)], true);
        canvas.drawPath(ear, _fill(fur));
        canvas.drawPath(ear, _pen(ink, 0.6));
      }
      final face = Rect.fromCenter(center: h, width: 16.4, height: 13.6);
      canvas.drawOval(face, _fill(const Color(0xFFEBA768)));
      canvas.drawOval(face, _pen(ink, 0.7));
      for (final x in const [-1.0, 1.0]) {
        canvas.drawArc(Rect.fromCenter(center: h + Offset(x * 3.5, -0.4), width: 4.2, height: 3.4), 0.2, math.pi - 0.4, false, _pen(ink, 0.9));
      }
      canvas.drawCircle(h + const Offset(0, 2.2), 0.9, _fill(const Color(0xFFC05B5B)));
    case Held.money:
      const gold = Color(0xFFF0C25A), ink = Color(0xFF8E6420);
      void coin(Offset at, double h) {
        final r = Rect.fromCenter(center: at, width: 7.6, height: h);
        canvas.drawOval(r, _fill(gold));
        canvas.drawOval(r, _pen(ink, 0.7));
      }
      final n = (p.act * 5).floor(), drop = (p.act * 5) % 1;
      for (var i = 0; i <= n; i++) {
        coin(p.left + Offset(7, -4 - i * 1.9), 3.4);
      }
      final from = p.right + Offset.fromDirection(p.rightHand, 9);
      if (drop < 0.55) coin(from, 7.2);
      if (drop >= 0.55 && drop < 0.8 && n < 4) coin(Offset.lerp(from, p.left + Offset(7, -6 - n * 1.9), (drop - 0.55) * 4)!, 5);
    case Held.phone:
      final at = p.right + Offset.fromDirection(p.rightHand, 8);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(p.rightHand + math.pi / 2 + 0.15);
      final body = RRect.fromRectAndRadius(const Rect.fromLTRB(-5.4, -13, 5.4, 6), const Radius.circular(1.6));
      canvas.drawRRect(body, _fill(const Color(0xFF3D4654)));
      canvas.drawRRect(body, _pen(const Color(0xFF20252E), 0.6));
      canvas.drawCircle(const Offset(-2.2, -7.6), 0.9, _fill(const Color(0xFF8FA0B5)));
      canvas.restore();
    case Held.watch:
      final along = Offset.fromDirection(p.leftHand), at = p.left - along * 0.6, across = Offset(-along.dy, along.dx);
      canvas.drawLine(at + across * 3.6, at - across * 3.6, _pen(const Color(0xFF5B3A29), 2.4));
      canvas.drawCircle(at - across * 0.4, 2.7, _fill(const Color(0xFFFDF6E3)));
      canvas.drawCircle(at - across * 0.4, 2.7, _pen(const Color(0xFFB98A2F), 0.9));
      canvas.drawPath(Path()..moveTo(at.dx, at.dy - 2)..lineTo(at.dx, at.dy - 0.2)..lineTo(at.dx + 1.2, at.dy + 0.5), _pen(const Color(0xFF3A2A22), 0.5));
    case Held.lantern:
      final at = p.right + const Offset(6.6, -3);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(p.act);
      const brass = Color(0xFFC9973B), ink = Color(0xFF6E4A17);
      canvas.drawCircle(const Offset(0, 17), 17, Paint()..shader = const RadialGradient(colors: [Color(0xAAFFD973), Color(0x00FFD973)]).createShader(Rect.fromCircle(center: const Offset(0, 17), radius: 17)));
      canvas.drawLine(Offset.zero, const Offset(0, 7), _pen(ink, 0.8));
      final glass = Path()..addPolygon(const [Offset(-3.6, 11), Offset(3.6, 11), Offset(5.4, 17), Offset(3.6, 23), Offset(-3.6, 23), Offset(-5.4, 17)], true);
      canvas.drawPath(glass, _fill(const Color(0xFFFFE9A6)));
      canvas.drawPath(glass, _pen(ink, 0.6));
      canvas.drawLine(const Offset(0, 11), const Offset(0, 23), _pen(brass, 0.9));
      canvas.drawPath(Path()..addPolygon(const [Offset(-4.6, 11), Offset(0, 5.6), Offset(4.6, 11)], true), _fill(brass));
      canvas.drawPath(Path()..addPolygon(const [Offset(-4.6, 11), Offset(0, 5.6), Offset(4.6, 11)], true), _pen(ink, 0.6));
      canvas.drawLine(const Offset(-4.4, 24), const Offset(4.4, 24), _pen(brass, 2));
      canvas.restore();
    case Held.carried:
      _carriedLantern(canvas, p.right + Offset.fromDirection(p.rightHand, 6.5), p.act - p.lean, p.light);
    case Held.rug:
      canvas.save();
      canvas.translate(p.left.dx - 6, p.left.dy - 6);
      canvas.rotate(-1.15);
      const green = Color(0xFF2F8F6B), ink = Color(0xFF1E4A3A), gold = Color(0xFFE0A93B);
      final roll = RRect.fromRectAndRadius(const Rect.fromLTRB(-24, -7.5, 24, 7.5), const Radius.circular(5));
      canvas.drawRRect(roll, _fill(green));
      canvas.save();
      canvas.clipRRect(roll);
      canvas.drawRect(const Rect.fromLTRB(-24, 2.6, 24, 8), _fill(const Color(0xFF24705A)));
      for (final x in const [-17.0, -13.0, 15.0]) {
        canvas.drawLine(Offset(x, -8), Offset(x, 8), _pen(gold, 1.5));
      }
      canvas.restore();
      canvas.drawRRect(roll, _pen(ink, 0.8));
      final end = Rect.fromCenter(center: const Offset(23, 0), width: 8, height: 15);
      canvas.drawOval(end, _fill(const Color(0xFFFFF6E6)));
      canvas.drawOval(end, _pen(ink, 0.8));
      canvas.drawOval(Rect.fromCenter(center: const Offset(23, 0), width: 4, height: 8), _pen(green, 1.4));
      canvas.restore();
    case Held.jug:
      canvas.save();
      canvas.translate(p.right.dx - 6, p.right.dy + 1);
      canvas.rotate(-p.act * 0.55);
      const brass = Color(0xFFD9A441), ink = Color(0xFF6E4A17);
      final spout = _curveTo(const Offset(-5, 6), const Offset(-13, 4), const Offset(-13, -6));
      canvas.drawPath(spout, _pen(ink, 3.6));
      canvas.drawPath(spout, _pen(brass, 2.4));
      canvas.drawArc(const Rect.fromLTRB(1, -9, 12, 8), -1.5, 3.1, false, _pen(ink, 2));
      final body = Path()
        ..moveTo(-3, -10)
        ..lineTo(3, -10)
        ..quadraticBezierTo(3, -4, 7, 2)
        ..quadraticBezierTo(8, 11, 4, 12)
        ..lineTo(-4, 12)
        ..quadraticBezierTo(-8, 11, -7, 2)
        ..quadraticBezierTo(-3, -4, -3, -10)
        ..close();
      canvas.drawPath(body, _fill(brass));
      canvas.drawPath(body, _pen(ink, 0.8));
      canvas.drawLine(const Offset(-6, 4), const Offset(6, 4), _pen(const Color(0xFFF7D98C), 1.2));
      canvas.drawOval(const Rect.fromLTRB(-4, -12.5, 4, -9), _fill(const Color(0xFFF7D98C)));
      canvas.drawOval(const Rect.fromLTRB(-4, -12.5, 4, -9), _pen(ink, 0.7));
      canvas.restore();
      if (p.act > 0.6) {
        // from the spout's mouth, wherever the jug is tipped
        final a = -p.act * 0.55, from = p.right + const Offset(-6, 1) + Offset(-13 * math.cos(a) + 6 * math.sin(a), -13 * math.sin(a) - 6 * math.cos(a));
        final down = Offset(p.left.dx + 9, p.left.dy - 1);
        canvas.drawPath(_curveTo(from, Offset(down.dx, from.dy + 1), down), _pen(const Color(0xFF6FB4D6), 2.2));
        for (var i = 0; i < 4; i++) {
          final fall = (i / 4 + p.breath * 3) % 1;
          canvas.drawCircle(down + Offset(i * 3 - 5, 2 + fall * 12), 0.9, _fill(const Color(0xFF6FB4D6)));
        }
      }
    case Held.book:
      final m = (p.left + p.right) / 2 + const Offset(0, -4);
      canvas.drawPath(
          Path()
            ..moveTo(m.dx - 17, m.dy - 9)
            ..lineTo(m.dx + 17, m.dy - 9)
            ..lineTo(m.dx + 18, m.dy + 9)
            ..lineTo(m.dx - 18, m.dy + 9)
            ..close(),
          _fill(const Color(0xFF8E3B32)));
      for (final s in const [-1.0, 1.0]) {
        final page = Path()
          ..moveTo(m.dx, m.dy - 7.4)
          ..quadraticBezierTo(m.dx + s * 7, m.dy - 11.4, m.dx + s * 15.6, m.dy - 8.4)
          ..lineTo(m.dx + s * 16.4, m.dy + 7)
          ..quadraticBezierTo(m.dx + s * 7, m.dy + 4, m.dx, m.dy + 8)
          ..close();
        canvas.drawPath(page, _fill(const Color(0xFFFFFBF0)));
        canvas.drawPath(page, _pen(const Color(0xFF6B4A36), 0.5));
        for (var i = 0; i < 4; i++) {
          final y = m.dy - 5 + i * 3;
          canvas.drawPath(Path()..moveTo(m.dx + s * 2.4, y)..quadraticBezierTo(m.dx + s * 7, y - 2.6, m.dx + s * 13.4, y - 1), _pen(const Color(0xFFB9AE97), 0.45));
        }
      }
    case Held.notebook || Held.lapDesk:
      if (p.held == Held.lapDesk) {
        // a low table, its top just under the page, its short legs on the ground
        const wood = Color(0xFFB57A45), dark = Color(0xFF6B4A36);
        for (final x in const [30.0, 68.0]) {
          canvas.drawRect(Rect.fromLTWH(x, 98, 3.2, 5.5), _fill(Color.lerp(wood, dark, 0.35)!));
        }
        final top = RRect.fromRectAndRadius(const Rect.fromLTRB(25, 95.4, 76, 99.4), const Radius.circular(1.6));
        canvas.drawRRect(top, _fill(wood));
        canvas.drawRRect(top, _pen(dark, 0.6));
      }
      final page = Path()
        ..moveTo(35, 82)
        ..lineTo(66, 82)
        ..lineTo(69, 97)
        ..lineTo(32, 97)
        ..close();
      canvas.drawPath(page.shift(const Offset(0, 1.6)), _fill(const Color(0xFF2F4E6E)));
      canvas.drawPath(page, _fill(const Color(0xFFFFFBF0)));
      canvas.drawPath(page, _pen(const Color(0xFF6B4A36), 0.5));
      canvas.drawLine(const Offset(62, 82), const Offset(64.6, 97), _pen(const Color(0xFFE39A9A), 0.4));
      final row = (p.act * 3).floor();
      final tip = p.right - const Offset(10, -3.4);
      for (var i = 0; i <= row; i++) {
        final end = i < row ? 45.0 : tip.dx.clamp(45.0, 60.0);
        canvas.drawLine(Offset(60, 86.8 + i * 2.2), Offset(end, 86.8 + i * 2.2), _pen(const Color(0xFF2F4E6E), 0.5));
      }
      canvas.drawLine(tip, tip + const Offset(9, -10), _pen(const Color(0xFF3A2A22), 1.5));
      canvas.drawLine(tip, tip + const Offset(1.4, -1.6), _pen(const Color(0xFFD9A441), 1.2));
    case Held.laptop:
      // the lid stands up from the knees; seen from the other side, with a sticker
      const lid = Color(0xFF9AA6B1), edge = Color(0xFF4A5866);
      final back = Path()
        ..moveTo(34, 87.5)
        ..lineTo(66, 87.5)
        ..lineTo(64.5, 69)
        ..quadraticBezierTo(50, 67.5, 35.5, 69)
        ..close();
      canvas.drawPath(back, _fill(lid));
      canvas.drawPath(back, _pen(edge, 0.7));
      canvas.drawCircle(const Offset(50, 77.5), 2.6, _fill(const Color(0xFFF2C14E)));
      canvas.drawRect(const Rect.fromLTRB(31.5, 87.2, 68.5, 89.4), _fill(const Color(0xFF7D8A96)));
      canvas.drawRect(const Rect.fromLTRB(31.5, 87.2, 68.5, 89.4), _pen(edge, 0.6));
    case Held.dumbbells:
      for (final (hand, turn) in [(p.right, p.rightHand), (p.left, p.leftHand)]) {
        final at = hand + Offset.fromDirection(turn, 4.5);
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(turn + math.pi / 2);
        canvas.drawLine(const Offset(-5.5, 0), const Offset(5.5, 0), _pen(const Color(0xFF5B5F66), 1.6));
        for (final x in const [-5.6, 5.6]) {
          final disc = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(x, 0), width: 3.2, height: 7), const Radius.circular(1.2));
          canvas.drawRRect(disc, _fill(const Color(0xFF3F6E9E)));
          canvas.drawRRect(disc, _pen(const Color(0xFF233A55), 0.5));
        }
        canvas.restore();
      }
    case Held.key:
      final at = p.right + Offset.fromDirection(p.rightHand, 6);
      const brass = Color(0xFFD9A441), ink = Color(0xFF6E4A17);
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(p.rightHand + math.pi / 2 + p.act * 0.1);
      for (final (c, w) in const [(ink, 1.1), (brass, 0.0)]) {
        canvas.drawLine(const Offset(0, 0), const Offset(0, -18), _pen(c, 2.4 + w));
        canvas.drawLine(const Offset(0, -17), const Offset(4.6, -17), _pen(c, 2 + w));
        canvas.drawLine(const Offset(0, -13), const Offset(3.4, -13), _pen(c, 2 + w));
      }
      canvas.restore();
  }
}

/// The lantern [Held.carried]: brass and amber glass, like those on the room's wall.
void _carriedLantern(Canvas canvas, Offset at, double swing, double light) {
  const brass = Color(0xFFD49A3A), ink = Color(0xFF5E4017);
  Path poly(List<Offset> points) => Path()..addPolygon(points, true);
  void coloured(Path path, Color c) {
    final box = path.getBounds(), strokes = Path();
    canvas.drawPath(path, _fill(Color.lerp(c, Colors.white, 0.25)!));
    for (var x = box.left - box.height; x < box.right; x += 2.1) {
      strokes
        ..moveTo(x, box.bottom)
        ..lineTo(x + box.height * 0.8, box.top);
    }
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(strokes, _pen(c, 1.3));
    canvas.restore();
    canvas.drawPath(path, _pen(ink, 0.75));
  }

  canvas.save();
  canvas.translate(at.dx, at.dy);
  canvas.rotate(swing);
  canvas.scale(1.25);
  canvas.drawLine(Offset.zero, const Offset(0, 5), _pen(ink, 1));
  canvas.drawCircle(const Offset(0, 6), 1.5, _pen(ink, 0.9));
  coloured(
      Path()
        ..moveTo(-6, 13)
        ..quadraticBezierTo(-5, 8.4, 0, 7)
        ..quadraticBezierTo(5, 8.4, 6, 13)
        ..close(),
      brass);
  coloured(poly(const [Offset(-7, 13.4), Offset(7, 13.4), Offset(9, 20), Offset(6, 28), Offset(-6, 28), Offset(-9, 20)]), Color.lerp(const Color(0xFF9A927F), const Color(0xFFF2B84B), light)!);
  final pane = poly(const [Offset(-2.8, 14.4), Offset(2.8, 14.4), Offset(4.2, 20), Offset(2.6, 27), Offset(-2.6, 27), Offset(-4.2, 20)]);
  canvas.drawPath(pane, _fill(Color.lerp(const Color(0xFFCFC8BA), const Color(0xFFFFF1B8), light)!));
  canvas.drawPath(pane, _pen(const Color(0xFF8C6420), 0.6));
  if (light > 0.05) {
    for (final (k, c) in const [(1.0, Color(0xFFF08A3C)), (0.55, Color(0xFFFFE27A))]) {
      final u = k * light;
      canvas.drawPath(
          Path()
            ..moveTo(0, 25)
            ..quadraticBezierTo(-3 * u, 21.5, 0, 25 - 7.5 * u)
            ..quadraticBezierTo(3 * u, 21.5, 0, 25)
            ..close(),
          _fill(c));
    }
  }
  coloured(Path()..addRRect(RRect.fromLTRBR(-6.6, 28, 6.6, 31, const Radius.circular(1))), brass);
  canvas.restore();
}

/// Really walking: to the right as drawn, feet passing each other.
CoachPose poseStroll(double t) {
  final s = _sin(t, 2), c = math.cos(t * 2 * 2 * math.pi), late = _sin(t, 2, -0.05);
  return CoachPose()
    ..turn = 1.0
    ..lean = 0.055 + s * 0.012
    ..tilt = 0.03 + late * 0.02
    ..hop = c.abs() * 1.9
    ..right = Offset(75 + late * 9, 95 - late.abs() * 3)
    ..left = Offset(25 - late * 9, 95 - late.abs() * 3)
    ..rightElbow = Offset(78.5 + late * 3, 80)
    ..leftElbow = Offset(21.5 - late * 3, 80)
    ..rightHand = math.pi / 2 - late * 0.5
    ..leftHand = math.pi / 2 + late * 0.5
    ..leftFoot = Offset(4 + s * 8, -math.max(0.0, c) * 5.5)
    ..rightFoot = Offset(-2 - s * 8, -math.max(0.0, -c) * 5.5);
}

/// Shaken: it staggers, the head going round.
CoachPose poseDizzy(double t) {
  final s = _sin(t, 2), c = math.cos(t * 4 * math.pi);
  return CoachPose()
    ..turn = s * 0.9
    ..tilt = c * 0.2
    ..nod = 1 + s * 1.6
    ..lean = -s * 0.1
    ..right = Offset(84 + c * 2, 66 + s * 7)
    ..left = Offset(16 + c * 2, 66 - s * 7)
    ..rightElbow = Offset(80, 78 + s * 3)
    ..leftElbow = Offset(20, 78 - s * 3)
    ..rightHand = -0.2 + s * 0.3
    ..leftHand = math.pi + 0.2 + s * 0.3
    ..rightShape = Hand.open
    ..leftShape = Hand.open
    ..leftFoot = Offset(-4 + s * 3, -math.max(0.0, s) * 4)
    ..rightFoot = Offset(4 + s * 3, -math.max(0.0, -s) * 4);
}

/// Patted: leans its head into the finger, both hands on the heart.
CoachPose posePatted(double t) {
  final p = poseHug(0.5 + 0.06 * _sin(t, 1));
  final in_ = _hold(t, 0, 0.18, 0.86, 1), rub = _sin(t, 4) * in_;
  return p
    ..tilt = 0.17 * in_ + rub * 0.06
    ..turn = 0.25 * in_
    ..nod = 1.6 * in_
    ..lean = 0.03 * in_ + rub * 0.02
    ..hop = (_sin(t, 4, 0.2).abs()) * 1.2 * in_;
}
