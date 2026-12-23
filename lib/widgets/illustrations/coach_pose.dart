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

enum Hand { rest, open, grip, point }

enum Held {
  nothing,
  glass,
  water,
  phone,
  lantern,
  watch,
  book(behind: true),
  notebook(behind: true),
  key(behind: true);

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
  double act = 0; // what the held thing does: tipping, or how far the pen got

  // Only seen when the whole coach is drawn.
  bool sits = false; // cross-legged on the floor
  Offset leftFoot = Offset.zero, rightFoot = Offset.zero; // moved from where they stand; up is negative

  /// Weight on both feet in turn, [by] units off the ground, [step] from -1 to 1.
  void tread(double step, double by, [double apart = 0]) {
    leftFoot = Offset(-apart, -math.max(0.0, step) * by);
    rightFoot = Offset(apart, -math.max(0.0, -step) * by);
  }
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

/// A glass of water, and lighter for it.
CoachPose poseWater(double t) => poseTea(t)
  ..sits = false
  ..held = Held.water;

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

// ------------------------------------------------------------------- things

Paint _fill(Color c) => Paint()..color = c;
Paint _pen(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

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
      final glass = Path()
        ..moveTo(-3.2, -6)
        ..quadraticBezierTo(-2, -1, -2.8, 4.8)
        ..quadraticBezierTo(0, 5.8, 2.8, 4.8)
        ..quadraticBezierTo(2, -1, 3.2, -6)
        ..close();
      canvas.drawPath(glass, _fill(const Color(0xCCFDF6EA)));
      canvas.save();
      canvas.clipPath(glass);
      canvas.drawRect(const Rect.fromLTRB(-5, -3.2, 5, 7), _fill(water ? const Color(0xFFA9D8EC) : const Color(0xFFC9682F)));
      canvas.drawRect(const Rect.fromLTRB(0.8, -3.2, 5, 7), _fill(water ? const Color(0xFF83C0DC) : const Color(0xFFA64E22)));
      canvas.drawLine(const Offset(-1.6, -4.8), const Offset(-1.3, 3), _pen(const Color(0x99FFFFFF), 0.7));
      canvas.restore();
      canvas.drawPath(glass, _pen(const Color(0xFF6A5548), 0.5));
      canvas.restore();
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
    case Held.notebook:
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
