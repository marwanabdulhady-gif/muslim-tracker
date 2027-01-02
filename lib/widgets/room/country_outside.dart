import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../logic/farm.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/room.dart';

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
  void put(Canvas g, String name, Offset at, {int frame = 0, double k = 1, bool flip = false, double turn = 0, Color? light, double alpha = 1}) {
    final p = _parts[name]!, image = _of(name, frame.clamp(0, p.frames - 1));
    final pen = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(0, 0, 0, alpha);
    if (light != null) pen.colorFilter = ColorFilter.mode(light, BlendMode.modulate);
    final from = Offset.zero & Size(image.width.toDouble(), image.height.toDouble());
    if (k == 1 && !flip && turn == 0) return g.drawImageRect(image, from, p.box.shift(at), pen);
    g
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(turn)
      ..scale(flip ? -k : k, k)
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
typedef Touched = Map<String, int>;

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
  final int page; // ten a second
  final bool calm; // nothing moves
  final Touched touched;
  final Farm? farm; // the land; null and it's only grass
  final FarmArrival? arrival;
  final bool rtl;
  const CountryOutside({this.farm, this.arrival, this.rtl = true, required this.art, required this.layer, required this.night, required this.page, this.open = 0, this.calm = false, this.touched = const {}});

  /// Whether anything in [layer] moves by itself.
  static bool lives(CountryLayer layer) => layer == CountryLayer.house || layer == CountryLayer.lane || layer == CountryLayer.near;

  static const tower = Offset(44, 236), donkey = Offset(344, 330), wheel = Offset(84, 366), ducks = Offset(168, 454), mosque = Offset(197, 184);
  static final cat = outAt(9.9, 4.6, 0.9);

  /// 0 to 1 over [pages] since [name] was touched, or nothing.
  double? _since(String name, int pages) {
    final from = touched[name];
    if (from == null || calm) return null;
    final t = (page - from) / pages;
    return t >= 0 && t < 1 ? t : null;
  }

  int _loop(int pages, int n, [double by = 0]) => calm ? 0 : ((page / pages + by) * n).floor() % n;
  double _bump(String name, int pages) => math.sin((_since(name, pages) ?? 0) * math.pi);

  @override
  void paint(Canvas g, Size size) {
    g
      ..save()
      ..scale(size.width / outSize.width);
    final light = night < 0.02 ? null : Color.lerp(Colors.white, const Color(0xFF8D94C2), night)!;
    void put(String name, Offset at, {int frame = 0, double k = 1, bool flip = false, double turn = 0, double alpha = 1}) => art.put(g, name, at, frame: frame, k: k, flip: flip, turn: turn, light: light, alpha: alpha);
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
        put('palm', const Offset(108, 200));
        put('palmlow', const Offset(286, 196));
        put('tree', const Offset(346, 246));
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
          art.put(g, 'lampout', outAt(5.15, 4.15, 3.9), frame: night > 0.3 ? 1 : 0, alpha: walls);
        }
        put('bench', Offset.zero);
        if (roofs > 0) {
          for (final (name, high) in const [('wingroof', 22.0), ('terrace', 30.0), ('roof', 40.0)]) {
            put(name, Offset(0, -high * part(0, 0.62)), alpha: roofs);
          }
        }
        put('jarout', outAt(11.9, 1.6));
        final awake = _since('cat', 30);
        awake == null ? put('catout', cat, frame: _loop(36, 6)) : put('catoutup', cat, frame: _loop(14, 6));
        put('oven', outAt(2.4, 10.9));
        put('kanoon', outAt(7.6, 9.6));
        art.put(g, 'flame', outAt(7.6, 10.3, 0.05), frame: _loop(8, 4));
        put('kettle', outAt(8.2, 9.6, 0.9));
        put('walls', Offset.zero);
        put('gate', Offset.zero, frame: 1);
        _smoke(g, outAt(2.4, 10.9, 1.25) - const Offset(0, 28), 0.1);
        _smoke(g, outAt(8.2, 9.6, 0.9) - const Offset(0, 18), 0.5);
        if (night > 0.1) art.put(g, 'lit', Offset.zero, frame: open > 0.4 ? 1 : 0, alpha: night);
      case CountryLayer.farm:
        _land(put);
      case CountryLayer.lane:
        put('wheelbed', wheel);
        // an eighth of a turn in six pages, faster for a moment when it's touched
        final quick = _since('wheel', 36);
        put('wheel', wheel, frame: calm ? 0 : (quick == null ? page ~/ 4 : page) % 6);
        put('wheelfront', wheel);
        final sway = calm ? 0.0 : math.sin(page / 19) * 3;
        put('duck', ducks + Offset(-20 + sway, -8), frame: (_bump('ducks', 14) * 2).round(), k: 0.95);
        put('duck', ducks + Offset(16 + sway * 0.7, 12), frame: (_bump('ducks', 22) * 2).round(), k: 0.85);
        put('donkey', donkey, frame: _since('donkey', 12) != null ? (_bump('donkey', 12) * 2).round() : (_loop(52, 14) == 9 ? 1 : 0));
        _things(g, put);
      case CountryLayer.near:
        put('reeds', const Offset(20, 420), turn: calm ? 0 : math.sin(page / 23) * 0.02);
        _flock(put);
    }
    g.restore();
  }

  /// The days' beds, and the trees in their places.
  void _land(void Function(String, Offset, {int frame, double k, bool flip, double turn, double alpha}) put) {
    final f = farm;
    if (f == null) return;
    for (final d in f.days) {
      final at = FarmPlaces.bed(d.week, d.day, rtl), grown = d.grown;
      if (grown == null) {
        put('fallow', at);
        continue;
      }
      put('bed', at);
      put('day', at, frame: FarmPlaces.stage(grown), k: const [0.9, 0.94, 1.0, 0.95][(d.week * 7 + d.day) % 4]);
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
        put('step', at, frame: f.ready ? 3 : (f.grown * 3).floor().clamp(f.done > 0 ? 1 : 0, 2), k: k);
      } else if (fresh) {
        // the bed is there, and the tree comes up out of it
        put('stepbed', at, k: k);
        final up = coming!.part(0, 0.42);
        if (up > 0.02) put(name, at, k: k * up);
      } else {
        put(name, at, k: k);
      }
    }
  }

  /// What the steps brought, in colour, and the next one in pencil.
  void _things(Canvas g, void Function(String, Offset, {int frame, double k, bool flip, double turn, double alpha}) put) {
    final f = farm;
    if (f == null) return;
    final next = f.next;
    for (final t in const [FarmThing.pots, FarmThing.hens, FarmThing.goat, FarmThing.scarecrow, FarmThing.bridge, FarmThing.hives, FarmThing.boat]) {
      final at = FarmPlaces.thing(t) + (t == FarmThing.boat && !calm ? Offset(math.sin(page / 17) * 2, math.sin(page / 11) * 0.8) : Offset.zero);
      if (arrival?.thing == t) {
        final on = ((arrival!.t - 0.45) / 0.4).clamp(0.0, 1.0), box = art.boxOf('thing_${t.name}').shift(at);
        if (on < 1) put('pencil_${t.name}', at);
        g
          ..save()
          ..clipRect(Rect.fromLTRB(box.left, box.bottom - box.height * Curves.easeInOut.transform(on), box.right, box.bottom));
        put('thing_${t.name}', at);
        g.restore();
      } else if (f.has(t)) {
        put('thing_${t.name}', at);
      } else if (next == t) {
        put('pencil_${t.name}', at);
      }
    }
  }

  void _smoke(Canvas g, Offset at, double by) {
    if (calm) return;
    for (var i = 0; i < 3; i++) {
      final p = (page / 38 + i / 3 + by) % 1, a = math.sin(p * math.pi) * 0.5;
      final x = at.dx + math.sin(p * 5 + i * 2) * 4, y = at.dy - p * 30;
      g.drawPath(
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 5, y - 4, x, y - 9),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 2.2
            ..color = const Color(0xFFFFFDF6).withValues(alpha: a));
    }
  }

  /// The tower's pigeons, out when they're called.
  void _flock(void Function(String, Offset, {int frame, double k, bool flip, double turn, double alpha}) put) {
    final p = _since('tower', 44);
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
