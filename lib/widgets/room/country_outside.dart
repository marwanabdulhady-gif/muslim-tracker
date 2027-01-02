import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../logic/farm.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/room.dart';
import 'country_life.dart';

/// The country house's pictures, each drawn once and kept while it is seen.
class CountryArt {
  final double scale; // pixels to a point of [outSize]
  CountryArt(this.scale);
  final _made = <(String, int), ui.Image>{};
  static final _parts = {for (final p in countryParts) p.name: p};

  ui.Image _of(String name, int frame) => _made[(name, frame)] ??= _draw(_parts[name]!, _parts[name]!.frames == 1 ? 0 : frame / (_parts[name]!.frames - 1));

  ui.Image _draw(CountryPart p, double t) {
    final k = const {'sky', 'night'}.contains(p.name) ? math.min(scale, 1.5) : scale, recorder = ui.PictureRecorder(), g = Canvas(recorder);
    g
      ..scale(k)
      ..translate(-p.box.left, -p.box.top);
    p.draw(g, CrayonCanvas(g, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), t);
    final picture = recorder.endRecording(), image = picture.toImageSync((p.box.width * k).ceil(), (p.box.height * k).ceil());
    picture.dispose();
    return image;
  }

  Rect boxOf(String name) => _parts[name]!.box;

  /// Puts [name] with its foot at [at], on its page [frame].
  void put(Canvas g, String name, Offset at, {int frame = 0, double k = 1, bool flip = false, double face = 1, double turn = 0, Color? light, double alpha = 1}) {
    final p = _parts[name]!, image = _of(name, frame.clamp(0, p.frames - 1));
    final pen = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, alpha);
    if (light != null) pen.colorFilter = ColorFilter.mode(light, BlendMode.modulate);
    final from = Offset.zero & Size(image.width.toDouble(), image.height.toDouble());
    if (k == 1 && !flip && turn == 0 && face == 1) return g.drawImageRect(image, from, p.box.shift(at), pen);
    g
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn)
      ..scale((flip ? -k : k) * (face.abs() < 0.12 ? (face < 0 ? -0.12 : 0.12) : face), k)
      ..drawImageRect(image, from, p.box, pen)
      ..restore();
  }

  void dispose() {
    for (final i in _made.values) {
      i.dispose();
    }
    _made.clear();
  }
}

/// What of it is put down: from the sky to the reeds at the near bank. Each
/// moves by its own [depth] when the eye moves.
enum CountryLayer {
  sky(0.3),
  far(0.66),
  behind(0.9),
  yard(1), // the ground, the back of the house and what isn't a room in it
  upper(1), // the floor of the room upstairs
  house(1), // over the rooms: the cut walls, and the walls and roofs that go
  farm(1), // the beds and the trees of the land
  lane(1),
  near(1.1);

  final double depth;
  const CountryLayer(this.depth);
}

/// What was touched outside, and the page it was touched on.
typedef Touched = Map<String, double>;

/// Something new on the land as it comes: the last step's tree, and [thing]
/// with it, over [t] from 0 to 1.
@immutable
class FarmArrival {
  final FarmThing? thing;
  final double t;
  const FarmArrival(this.t, [this.thing]);
  double part(double from, double to) => Curves.easeOutBack.transform(((t - from) / (to - from)).clamp(0.0, 1.0));
}

/// One layer of the country house from outside.
class CountryOutside extends CustomPainter {
  final CountryArt art;
  final CountryLayer layer;
  final double night, open; // the house: 0 shut, 1 open in front
  final double page; // ten a second, and what's between them
  final bool calm; // nothing moves
  final Touched touched;
  final Farm? farm; // the land; null and it's only grass
  final FarmArrival? arrival;
  final bool rtl;
  const CountryOutside({this.farm, this.arrival, this.rtl = true, required this.art, required this.layer, required this.night, required this.page, this.open = 0, this.calm = false, this.touched = const {}});

  /// Whether anything in [layer] moves by itself.
  static bool lives(CountryLayer layer) => layer.index >= CountryLayer.house.index || layer == CountryLayer.behind;

  /// Whether it goes somewhere, and is seen at every beat; what only stirs in
  /// the breeze is enough at every page.
  static bool goes(CountryLayer layer) => layer == CountryLayer.lane;

  static const tower = Offset(44, 236), donkey = Offset(344, 330), wheel = Offset(84, 366), ducks = Offset(168, 454), mosque = Offset(197, 184);

  /// How long each goes on after it's touched, in pages.
  static const lasts = {'cat': 30, 'wheel': 40, 'ducks': 26, 'donkey': 24, 'tower': 44, 'hens': 16, 'goat': 24, 'boat': 40, 'scarecrow': 60, 'hives': 40, 'fire': 24};
  static final cat = outAt(9.9, 4.6, 0.9);

  /// 0 to 1 over [pages] since [name] was touched, or nothing.
  double? _since(String name) {
    final from = touched[name];
    if (from == null || calm) return null;
    final t = (page - from) / lasts[name]!;
    return t >= 0 && t < 1 ? t : null;
  }

  int _loop(int pages, int n, [double by = 0]) => calm ? 0 : ((page / pages + by) * n).floor() % n;
  double _bump(String name, [int times = 1]) => math.sin((_since(name) ?? 0) * math.pi * times).abs();

  /// The time it lives by: none while nothing moves.
  double get _t => calm ? 0 : page;

  /// Everything by the house that answers a touch, and where it is now.
  static List<(String, Rect)> things(Farm? farm, double t) {
    Rect round(Offset o, double w, double h) => Rect.fromCenter(center: o, width: w, height: h);
    bool has(FarmThing f) => farm?.has(f) ?? false;
    return [
      ('cat', round(cat - const Offset(0, 6), 36, 28)),
      ('wheel', round(wheel, 92, 96)),
      for (var i = 0; i < 2; i++) ('ducks', round(CountryLife.duck(i, t).at - const Offset(0, 4), 48, 40)),
      ('donkey', round(donkey - const Offset(0, 14), 76, 56)),
      ('tower', const Rect.fromLTRB(8, 86, 80, 240)),
      if (has(FarmThing.hens)) ...[for (var i = 0; i < 2; i++) ('hens', round(CountryLife.hen(i, t).at - const Offset(0, 8), 44, 40)), ('hens', round(FarmPlaces.thing(FarmThing.hens) - const Offset(8, 10), 60, 44))],
      if (has(FarmThing.goat)) ('goat', round(FarmPlaces.thing(FarmThing.goat) - const Offset(10, 14), 100, 62)),
      if (has(FarmThing.boat)) ('boat', round(FarmPlaces.thing(FarmThing.boat) - const Offset(0, 24), 64, 80)),
      if (has(FarmThing.scarecrow)) ('scarecrow', round(FarmPlaces.thing(FarmThing.scarecrow) - const Offset(0, 32), 50, 66)),
      if (has(FarmThing.hives)) ('hives', round(FarmPlaces.thing(FarmThing.hives) - const Offset(0, 12), 64, 52)),
      ('fire', round(outAt(7.8, 9.9) - const Offset(0, 10), 54, 44)),
    ];
  }

  @override
  void paint(Canvas g, Size size) {
    g
      ..save()
      ..scale(size.width / outSize.width);
    final light = night < 0.02 ? null : Color.lerp(Colors.white, const Color(0xFF8D94C2), night)!;
    void put(String name, Offset at, {int frame = 0, double k = 1, bool flip = false, double turn = 0, double face = 1, double alpha = 1}) => art.put(g, name, at, frame: frame, k: k, flip: flip, face: face, turn: turn, light: light, alpha: alpha);
    final t = _t;
    switch (layer) {
      case CountryLayer.sky:
        if (night < 1) put('sky', Offset.zero);
        if (night > 0) art.put(g, 'night', Offset.zero, alpha: night);
        art.put(g, night > 0.5 ? 'moon' : 'sun', const Offset(318, -52));
      case CountryLayer.far:
        put('far', Offset.zero);
      case CountryLayer.behind:
        put('mosque', mosque, frame: night > 0.3 ? 1 : 0);
        put('tower', tower);
        put('palm', const Offset(108, 200), turn: CountryLife.breeze(t, 108) * 0.014);
        put('palmlow', const Offset(286, 196), turn: CountryLife.breeze(t, 286) * 0.016);
        put('tree', const Offset(346, 246), turn: CountryLife.breeze(t, 346) * 0.009);
      case CountryLayer.yard:
        put('yard', Offset.zero);
        put('base', Offset.zero);
        if (open > 0) put('within', Offset.zero);
      case CountryLayer.upper:
        if (open > 0) put('upper', Offset.zero);
      case CountryLayer.house:
        if (open > 0) put('cut', Offset.zero);
        // the roofs are lifted off first, and then the near walls are gone
        double part(double from, double to) => Curves.easeInOut.transform(((open - from) / (to - from)).clamp(0.0, 1.0));
        final walls = 1 - part(0.34, 0.86), roofs = 1 - part(0.14, 0.62);
        if (walls > 0) {
          put('front', Offset.zero, alpha: walls);
          if (open < 0.34) put('door', Offset.zero, frame: (open / 0.3 * 4).round());
          put('shutup', Offset.zero, frame: 3, alpha: walls);
          art.put(g, 'lampout', outAt(5.15, 4.15, 3.9), frame: night > 0.3 ? 1 : 0, alpha: walls, turn: math.sin(t / 11) * 0.05 * math.min(1, t / 20));
        }
        put('bench', Offset.zero);
        if (roofs > 0) {
          for (final (name, high) in const [('wingroof', 22.0), ('terrace', 30.0), ('roof', 40.0)]) {
            put(name, Offset(0, -high * part(0, 0.62)), alpha: roofs);
          }
        }
        put('jarout', outAt(11.9, 1.6));
        final awake = _since('cat'), fire = _bump('fire');
        awake == null ? put('catout', cat, frame: _loop(36, 6)) : put('catoutup', cat, frame: _loop(14, 6));
        put('oven', outAt(2.4, 10.9));
        put('kanoon', outAt(7.6, 9.6));
        art.put(g, 'flame', outAt(7.6, 10.3, 0.05), frame: _loop(8, 4), k: 1 + fire * 0.45);
        put('kettle', outAt(8.2, 9.6, 0.9));
        put('walls', Offset.zero);
        put('gate', Offset.zero, frame: 1);
        _smoke(g, outAt(2.4, 10.9, 1.25) - const Offset(0, 28), 0.1);
        _smoke(g, outAt(8.2, 9.6, 0.9) - const Offset(0, 18), 0.5, 1 + fire * 1.2);
        if (night > 0.1) art.put(g, 'lit', Offset.zero, frame: open > 0.4 ? 1 : 0, alpha: night);
      case CountryLayer.farm:
        _land(put);
      case CountryLayer.lane:
        _water(g, put);
        _wheel(g, put);
        for (var i = 0; i < 2; i++) {
          final d = CountryLife.duck(i, t), splash = _since('ducks');
          if (splash != null) put('ring', d.at + const Offset(0, 4), k: 0.5 + splash * 1.1, alpha: 1 - splash);
          put('duck', d.at, frame: (math.max(d.head, _bump('ducks', 2)) * 2).round(), k: i == 0 ? 0.95 : 0.85, face: d.face);
        }
        _donkey(put);
        _things(g, put);
      case CountryLayer.near:
        put('reeds', const Offset(20, 420), turn: CountryLife.breeze(t, 20) * 0.045);
        _flock(put);
    }
    g.restore();
  }

  /// The days' beds, and the trees in their places.
  void _land(void Function(String, Offset, {int frame, double k, bool flip, double face, double turn, double alpha}) put) {
    final f = farm;
    if (f == null) return;
    for (final d in f.days) {
      final at = FarmPlaces.bed(d.week, d.day, rtl), grown = d.grown;
      if (grown == null) {
        put('fallow', at);
        continue;
      }
      put('bed', at);
      put('day', at, frame: FarmPlaces.stage(grown), k: const [0.9, 0.94, 1.0, 0.95][(d.week * 7 + d.day) % 4], turn: CountryLife.breeze(_t, at.dx + at.dy * 0.4) * 0.055);
    }
    final coming = arrival, last = f.trees.length - 1;
    final all = [
      for (final (i, tree) in f.trees.indexed) (FarmPlaces.tree(i), 'tree_${tree.name}', coming != null && i == last),
      for (final (i, tree) in f.plans.indexed) (FarmPlaces.tree(i, plan: true), 'tree_${tree.name}', false),
      if (f.step != null) (FarmPlaces.tree(f.trees.length), 'step', false),
    ]..sort((a, b) => a.$1.$1.dy.compareTo(b.$1.$1.dy));
    for (final ((at, k), name, fresh) in all) {
      if (name == 'step') {
        put('stepbed', at, k: k);
        put('step', at, frame: f.ready ? 3 : (f.grown * 3).floor().clamp(f.done > 0 ? 1 : 0, 2), k: k, turn: CountryLife.breeze(_t, at.dx) * 0.05);
      } else if (fresh) {
        // the bed is there, and the tree comes up out of it
        put('stepbed', at, k: k);
        final up = coming!.part(0, 0.42);
        if (up > 0.02) put(name, at, k: k * up);
      } else {
        put(name, at, k: k, turn: CountryLife.breeze(_t, at.dx) * 0.016);
      }
    }
  }

  /// What the steps brought, in colour, and the next one in pencil.
  void _things(Canvas g, void Function(String, Offset, {int frame, double k, bool flip, double face, double turn, double alpha}) put) {
    final f = farm;
    if (f == null) return;
    final next = f.next;
    for (final t in const [FarmThing.pots, FarmThing.hens, FarmThing.goat, FarmThing.scarecrow, FarmThing.bridge, FarmThing.hives, FarmThing.boat]) {
      final at = FarmPlaces.thing(t);
      if (arrival?.thing == t) {
        final on = ((arrival!.t - 0.45) / 0.4).clamp(0.0, 1.0), box = art.boxOf('thing_${t.name}').shift(at);
        if (on < 1) put('pencil_${t.name}', at);
        g
          ..save()
          ..clipRect(Rect.fromLTRB(box.left, box.bottom - box.height * Curves.easeInOut.transform(on), box.right, box.bottom));
        put('thing_${t.name}', at);
        g.restore();
      } else if (f.has(t)) {
        _living(g, put, t, at);
      } else if (next == t) {
        put('pencil_${t.name}', at);
      }
    }
  }

  /// The canal going by: lines it makes on its way, and the sun on it.
  void _water(Canvas g, void Function(String, Offset, {int frame, double k, bool flip, double face, double turn, double alpha}) put) {
    final t = _t;
    g
      ..save()
      ..clipPath(FarmPlaces.canal);
    const n = 20;
    for (var i = 0; i < n; i++) {
      // each goes a part of the way, and comes up again further back
      final life = (t / 95 + i * 0.382) % 1, u = ((i + 0.5) / n + (life - 0.5) * 0.1).clamp(0.0, 1.0);
      final (at, way) = CountryLife.water(u, math.sin(i * 2.4) * 0.62);
      put('ripple', at, turn: way, k: 0.55 + (i * 7 % 5) * 0.11, alpha: math.sin(life * math.pi) * 0.9);
    }
    if (night < 0.6) {
      for (var i = 0; i < 12; i++) {
        final shine = math.sin(t / 9 + i * 2.1) * 3 - 2; // most of the time none
        if (shine <= 0) continue;
        put('glint', CountryLife.water((i + 0.3) / 12, math.cos(i * 3.7) * 0.6).$1, k: 0.6 + shine * 0.4, alpha: shine * (1 - night));
      }
    }
    g.restore();
  }

  /// الساقية: round it goes, its pots come up full, and pour.
  void _wheel(Canvas g, void Function(String, Offset, {int frame, double k, bool flip, double face, double turn, double alpha}) put) {
    const pot = math.pi / 4;
    final turn = CountryLife.wheel(_t, _since('wheel'));
    put('wheelbed', wheel);
    put('wheelback', wheel);
    for (var i = 0; i < 8; i++) {
      final a = i * pot - turn, up = math.cos(a - 0.1) < 0; // on its way up, and a little past the top
      put('wheelpot', wheel + wheelPot(a), frame: up ? 1 : 0, turn: -a + 0.5);
    }
    if (!calm) {
      // what the last pot up pours, and what the next one spills
      final part = (turn / pot + 0.25) % 1;
      for (var i = 0; i < 4; i++) {
        final f = (part * 1.6 - i * 0.13) / 0.9;
        if (f > 0 && f < 1) put('drop', wheel + Offset(8 + f * 7 + i, -36 + f * f * 30), alpha: 1 - f * 0.3, k: 1.1 - i * 0.12);
      }
      final spill = (part + 0.45) % 1;
      put('drop', wheel + Offset(-33 + spill * 2, -8 + spill * spill * 34), k: 0.7, alpha: 1 - spill);
    }
    g
      ..save()
      ..translate(wheel.dx, wheel.dy)
      ..transform(wheelTurned(turn).storage);
    put('wheelspokes', Offset.zero);
    g.restore();
    put('wheelfront', wheel);
  }

  void _donkey(void Function(String, Offset, {int frame, double k, bool flip, double face, double turn, double alpha}) put) {
    final d = CountryLife.donkey(_t), brays = _bump('donkey');
    _hung(put, 'donkeytail', donkey, donkeyTail, d.tail * 0.5 + _bump('donkey', 3) * 0.4);
    put('donkeybody', donkey);
    _hung(put, 'donkeyhead', donkey, donkeyNeck, d.head + brays * 0.3, frame: d.blink && brays == 0 ? 4 : (math.max(d.ear, _bump('donkey', 3)).clamp(0.0, 1.0) * 3).round());
  }

  /// [name], which stands at [foot], turned round [pin] of it.
  void _hung(void Function(String, Offset, {int frame, double k, bool flip, double face, double turn, double alpha}) put, String name, Offset foot, Offset pin, double turn, {int frame = 0, bool flip = false}) {
    final p = flip ? Offset(-pin.dx, pin.dy) : pin, cos = math.cos(turn), sin = math.sin(turn);
    put(name, foot + p - Offset(p.dx * cos - p.dy * sin, p.dx * sin + p.dy * cos), frame: frame, turn: turn, flip: flip);
  }

  /// One of the things that came, as it lives.
  void _living(Canvas g, void Function(String, Offset, {int frame, double k, bool flip, double face, double turn, double alpha}) put, FarmThing thing, Offset at) {
    final t = _t;
    switch (thing) {
      case FarmThing.hens:
        put('coop', at);
        // whoever is further down the page stands in front
        final flock = [for (var i = 0; i < 2; i++) ('hen', i, CountryLife.hen(i, t)), for (var i = 0; i < 3; i++) ('chick', i, CountryLife.chick(i, t))]..sort((a, b) => a.$3.at.dy.compareTo(b.$3.at.dy));
        final fright = _bump('hens', 2) * 6;
        for (final (name, i, p) in flock) {
          name == 'hen'
              ? put('hen', p.at - Offset(0, fright * (i == 0 ? 1 : 0.7)), frame: p.step >= 0 || fright > 1 ? 4 + ((p.step < 0 ? t * 0.9 : p.step)).floor() % 3 : (p.head * 3).round(), k: i == 0 ? 0.92 : 0.82, face: p.face)
              : put('chick', p.at - Offset(0, fright * 0.5), frame: p.head.round(), face: p.face);
        }
      case FarmThing.goat:
        final (high, far) = CountryLife.kid(t);
        final woken = _bump('goat'), down = CountryLife.goat(t) * (1 - woken), hop = math.max(high, _bump('goat', 3) * 7);
        put('tuft', at + const Offset(-22, -1));
        put('goatbody', at + goatAt);
        final neck = goatNeck * 1.06;
        _hung(put, 'goathead', at + goatAt + Offset(-1.5, 4) * down, neck, down * -1.25 + woken * 0.12);
        final kid = at + kidAt + Offset(-far * 9, far * 3 - hop);
        put('kidbody', kid, flip: true, turn: hop * -0.012);
        _hung(put, 'kidhead', kid, goatNeck * 0.6, math.sin(t / 19) * 0.08 * math.min(1, t / 20) - hop * 0.02, flip: true);
      case FarmThing.boat:
        final (o, lean, full) = CountryLife.boat(t);
        final rock = _since('boat');
        put('boat', o, frame: (full * 7).round(), turn: lean + (rock == null ? 0 : math.sin(rock * math.pi * 6) * (1 - rock) * 0.13));
      case FarmThing.scarecrow:
        final gust = CountryLife.breeze(t, at.dx), off = _since('scarecrow');
        put('scarecrow', at, frame: (gust.abs() * 5).round().clamp(0, 5), turn: gust * 0.02);
        // the sparrow goes once round the land, and comes back
        final arm = at + scarecrowArm;
        if (off == null) {
          final hop = CountryLife.round(t, 140, 60);
          put('sparrow', arm + Offset(0, hop < 8 ? -math.sin(hop / 8 * math.pi) * 3 : 0));
        } else {
          final a = off * 2 * math.pi, o = Offset(-math.sin(a) * 70, -math.sin(off * math.pi) * 74 - math.sin(a * 2) * 9);
          put('sparrow', arm + o, frame: 1 + _loop(4, 2), face: off < 0.25 || off > 0.75 ? -1 : 1);
        }
      case FarmThing.hives:
        put('hives', at);
        final cross = _bump('hives');
        for (var i = 0; i < 3; i++) {
          put('bee', CountryLife.bee(i, t, 1 + cross * 4), frame: _loop(3, 2, i * 0.5));
        }
      case _:
        put('thing_${thing.name}', at);
    }
  }

  void _smoke(Canvas g, Offset at, double by, [double much = 1]) {
    if (calm) return;
    for (var i = 0; i < 3; i++) {
      final p = (page / 38 + i / 3 + by) % 1, a = math.sin(p * math.pi) * 0.5;
      final x = at.dx + math.sin(p * 5 + i * 2) * 4, y = at.dy - p * 30 * much;
      g.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 5, y - 4, x, y - 9),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 2.2 * much
            ..color = const Color(0xFFFFFDF6).withValues(alpha: a));
    }
  }

  /// The tower's pigeons, out when they're called.
  void _flock(void Function(String, Offset, {int frame, double k, bool flip, double face, double turn, double alpha}) put) {
    // called, or by themselves, once in a while
    final self = CountryLife.round(_t, 720, 260), p = _since('tower') ?? (self > 0 && self < 52 ? self / 52 : null);
    if (p == null) return;
    for (var i = 0; i < 5; i++) {
      final t = (p * 1.3 - i * 0.06).clamp(0.0, 1.0);
      if (t <= 0 || t >= 1) continue;
      put('pigeon', Offset(44 + t * 400, 104 - math.sin(t * 2.7) * (80 + i * 15)), frame: _loop(5, 4, i * 0.2), k: 0.8);
    }
  }

  @override
  bool shouldRepaint(CountryOutside old) => old.art != art || old.layer != layer || old.night != night || old.open != open || old.farm != farm || old.arrival != arrival || old.rtl != rtl || (lives(layer) && (old.page != page || old.calm != calm));
}

/// As much of the country and its land as [crop] of it, standing still.
class FarmStill extends CustomPainter {
  final Farm farm;
  final Rect crop;
  final double night;
  final bool rtl;
  const FarmStill(this.farm, this.crop, {this.night = 0, this.rtl = true});

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / crop.width, art = CountryArt(3);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..scale(k)
      ..translate(-crop.left, -crop.top);
    for (final layer in CountryLayer.values) {
      CountryOutside(art: art, layer: layer, night: night, page: 0, calm: true, farm: farm, rtl: rtl).paint(canvas, outSize);
    }
    canvas.restore();
    art.dispose();
  }

  @override
  bool shouldRepaint(FarmStill old) => old.farm != farm || old.crop != crop || old.night != night || old.rtl != rtl;
}
