import 'dart:math' as math;
import 'dart:ui';

import '../illustrations/room.dart' show FarmPlaces;
import '../../logic/farm.dart';

/// How one of the living stands at a moment: where its foot is, which way it
/// looks (1 right, -1 left, and between them while it turns), and what it does.
typedef Pose = ({Offset at, double face, double head, double step});

/// The slow life of the yard and the land, worked out from the time alone, in
/// pages: ten to a second. At 0 everything is as it's drawn when it stands
/// still, and nothing ever jumps. Each has a rhythm of its own, so that there
/// is always something and never everything.
abstract final class CountryLife {
  static double _ease(double t) {
    final u = t.clamp(0.0, 1.0);
    return u * u * (3 - 2 * u);
  }

  /// Up over [up] pages from [from], held, and down again by [to]; 0 outside.
  static double swell(double t, double from, double to, [double up = 6]) => _ease((t - from) / up) * (1 - _ease((t - to + up) / up));

  /// Where in its round of [loop] pages it is, [late] by some.
  static double round(double t, double loop, [double late = 0]) => t - late < 0 ? 0 : (t - late) % loop;

  /// Along [stops], each a time and a place, and round again: it walks between
  /// two that differ, and is busy with its head where it stays.
  static Pose _way(List<(double, Offset)> stops, double loop, double t, {required double first, required double head}) {
    final u = round(t, loop);
    var i = 0;
    while (i < stops.length - 2 && u >= stops[i + 1].$1) {
      i++;
    }
    final (a, from) = stops[i];
    final (b, to) = stops[i + 1];
    final p = _ease((u - a) / (b - a)), walks = from != to && u < b;
    // it looks where it last went, and turns as it sets off
    double way(int k) {
      for (var j = k; j >= 0; j--) {
        final d = stops[j + 1].$2.dx - stops[j].$2.dx;
        if (d != 0) return d.sign;
      }
      return first;
    }

    final now = way(i), was = i == 0 ? first : way(i - 1), turned = _ease((u - a) / 5);
    return (at: Offset.lerp(from, to, p)!, face: lerpDouble(was, now, turned)!, head: walks ? 0 : _pecks(u - a, b - a) * head, step: walks && p > 0.01 && p < 0.99 ? u * 0.9 : -1);
  }

  /// Two or three short nods, a look round, and again.
  static double _pecks(double t, double long) {
    if (t < 8 || t > long - 8) return 0;
    final u = (t - 8) % 34;
    return u > 21 ? 0 : math.pow(math.sin(u / 7 * math.pi).abs(), 0.7).toDouble();
  }

  // ------------------------------------------------------------- the hens

  static const _coop = Offset(222, 428);
  static const henHome = [Offset(18, -1), Offset(-22, 9)];
  static const chickHome = [Offset(36, 1), Offset(30, 10), Offset(11, 11)];

  static Pose hen(int i, double t) {
    final p = i == 0
        ? _way(const [(0, Offset(18, -1)), (55, Offset(18, -1)), (82, Offset(36, 13)), (150, Offset(36, 13)), (190, Offset(6, 20)), (252, Offset(6, 20)), (276, Offset(18, -1)), (330, Offset(18, -1))], 330, t, first: 1, head: 1)
        : _way(const [(0, Offset(-22, 9)), (118, Offset(-22, 9)), (142, Offset(-8, 17)), (214, Offset(-8, 17)), (240, Offset(-22, 9)), (390, Offset(-22, 9))], 390, t, first: -1, head: 1);
    return (at: _coop + p.at, face: p.face, head: p.head, step: p.step);
  }

  /// The chicks run after the first hen, a little behind, one after the other.
  static Pose chick(int i, double t) {
    final h = hen(0, t - 7 - i * 5), on = h.step >= 0, runs = ((h.at - hen(0, t - 8 - i * 5).at).distance * 2).clamp(0.0, 1.0);
    return (at: h.at - henHome[0] + chickHome[i] - Offset(0, math.sin(t * 1.3 + i * 2).abs() * 2.2 * runs), face: h.face, head: on ? 0 : hen(0, t - 11 - i * 9).head, step: h.step);
  }

  // ------------------------------------------------------------- the ducks

  /// The middle of the canal and half its width, down to where it leaves the
  /// picture.
  static final List<(Offset, Offset)> _canal = () {
    Path way(Offset from, List<(Offset, Offset)> to) {
      final p = Path()..moveTo(from.dx, from.dy);
      for (final (c, o) in to) {
        p.quadraticBezierTo(c.dx, c.dy, o.dx, o.dy);
      }
      return p;
    }

    final a = way(FarmPlaces.farBank.$1, FarmPlaces.farBank.$2).computeMetrics().first, b = way(FarmPlaces.nearBank.$1, FarmPlaces.nearBank.$2).computeMetrics().first;
    return [
      for (var i = 0; i <= 90; i++)
        if ((a.getTangentForOffset(a.length * i / 90)!.position, b.getTangentForOffset(b.length * i / 90)!.position) case (final p, final q)) ((p + q) / 2, (p - q) / 2),
    ];
  }();

  /// A place on the water: [u] from where it comes in to where it goes, and
  /// [v] across it, from -1 to 1; and the way the water goes there.
  static (Offset, double) water(double u, double v) {
    final x = (u.clamp(0.0, 1.0)) * 90, i = math.min(x.floor(), 89), f = x - i;
    final (m, h) = _canal[i];
    final (m2, h2) = _canal[i + 1];
    final slope = _canal[math.min(90, i + 2)].$1 - _canal[math.max(0, i - 1)].$1;
    return (Offset.lerp(m, m2, f)! + Offset.lerp(h, h2, f)! * v, slope.direction);
  }

  static (double, double) _onWater(Offset o) {
    var best = (0.0, 0.0), near = double.infinity;
    for (var i = 0; i <= 360; i++) {
      final m = water(i / 360, 0).$1, d = (m - o).distance;
      if (d < near) {
        near = d;
        final h = water(i / 360, 1).$1 - m;
        best = (i / 360, ((o - m).dx * h.dx + (o - m).dy * h.dy) / (h.distanceSquared));
      }
    }
    return best;
  }

  static final _ducksHome = [for (final o in const [Offset(148, 446), Offset(184, 466)]) _onWater(o)];

  /// Down with the water, a rest, round, up against it, and home.
  static Pose duck(int i, double t) {
    final (u0, v0) = _ducksHome[i];
    final u = round(t, 640, 12 + i * 16.0), paddle = math.sin(t / 7 + i * 2) * 0.5 * math.min(1, t / 20);
    const down = 0.105, up = -0.06;
    final to = down * (_ease((u - 30) / 170) - _ease((u - 268) / 220)) + up * (_ease((u - 268) / 220) - _ease((u - 540) / 90));
    final back = _ease((u - 252) / 12) - _ease((u - 528) / 12), at = water(u0 + to, v0 + math.sin(u / 640 * 2 * math.pi) * 0.1).$1;
    final dips = swell(u, 212, 226, 5) + swell(u, 234, 246, 5) + swell(u, 500, 516, 5);
    return (at: at + Offset(0, paddle), face: 1 - 2 * back, head: dips, step: -1);
  }

  /// The boat on its rope: where it is, how far it leans and how full its sail.
  static (Offset, double, double) boat(double t) => (FarmPlaces.thing(FarmThing.boat) + Offset(math.sin(t / 21) * 2.6, math.sin(t / 13) * 1), math.sin(t / 16) * 0.035, 0.5 - math.cos(t / 27) * 0.5);

  // ------------------------------------------------------------ the others

  /// The donkey: its head, in turns; its ear, and its tail, flicked.
  static ({double head, double ear, double tail, bool blink}) donkey(double t) {
    final u = round(t, 230, 20), w = round(t, 97, 31);
    return (
      head: swell(u, 60, 118, 12) * 0.16 - swell(u, 160, 205, 12) * 0.1,
      ear: (w < 12 ? math.sin(w / 12 * math.pi * 2).abs() : 0) + swell(u, 60, 118, 12) * 0.4,
      tail: u > 128 && u < 158 ? math.sin((u - 128) / 30 * math.pi * 4) * swell(u, 128, 158, 8) : 0,
      blink: u % 43 > 41,
    );
  }

  /// The goat: how far its head is down in the grass, and its chewing.
  static double goat(double t) {
    final u = round(t, 260, 15), down = swell(u, 30, 172, 16);
    return down + (down > 0.98 ? math.sin(u * 0.75) * 0.05 : 0);
  }

  /// The kid's two hops now and then: how high, and how far it has gone.
  static (double, double) kid(double t) {
    final u = round(t, 190, 70), there = u > 20 && u < 45, back = u > 120 && u < 145;
    final on = there ? (u - 20) / 25 : back ? (u - 120) / 25 : 0.0;
    final far = _ease((u - 20) / 25) - _ease((u - 120) / 25);
    return (math.sin(on * 2 * math.pi).abs() * 7, far);
  }

  static Offset bee(int i, double t, [double far = 1]) {
    const home = [Offset(-20, -24), Offset(20, -28), Offset(-12, -33)];
    final k = t / (17 + i * 4);
    return FarmPlaces.thing(FarmThing.hives) + home[i] + (Offset(math.sin(k * 2.1 + i) - math.sin(i.toDouble()), math.sin(k * 3.3 + i * 2) - math.sin(i * 2.0)) * (6 + far * 5));
  }

  /// The wheel's turn, from 0 up: once round in 15 seconds, and once more over
  /// four for whoever touches it ([since], 0 to 1).
  static double wheel(double t, [double? since]) => t / 150 * 2 * math.pi + (since == null ? 0 : _ease(since) * 2 * math.pi);

  /// A breeze over the land, from one side to the other: how far what stands at
  /// [x] leans.
  static double breeze(double t, double x) => math.sin(t / 15 - x * 0.021) * (0.6 + 0.4 * math.sin(t / 61 + 1)) * math.min(1, t / 20);
}
