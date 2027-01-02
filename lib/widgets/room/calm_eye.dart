import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../illustrations/flipbook.dart';

/// The eye, moved by a finger: it goes with it, glides on a little once it is
/// let go, and comes softly to rest at the edges. Two fingers bring things
/// nearer. It only ever moves pictures that are already drawn.
class CalmEye extends ChangeNotifier {
  CalmEye(TickerProvider by) {
    _run = by.createTicker(_tick);
  }
  late final Ticker _run;

  /// How far it has been moved, and how near it is.
  Offset at = Offset.zero;
  double zoom = 1;

  /// How far it may go at this [zoom], and how near.
  Rect Function(double zoom) reach = (_) => Rect.zero;
  double nearest = 1.6;
  double homing = 7; // how fast it goes back
  static const _farthest = 0.72; // pinched away from: it's let go of there

  /// Where it rests, and comes back to: unmoved, unless it's told otherwise.
  (Offset, double) Function()? rest;
  (Offset, double) get _rest => rest?.call() ?? (Offset.zero, 1.0);
  bool _moved = false; // by a finger, since it was last at rest

  Offset _speed = Offset.zero;
  double _from = 1;
  Duration _last = Duration.zero;
  bool _homing = false;
  /// Pinched away from where it already saw the whole of it.
  bool get away => zoom < 0.86 && _from < 1.08;
  bool get isHome => (at, zoom) == _rest;

  void _home() {
    final (home, near) = _rest;
    at = home;
    zoom = near;
  }

  /// What it looks at has changed its size: resting, it stays on it.
  void keep() {
    if (_moved || _run.isActive) return;
    _home();
    notifyListeners();
  }

  void hold() {
    _run.stop();
    _homing = false;
    _speed = Offset.zero;
    _from = zoom;
    _moved = true;
  }

  /// [by] in the eye's own steps, and [pinch] since the fingers came down.
  void move(Offset by, [double pinch = 1]) {
    final z = _from * pinch;
    // past the nearest or the farthest it still gives, but less and less
    zoom = (z > nearest ? nearest + (z - nearest) * 0.3 : z < 1 ? 1 - (1 - z) * 0.7 : z).clamp(_farthest, nearest * 1.2);
    final r = reach(math.max(1, zoom));
    double soft(double v, double d, double low, double high) => v + (v + d < low && d < 0 || v + d > high && d > 0 ? d * 0.3 : d);
    at = Offset(soft(at.dx, by.dx, r.left, r.right), soft(at.dy, by.dy, r.top, r.bottom));
    notifyListeners();
  }

  /// Let go at [speed], in its own steps a second. With [home] it goes back to
  /// where it was before it was touched.
  void free(Offset speed, {bool home = false, bool still = false}) {
    _speed = speed.distance > 900 ? speed / speed.distance * 900 : speed;
    _homing = home;
    if (still) return _settle();
    _last = Duration.zero;
    if (!_run.isActive) _run.start();
  }

  void goHome({bool still = false}) => isHome ? null : free(Offset.zero, home: true, still: still);

  /// At once, when something else takes the eye over from here.
  void reset() {
    _run.stop();
    _home();
    _moved = false;
    _speed = Offset.zero;
  }

  void _settle() {
    _run.stop();
    if (_homing) _moved = false;
    final (home, near) = _rest;
    zoom = _homing ? near : zoom.clamp(1.0, nearest);
    at = _homing ? home : _inside(at);
    notifyListeners();
  }

  Offset _inside(Offset o) {
    final r = reach(zoom.clamp(1.0, nearest));
    return Offset(o.dx.clamp(r.left, r.right), o.dy.clamp(r.top, r.bottom));
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.5);
    _last = now;
    if (dt == 0) return;
    // the glide, a little under a second of it; the same however often the screen is drawn
    const ease = 4.2;
    final left = math.exp(-dt * ease);
    at += _speed * ((1 - left) / ease);
    _speed *= left;
    final (home, near) = _rest;
    final to = _homing ? home : _inside(at), z = _homing ? near : zoom.clamp(1.0, nearest);
    final pull = 1 - math.exp(-dt * (_homing ? homing : 9));
    if (to != at) _speed *= math.exp(-dt * 10);
    at += (to - at) * pull;
    zoom += (z - zoom) * pull;
    if (_speed.distance < 3 && (to - at).distance < 0.15 && (z - zoom).abs() < 0.001) return _settle();
    notifyListeners();
  }

  @override
  void dispose() {
    _run.dispose();
    super.dispose();
  }
}

/// A breath of movement in what's seen while nobody touches it: a few points
/// over many seconds, less for what's far. The flipbook turns it, so it rests
/// with the other drawings when the phone is left alone or animations are off.
class EyeDrift extends StatelessWidget {
  final double depth; // 0 as far as the sky, 1 where the house stands
  final double by;
  final Widget child;
  const EyeDrift({super.key, this.depth = 1, this.by = 1, required this.child});

  static Offset of(int beat) => Offset(math.sin(beat * 2 * math.pi / 30 / 15) * 4.5, math.sin(beat * 2 * math.pi / 30 / 21) * 2);

  @override
  Widget build(BuildContext context) => FlipMove(
        smooth: true,
        move: (beat) {
          final o = of(beat) * depth * by;
          return Matrix4.translationValues(o.dx, o.dy, 0);
        },
        child: child,
      );
}
