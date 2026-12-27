import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../logic/ambience.dart';
import '../../logic/garden.dart';
import '../../logic/seasonal_resolver.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/flipbook.dart';
import '../illustrations/garden_plants.dart';
import '../illustrations/sheep_pet.dart';
import '../sky/page_scene.dart' show RoomStill;

/// The seat under the coloured-glass window, looking out on the garden: where
/// the notebook is read and written. The hour, the season and one breeze run
/// through all of it.
class WindowSeat extends StatefulWidget {
  static const _w = 390.0, _h = 470.0, _sill = 400.0;

  final Ambience around;

  /// The coach on the seat, about 285 wide.
  final Widget coach;

  /// How much of it shows above the notebook.
  final double seen;

  /// Turns the eye a little, to either side: what is far moves less.
  final double lean;
  final VoidCallback? onCoach;

  /// The window, tapped; with the box its [pane] is in.
  final ValueChanged<BuildContext>? onWindow;
  final String? windowLabel;

  /// The user's own garden, if they have one.
  final GardenGlimpse? garden;
  const WindowSeat({super.key, required this.around, required this.coach, required this.seen, this.garden, this.windowLabel, this.lean = 0, this.onWindow, this.onCoach});

  /// The clear glass beside the coach, from the top left round.
  static const pane = [Offset(221, 134), Offset(346, 134), Offset(346, 304), Offset(221, 304)];

  @override
  State<WindowSeat> createState() => _WindowSeatState();
}

class _WindowSeatState extends State<WindowSeat> with FlipbookState {
  final _box = GlobalKey();

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final z = box.maxWidth / WindowSeat._w, around = widget.around;
        final up = math.min(0.0, widget.seen - WindowSeat._sill * z);
        final dots = (z * MediaQuery.devicePixelRatioOf(context)).clamp(1.0, 4.0);
        const size = Size(WindowSeat._w, WindowSeat._h);
        Widget still(_Layer layer) => Positioned.fill(child: RoomStill(size: size, scale: dots, painter: _WindowPainter(layer, around, garden: widget.garden)));
        Widget moving(_Layer layer) => Positioned.fill(
              child: RepaintBoundary(
                child: AnimatedBuilder(animation: page, builder: (context, _) => CustomPaint(painter: _WindowPainter(layer, around, t: page.value * 0.1 * around.pace, lean: widget.lean, garden: widget.garden))),
              ),
            );
        return ColoredBox(
          color: _WindowPainter.seat(around.light.stars),
          child: Stack(clipBehavior: Clip.hardEdge, children: [
            Positioned(
              left: 0,
              top: up,
              width: box.maxWidth,
              height: WindowSeat._h * z,
              child: FittedBox(
                child: SizedBox.fromSize(
                  key: _box,
                  size: size,
                  child: Stack(clipBehavior: Clip.none, children: [
                    still(_Layer.far),
                    moving(_Layer.garden),
                    if (around.sheep) Positioned(left: 236, top: 252, child: SheepPet(around: around, scale: 0.6)),
                    still(_Layer.glass),
                    moving(_Layer.near),
                    if (widget.onWindow case final open?) Positioned(left: 180, top: 130, width: 190, height: 200, child: Semantics(button: true, label: widget.windowLabel, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => open(_box.currentContext!)))),
                    Positioned(left: -28 - widget.lean, top: 128, child: GestureDetector(onTap: widget.onCoach, child: widget.coach)),
                  ]),
                ),
              ),
            ),
          ]),
        );
      });
}

enum _Layer { far, garden, glass, near }

class _WindowPainter extends CustomPainter {
  final _Layer layer;
  final Ambience around;
  final double t, lean;
  final GardenGlimpse? garden;
  const _WindowPainter(this.layer, this.around, {this.garden, this.t = 0, this.lean = 0});

  static const _l = 62.0, _r = 372.0, _sill = 356.0, _spring = 128.0, _lead = Color(0xFF5B2F3E), _gold = Color(0xFFF2C14B);
  static const _panes = [Color(0xFFF2A81D), Color(0xFFE2486B), Color(0xFF2FA7A0), Color(0xFF3C6FD1)];
  static final _arch = Path()
    ..moveTo(_l, _sill)
    ..lineTo(_l, _spring)
    ..arcToPoint(const Offset(_r, _spring), radius: const Radius.circular(155))
    ..lineTo(_r, _sill)
    ..close();

  static Color seat(double night) => Color.lerp(const Color(0xFF3557A8), const Color(0xFF1F2B66), night)!;

  double get _night => around.light.stars;
  Color _at(Color day, Color dusk) => Color.lerp(day, dusk, _night)!;

  @override
  void paint(Canvas canvas, Size size) {
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF2B2440), hand: layer == _Layer.garden || layer == _Layer.near ? (t * 3).floor() % 3 : 0);
    switch (layer) {
      case _Layer.far:
        _far(canvas, c, size);
      case _Layer.garden:
        canvas.clipPath(_arch);
        _garden(canvas, c);
      case _Layer.glass:
        _glass(canvas, c, size);
      case _Layer.near:
        _near(canvas, c);
    }
  }

  void _far(Canvas canvas, CrayonCanvas c, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = _at(const Color(0xFF2F8A8C), const Color(0xFF1D4460)));
    final pen = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1.2;
    for (var x = -size.height; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height * 0.8, 0), pen);
    }
    c.drawPath(_arch, strokeP(_gold, 20));
    canvas.save();
    canvas.clipPath(_arch);
    final light = around.light, vivid = _at(const Color(0xFF58B4DC), const Color(0xFF14204F)), warm = _at(const Color(0xFFFFE08A), const Color(0xFF5A4A92));
    canvas.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color.lerp(vivid, light.skyTop, 0.45)!, Color.lerp(warm, light.skyLow, 0.55)!]).createShader(const Rect.fromLTRB(0, 60, 390, 300)));
    if (_night > 0.3) {
      final rnd = math.Random(4), extra = around.ramadan || around.season == SeasonalEvent.lastTenNights ? 34 : 20;
      for (var i = 0; i < extra; i++) {
        canvas.drawCircle(Offset(_l + rnd.nextDouble() * 310, 134 + rnd.nextDouble() * 90), 0.8 + rnd.nextDouble(), Paint()..color = const Color(0xFFFFF3C4).withValues(alpha: _night * (0.4 + rnd.nextDouble() * 0.6)));
      }
    }
    // the sun or the moon, on its way across what can be seen of the sky
    final v = light.sun ?? light.moon ?? 0.5, orb = Offset(330 - 210 * v, 236 - 84 * math.sin(v * math.pi)), sun = light.sun != null;
    canvas.drawCircle(
        orb,
        46,
        Paint()
          ..color = const Color(0x66FFF3B0)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16));
    if (sun) {
      c.drawCircle(orb, 21, fillP(const Color(0xFFFFC928)));
    } else {
      final moon = Path()..addOval(Rect.fromCircle(center: orb, radius: 19));
      c.drawPath(around.feast.sheep != null || around.ramadan ? Path.combine(PathOperation.difference, moon, Path()..addOval(Rect.fromCircle(center: orb + const Offset(9, -5), radius: 17))) : moon, fillP(const Color(0xFFFDF2C8)));
    }
    // minarets and a dome, far off
    final far = Color.lerp(_at(const Color(0xFF7FA9C9), const Color(0xFF2C3570)), light.skyLow, 0.2)!;
    c
      ..drawPath(Path()..addPolygon(const [Offset(196, 262), Offset(196, 196), Offset(200, 190), Offset(200, 176), Offset(204, 164), Offset(208, 176), Offset(208, 190), Offset(212, 196), Offset(212, 262)], true), fillP(far))
      ..drawPath(
          Path()
            ..moveTo(220, 262)
            ..lineTo(220, 236)
            ..quadraticBezierTo(222, 212, 245, 206)
            ..quadraticBezierTo(268, 212, 270, 236)
            ..lineTo(270, 262)
            ..close(),
          fillP(far))
      ..drawPath(Path()..addPolygon(const [Offset(120, 262), Offset(120, 226), Offset(150, 226), Offset(150, 238), Offset(196, 238), Offset(196, 262)], true), fillP(Color.lerp(far, Colors.white, 0.12)!));
    canvas.restore();
  }

  void _garden(Canvas canvas, CrayonCanvas c) {
    // warm where the sun is, cool in their shade; one breeze through all
    void tree(double x, double base, double high, double wide, double depth, int seed, Color leaf, double soft) {
      final rnd = math.Random(seed), gust = math.sin(t * 0.9 - x * 0.012) + 0.4 * math.sin(t * 2.1 - x * 0.02);
      canvas.save();
      canvas.translate(lean * depth, 0);
      final sway = gust * soft;
      c.drawPath(
          Path()
            ..moveTo(x - 5, base)
            ..quadraticBezierTo(x - 3, base - high * 0.4, x + sway * 0.5 - 2, base - high * 0.62)
            ..lineTo(x + sway * 0.5 + 3, base - high * 0.62)
            ..quadraticBezierTo(x + 4, base - high * 0.4, x + 7, base)
            ..close(),
          fillP(_at(const Color(0xFF7A5238), const Color(0xFF30284F))));
      final blobs = [for (var i = 0; i < 12; i++) (math.pi * 2 * rnd.nextDouble(), math.sqrt(rnd.nextDouble()), 0.75 + rnd.nextDouble() * 0.5)]..sort((a, b) => math.sin(b.$1).compareTo(math.sin(a.$1)));
      for (final (an, d, k) in blobs) {
        final dy = math.sin(an) * d, dx = math.cos(an) * d, sun = ((dx - dy) / 2 + 0.5).clamp(0.0, 1.0);
        final o = Offset(x + dx * wide * 0.5 + sway * (1.1 - dy), base - high * 0.78 + dy * high * 0.27);
        final col = Color.lerp(Color.lerp(leaf, const Color(0xFF1E5C78), 0.45), Color.lerp(leaf, const Color(0xFFFFE15A), 0.45), sun)!;
        c.drawPath(Path()..addOval(Rect.fromCenter(center: o, width: wide * 0.42 * k, height: wide * 0.36 * k)), fillP(_at(col, Color.lerp(col, const Color(0xFF1A2458), 0.72)!)));
      }
      canvas.restore();
    }

    final (a, b, d) = switch (around.weather) {
      Weather.autumn => (const Color(0xFFE0A03C), const Color(0xFFD9713A), const Color(0xFF9FA84A)),
      Weather.winter => (const Color(0xFF5E9C86), const Color(0xFF7FA98A), const Color(0xFF3F8A78)),
      Weather.spring => (const Color(0xFF6DB06B), const Color(0xFFE8A2B4), const Color(0xFF4FA06A)),
      Weather.summer => (const Color(0xFF4FA06A), const Color(0xFF6DB06B), const Color(0xFF3F9A72)),
    };
    tree(96, 300, 105, 74, 0.6, 3, a, 2.2);
    tree(166, 296, 78, 58, 0.6, 8, b, 2.6);
    if (garden?.trees.isEmpty ?? true) tree(332, 304, 128, 84, 0.7, 5, d, 2.0);
    c.drawPath(
        Path()
          ..moveTo(30, 300)
          ..quadraticBezierTo(150, 278, 260, 296)
          ..quadraticBezierTo(330, 304, 400, 288)
          ..lineTo(400, 380)
          ..lineTo(30, 380)
          ..close(),
        fillP(_at(around.weather == Weather.autumn ? const Color(0xFFB9BE5E) : const Color(0xFF7CC26B), const Color(0xFF27497A))));
    canvas.save();
    canvas.translate(lean, 0);
    if (garden case final g?) _planted(canvas, c, g);
    for (var i = 0; i < (garden == null ? 17 : 0); i++) {
      final x = 60.0 + i * 20, y = 330 + (i * 37 % 19).toDouble(), s = math.sin(t * 1.5 - x * 0.02) * 2.6;
      c
        ..drawLine(Offset(x, y + 16), Offset(x + s, y), strokeP(_at(const Color(0xFF2F7F56), const Color(0xFF1D3A62)), 1.8))
        ..drawCircle(Offset(x + s, y - 1), 4.6, fillP(_at(const [Color(0xFFE2486B), Color(0xFFFFC928), Color(0xFFF7F2FF), Color(0xFF8E62C9)][i % 4], const Color(0xFF9C8CD8))));
    }
    canvas.restore();
    // fireflies after dark, a bird or two by day
    if (_night > 0.4) {
      for (var i = 0; i < 6; i++) {
        final p = Offset(100 + i * 44 + math.sin(t * 0.5 + i * 2) * 16, 292 + math.cos(t * 0.4 + i) * 18), glow = 0.5 + 0.5 * math.sin(t * 1.7 + i * 1.3);
        canvas.drawCircle(p, 5, Paint()..color = const Color(0xFFFFE48A).withValues(alpha: 0.22 * glow));
        canvas.drawCircle(p, 1.7, Paint()..color = const Color(0xFFFFF3B0).withValues(alpha: 0.4 + 0.6 * glow));
      }
    } else {
      for (var i = 0; i < 2; i++) {
        final u = (t * 0.028 + i * 0.13) % 1.0, p = Offset(40 + 360 * u, 178 + i * 12 + math.sin(t * 0.7 + i) * 6), flap = math.sin(t * 7 + i) * 3;
        c.drawPath(
            Path()
              ..moveTo(p.dx - 7, p.dy - flap)
              ..quadraticBezierTo(p.dx - 3, p.dy - 3, p.dx, p.dy)
              ..quadraticBezierTo(p.dx + 3, p.dy - 3, p.dx + 7, p.dy - flap),
            strokeP(const Color(0xFF35506B), 1.6));
      }
    }
  }

  /// The user's own: the trees that stay, and the week's beds with today's in
  /// front, all where the coach leaves them to be seen.
  void _planted(Canvas canvas, CrayonCanvas c, GardenGlimpse g) {
    final bounds = Offset.zero & const Size(WindowSeat._w, WindowSeat._h);
    if (_night > 0.02) canvas.saveLayer(bounds, Paint()..colorFilter = ColorFilter.mode(Color.lerp(Colors.white, gardenNight, _night)!, BlendMode.modulate));
    double sway(double x) => math.sin(t * 0.9 - x * 0.012);
    for (final (i, kind) in g.trees.indexed) {
      final x = const [322.0, 236.0, 280.0][i];
      drawGardenTree(c, Offset(x, 294), 92, kind, sway: sway(x));
    }
    void day(double? grown, Offset at, double size) {
      drawBed(c, at, size * 0.62);
      if (grown != null) drawDayPlant(c, at, size, grown, sway: sway(at.dx));
    }

    for (var i = 0; i < g.week.length - 1; i++) {
      day(g.week[i], Offset(212.0 + i * 25, i.isEven ? 304 : 300), 30);
    }
    if (g.week.isNotEmpty) day(g.week.last ?? 0, const Offset(303, 340), 62);
    if (_night > 0.02) canvas.restore();
  }

  void _glass(Canvas canvas, CrayonCanvas c, Size size) {
    canvas.save();
    canvas.clipPath(_arch);
    const mid = Offset(217, 128);
    canvas.save();
    canvas.clipRect(const Rect.fromLTRB(0, -60, 400, 128));
    for (var i = 0; i < 9; i++) {
      final a = math.pi + i * math.pi / 9, b = a + math.pi / 9;
      for (final (k, r0, r1) in const [(0, 34.0, 78.0), (1, 78.0, 116.0), (2, 116.0, 156.0)]) {
        final p = Path()
          ..moveTo(mid.dx + math.cos(a) * r0, mid.dy + math.sin(a) * r0)
          ..lineTo(mid.dx + math.cos(a) * r1, mid.dy + math.sin(a) * r1)
          ..quadraticBezierTo(mid.dx + math.cos((a + b) / 2) * (r1 + 9), mid.dy + math.sin((a + b) / 2) * (r1 + 9), mid.dx + math.cos(b) * r1, mid.dy + math.sin(b) * r1)
          ..lineTo(mid.dx + math.cos(b) * r0, mid.dy + math.sin(b) * r0)
          ..close();
        final col = _panes[(i + k * 2) % 4];
        canvas
          ..drawPath(p, fillP(_at(col, Color.lerp(col, const Color(0xFF14204F), 0.45)!).withValues(alpha: 0.92)))
          ..drawPath(p, fillP(Colors.white.withValues(alpha: 0.10 + 0.08 * math.sin(i * 2.1 + k))));
        c.drawPath(p, strokeP(_lead, 3.4));
      }
    }
    c.drawPath(Path()..addArc(Rect.fromCircle(center: mid, radius: 34), math.pi, math.pi)..close(), fillP(_panes[0]));
    canvas.restore();
    c
      ..drawLine(const Offset(_l, 129), const Offset(_r, 129), strokeP(_lead, 7))
      ..drawLine(const Offset(217, 130), const Offset(217, _sill), strokeP(_lead, 5));
    canvas.restore();
    // the sill, the pots, then the seat with its cushion
    c.drawPath(Path()..addPolygon(const [Offset(30, 352), Offset(400, 352), Offset(400, 374), Offset(30, 374)], true), fillP(_at(const Color(0xFFF7E9CF), const Color(0xFF6D6AA5))));
    for (final (x, col) in _pots) {
      c.drawPath(Path()..addPolygon([Offset(x - 15, 332), Offset(x + 15, 332), Offset(x + 11, 358), Offset(x - 11, 358)], true), fillP(_at(col, Color.lerp(col, const Color(0xFF14204F), 0.4)!)));
    }
    c.drawPath(Path()..addRect(Rect.fromLTRB(-10, 374, size.width + 10, size.height + 10)), fillP(seat(_night)));
    for (var i = 0; i < 9; i++) {
      final o = Offset(20.0 + i * 46, 398);
      c.drawPath(Path()..addPolygon([o + const Offset(0, -12), o + const Offset(12, 0), o + const Offset(0, 12), o + const Offset(-12, 0)], true), fillP(i.isEven ? _gold : const Color(0xFFE2486B)));
    }
    c.drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(252, 338, 386, 440), const Radius.circular(26))), fillP(_at(const Color(0xFFE2486B), const Color(0xFF7C2F66))));
    for (var i = 0; i < 3; i++) {
      c.drawPath(
          Path()
            ..moveTo(262, 366.0 + i * 24)
            ..quadraticBezierTo(318, 356.0 + i * 24, 378, 366.0 + i * 24),
          strokeP(const Color(0xFFF9D9DF), 3));
    }
  }

  static const _pots = [(262.0, Color(0xFF3C6FD1)), (344.0, Color(0xFFE2486B))];

  /// What the breeze reaches inside: the curtains, the plants on the sill, and
  /// what the season hung up.
  void _near(Canvas canvas, CrayonCanvas c) {
    for (final (x, _) in _pots) {
      for (var i = -4; i <= 4; i++) {
        final sw = math.sin(t * 1.2 - x * 0.012) * 2.5, tip = Offset(x + i * 6.5 + sw, 304 + (i * i) * 1.5);
        c.drawPath(
            Path()
              ..moveTo(x, 334)
              ..quadraticBezierTo(x + i * 5 - 3, 318, tip.dx, tip.dy)
              ..quadraticBezierTo(x + i * 5 + 5, 322, x + 1, 334)
              ..close(),
            fillP(_at(i > 0 ? const Color(0xFF7CC26B) : const Color(0xFF2F8A6A), const Color(0xFF2B5A7C))));
      }
    }
    for (final s in const [1.0, -1.0]) {
      final edge = s > 0 ? 34.0 : 400.0, g = math.sin(t * 0.9 - edge * 0.012);
      Offset fold(double u, double k) => Offset(edge + s * (4 + 52 * k * (1 - 0.35 * math.sin(u * math.pi)) + (g + 1) * 13 * u * u * k), 78 + 330 * u);
      final p = Path()..moveTo(edge - s * 60, 78);
      for (var i = 0; i <= 14; i++) {
        final o = fold(i / 14, 1);
        p.lineTo(o.dx, o.dy);
      }
      p
        ..lineTo(edge - s * 60, 408)
        ..close();
      c.drawPath(p, fillP(_at(const Color(0xFFF9D9DF), const Color(0xFF7C79B8))));
      for (final k in const [0.3, 0.65]) {
        final q = Path()..moveTo(fold(0, k).dx, 78);
        for (var i = 1; i <= 14; i++) {
          q.lineTo(fold(i / 14, k).dx, fold(i / 14, k).dy);
        }
        c.drawPath(q, strokeP(_at(const Color(0xFFD98AA0), const Color(0xFF4B4A88)), 1.6));
      }
    }
    c.drawLine(const Offset(6, 78), const Offset(392, 74), strokeP(_gold, 5));
    if (around.ramadan) {
      for (var i = 0; i < 5; i++) {
        _lantern(canvas, c, Offset(118.0 + i * 50, 80), 18.0 + (i.isOdd ? 16 : 0), math.sin(t * 1.1 + i) * 0.07, _panes[i % 4]);
      }
    } else if (around.eid) {
      for (var i = 0; i < 9; i++) {
        final x = 96.0 + i * 28, sag = 14 * math.sin((i + 0.5) / 9 * math.pi), flap = math.sin(t * 1.6 + i) * 2;
        c.drawPath(Path()..addPolygon([Offset(x - 10, 82 + sag), Offset(x + 10, 82 + sag), Offset(x + flap, 104 + sag)], true), fillP(_panes[i % 4]));
      }
    }
  }

  void _lantern(Canvas canvas, CrayonCanvas c, Offset at, double down, double swing, Color glass) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(swing);
    c.drawLine(Offset.zero, Offset(0, down), strokeP(_gold, 1.8));
    canvas.drawCircle(
        Offset(0, down + 15),
        20,
        Paint()
          ..color = const Color(0x55FFD36B)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
    c
      ..drawPath(Path()..addPolygon([Offset(-6, down + 5), Offset(6, down + 5), Offset(10, down + 15), Offset(6, down + 27), Offset(-6, down + 27), Offset(-10, down + 15)], true), fillP(Color.lerp(glass, const Color(0xFFFFE08A), 0.4)!))
      ..drawPath(Path()..addPolygon([Offset(-7, down + 5), Offset(0, down - 4), Offset(7, down + 5)], true), fillP(_gold));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WindowPainter old) => old.t != t || old.lean != lean || old.around != around || old.garden != garden;
}
