import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../logic/ambience.dart';
import '../../logic/garden.dart';
import '../../logic/room_look.dart';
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
                child: FlipPaint(page: page, painter: () => _WindowPainter(layer, around, t: page.value * 0.1 * around.pace, lean: widget.lean, garden: widget.garden)),
              ),
            );
        return ColoredBox(
          color: _WindowPainter.seat(around.light.stars, around.look),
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

/// The window by itself, still and without the coach.
class WindowPicture extends StatelessWidget {
  final Ambience around;
  const WindowPicture({super.key, required this.around});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        const size = Size(WindowSeat._w, WindowSeat._h);
        return FittedBox(
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
          child: RoomStill(size: size, scale: (box.maxWidth / size.width * MediaQuery.devicePixelRatioOf(context)).clamp(0.5, 4.0), painter: _WholeWindow(around)),
        );
      });
}

class _WholeWindow extends CustomPainter {
  final Ambience around;
  const _WholeWindow(this.around);

  @override
  void paint(Canvas canvas, Size size) {
    for (final layer in _Layer.values) {
      canvas.save();
      _WindowPainter(layer, around).paint(canvas, size);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_WholeWindow old) => old.around != around;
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

  static const _wood = Color(0xFF8A5634), _green = Color(0xFF4E8F7C);
  static const _dark = Color(0xFF14204F);

  static Color seat(double night, [RoomLook look = RoomLook.korrasti]) => switch (look) {
        RoomLook.korrasti => Color.lerp(const Color(0xFF3557A8), const Color(0xFF1F2B66), night)!,
        RoomLook.egypt => Color.lerp(const Color(0xFFB8413A), const Color(0xFF5B2348), night)!,
        RoomLook.hijaz || RoomLook.jeddah => Color.lerp(const Color(0xFF9C2F45), const Color(0xFF4A1F48), night)!,
        RoomLook.sa || RoomLook.tr => Color.lerp(const Color(0xFF8E2136), const Color(0xFF46183E), night)!,
        RoomLook.sy => Color.lerp(const Color(0xFF6B4A9C), const Color(0xFF3A2B5E), night)!,
        RoomLook.ma => Color.lerp(const Color(0xFF1F7553), const Color(0xFF163F3A), night)!,
        RoomLook.iq => Color.lerp(const Color(0xFF2F5E72), const Color(0xFF1D2E54), night)!,
        RoomLook.ye || RoomLook.ps => Color.lerp(const Color(0xFF8E3B44), const Color(0xFF47223E), night)!,
        RoomLook.sd => Color.lerp(const Color(0xFF5E8A5C), const Color(0xFF2C4452), night)!,
        RoomLook.tn => Color.lerp(const Color(0xFF2F5E9E), const Color(0xFF22305E), night)!,
        RoomLook.jp => Color.lerp(const Color(0xFF41567E), const Color(0xFF232A52), night)!,
        RoomLook.kr => Color.lerp(const Color(0xFF3E6B64), const Color(0xFF203A44), night)!,
        RoomLook.it || RoomLook.ind => Color.lerp(const Color(0xFF7C9A5C), const Color(0xFF3A3A4E), night)!,
        RoomLook.mx => Color.lerp(const Color(0xFF34509A), const Color(0xFF232752), night)!,
      };

  RoomLook get _look => around.look;

  /// What's seen through: under a round arch, or the roshan's straight top.
  Path get _open => _look.roshan ? (Path()..addRect(const Rect.fromLTRB(_l, 96, _r, _sill))) : _arch;

  double get _night => around.light.stars;
  Color _at(Color day, Color dusk) => Color.lerp(day, dusk, _night)!;

  @override
  void paint(Canvas canvas, Size size) {
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF2B2440), hand: layer == _Layer.garden || layer == _Layer.near ? (t * 3).floor() % 3 : 0);
    switch (layer) {
      case _Layer.far:
        _far(canvas, c, size);
      case _Layer.garden:
        canvas.clipPath(_open);
        _garden(canvas, c);
      case _Layer.glass:
        _glass(canvas, c, size);
      case _Layer.near:
        _near(canvas, c);
    }
  }

  void _far(Canvas canvas, CrayonCanvas c, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()
          ..color = switch (_look) {
            RoomLook.korrasti => _at(const Color(0xFF2F8A8C), const Color(0xFF1D4460)),
            RoomLook.egypt => _at(const Color(0xFFE3B36B), const Color(0xFF5A4266)),
            RoomLook.hijaz || RoomLook.jeddah => _at(const Color(0xFFEDE4D2), const Color(0xFF55557F)),
            RoomLook.sa => _at(const Color(0xFFE8C888), const Color(0xFF5A4266)),
            RoomLook.sy || RoomLook.tr => _at(const Color(0xFFD9C2A2), const Color(0xFF4F4472)),
            RoomLook.ma || RoomLook.tn => _at(const Color(0xFF9CC4C0), const Color(0xFF3A4E76)),
            RoomLook.iq => _at(const Color(0xFFD9B488), const Color(0xFF4A4266)),
            RoomLook.ye || RoomLook.sd => _at(const Color(0xFFD9C2A2), const Color(0xFF5A3E62)),
            RoomLook.ps => _at(const Color(0xFFE3D2A8), const Color(0xFF55427A)),
            RoomLook.jp || RoomLook.kr => _at(const Color(0xFFD9C2C4), const Color(0xFF4A4272)),
            RoomLook.it => _at(const Color(0xFFC4CFB4), const Color(0xFF46436B)),
            RoomLook.ind => _at(const Color(0xFFE8C888), const Color(0xFF5A3E66)),
            RoomLook.mx => _at(const Color(0xFFC4B4D4), const Color(0xFF463E72)),
          });
    final pen = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..strokeWidth = 1.2;
    for (var x = -size.height; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height * 0.8, 0), pen);
    }
    if (!_look.roshan) c.drawPath(_arch, strokeP(_look == RoomLook.egypt ? _wood : _gold, 20));
    canvas.save();
    canvas.clipPath(_open);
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
    switch (_look) {
      case RoomLook.korrasti || RoomLook.iq || RoomLook.sy || RoomLook.ps || RoomLook.sd || RoomLook.sa:
        _town(c);
      case RoomLook.egypt || RoomLook.ma || RoomLook.tn || RoomLook.ye || RoomLook.tr || RoomLook.mx:
        _cairo(c);
      case RoomLook.hijaz || RoomLook.jeddah:
        _hijaz(c);
      case RoomLook.jp || RoomLook.kr:
        _pagoda(c);
      case RoomLook.it || RoomLook.ind:
        _hillTown(c);
    }
    canvas.restore();
  }

  /// Minarets and a dome, far off.
  void _town(CrayonCanvas c) {
    final far = Color.lerp(_at(const Color(0xFF7FA9C9), const Color(0xFF2C3570)), around.light.skyLow, 0.2)!;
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
  }

  /// [day] seen from afar, in the air of the hour.
  Color _away(Color day, [double by = 0.22]) => Color.lerp(_at(day, Color.lerp(day, _dark, 0.6)!), around.light.skyLow, by)!;

  /// The Nile with a felucca, and behind it domes, palms and the stepped
  /// minarets of old Cairo.
  void _cairo(CrayonCanvas c) {
    final stone = _away(const Color(0xFFD9A868)), shade = _away(const Color(0xFFB98650)), water = _away(const Color(0xFF4F9FC4), 0.12);
    c.drawPath(Path()..addPolygon(const [Offset(62, 262), Offset(62, 246), Offset(104, 246), Offset(104, 238), Offset(140, 238), Offset(140, 250), Offset(200, 250), Offset(200, 242), Offset(300, 242), Offset(300, 236), Offset(372, 236), Offset(372, 262)], true), fillP(_away(const Color(0xFFE6C48E), 0.35)));
    void minaret(double x, double top, double k) {
      Path box(double w, double y0, double y1) => Path()..addRect(Rect.fromLTRB(x - w * k, y0, x + w * k, y1));
      final h = 262 - top;
      c
        ..drawPath(box(7, top + h * 0.52, 262), fillP(stone))
        ..drawPath(box(9.5, top + h * 0.49, top + h * 0.54), fillP(shade))
        ..drawPath(box(5, top + h * 0.26, top + h * 0.49), fillP(stone))
        ..drawPath(box(7.4, top + h * 0.23, top + h * 0.27), fillP(shade))
        ..drawPath(box(2.8, top + h * 0.13, top + h * 0.23), fillP(stone))
        ..drawPath(Path()..addOval(Rect.fromCenter(center: Offset(x, top + h * 0.08), width: 8 * k, height: 14 * k)), fillP(stone))
        ..drawLine(Offset(x, top), Offset(x, top - 6), strokeP(shade, 1.4));
    }

    minaret(206, 146, 1);
    minaret(286, 172, 0.8);
    final dome = Path()
      ..moveTo(222, 262)
      ..lineTo(222, 226)
      ..quadraticBezierTo(220, 204, 244, 192)
      ..quadraticBezierTo(268, 204, 266, 226)
      ..lineTo(266, 262)
      ..close();
    c.drawPath(dome, fillP(stone));
    for (final x in const [232.0, 244.0, 256.0]) {
      c.drawPath(
          Path()
            ..moveTo(244, 194)
            ..quadraticBezierTo(x + (x - 244) * 0.35, 206, x + (x - 244) * 0.3, 226),
          strokeP(shade, 1.2));
    }
    c.drawPath(Path()..addRect(const Rect.fromLTRB(40, 260, 390, 300)), fillP(water));
    for (final (x, y) in const [(212.0, 270.0), (262.0, 276.0), (322.0, 268.0)]) {
      c.drawLine(Offset(x, y), Offset(x + 18, y), strokeP(Colors.white.withValues(alpha: 0.55), 1.4));
    }
    c
      ..drawPath(Path()..addPolygon(const [Offset(246, 272), Offset(256, 222), Offset(278, 262)], true), fillP(_away(const Color(0xFFFFF8E8), 0.05)))
      ..drawLine(const Offset(252, 274), const Offset(256, 220), strokeP(_away(_wood, 0.05), 1.8))
      ..drawPath(
          Path()
            ..moveTo(234, 272)
            ..lineTo(282, 270)
            ..quadraticBezierTo(272, 281, 244, 280)
            ..close(),
          fillP(_away(_wood, 0.05)));
  }

  /// The old town's white houses with their roshans and one minaret, under the
  /// mountains or by the sea.
  void _hijaz(CrayonCanvas c) {
    final sea = _look == RoomLook.jeddah;
    if (sea) {
      final water = _away(const Color(0xFF3FA3B5), 0.1);
      c.drawPath(Path()..addRect(const Rect.fromLTRB(40, 246, 390, 300)), fillP(water));
      for (final (x, y) in const [(312.0, 256.0), (330.0, 268.0), (300.0, 274.0)]) {
        c.drawLine(Offset(x, y), Offset(x + 16, y), strokeP(Colors.white.withValues(alpha: 0.55), 1.4));
      }
    } else {
      for (final (peak, wide, col) in const [(Offset(330, 158), 120.0, Color(0xFFB39A8C)), (Offset(150, 152), 130.0, Color(0xFFA98C7A)), (Offset(262, 172), 110.0, Color(0xFFC2A48C))]) {
        c.drawPath(
            Path()
              ..moveTo(peak.dx - wide, 296)
              ..lineTo(peak.dx - wide * 0.5, 236)
              ..lineTo(peak.dx - wide * 0.3, 222)
              ..lineTo(peak.dx - 8, peak.dy)
              ..lineTo(peak.dx + 14, peak.dy + 8)
              ..lineTo(peak.dx + wide * 0.4, 228)
              ..lineTo(peak.dx + wide, 296)
              ..close(),
            fillP(_away(col, 0.16)));
      }
    }
    final wall = _away(const Color(0xFFFBF3E4), 0.1), line = _away(const Color(0xFFCBB694), 0.1), wood = _away(const Color(0xFF9A6238), 0.08), green = _away(const Color(0xFF3F8676), 0.08);
    // the minaret behind them
    c
      ..drawPath(Path()..addPolygon(const [Offset(233, 262), Offset(235, 168), Offset(247, 168), Offset(249, 262)], true), fillP(wall))
      ..drawPath(Path()..addRect(const Rect.fromLTRB(230, 164, 252, 170)), fillP(line))
      ..drawPath(Path()..addPolygon(const [Offset(236, 164), Offset(246, 164), Offset(241, 142)], true), fillP(green));
    void house(double x, double wide, double top, Color bay, List<double> bays) {
      c.drawPath(Path()..addRect(Rect.fromLTRB(x, top, x + wide, 292)), fillP(wall));
      for (var k = 0; k < wide ~/ 8; k++) {
        c.drawPath(Path()..addPolygon([Offset(x + k * 8, top), Offset(x + k * 8 + 4, top - 6), Offset(x + k * 8 + 8, top)], true), fillP(wall));
      }
      for (var y = top + 30; y < 290; y += 34) {
        c.drawLine(Offset(x, y), Offset(x + wide, y), strokeP(line, 1.1));
      }
      for (final b in bays) {
        // a roshan runs up the storeys, each on its brackets under a small roof
        for (var y = top + 8; y < 268; y += 34) {
          final r = Rect.fromLTWH(x + b - 8, y, 16, 24);
          c
            ..drawPath(Path()..addRect(r), fillP(_night > 0.4 && (y ~/ 34 + b).round() % 3 == 0 ? const Color(0xFFF3BE62) : bay))
            ..drawPath(Path()..addPolygon([r.topLeft + const Offset(-2.5, 0), r.topRight + const Offset(2.5, 0), r.topRight + const Offset(0, -4), r.topLeft + const Offset(0, -4)], true), fillP(bay))
            ..drawPath(Path()..addPolygon([r.bottomLeft, r.bottomRight, r.bottomRight + const Offset(-3, 5), r.bottomLeft + const Offset(3, 5)], true), fillP(bay))
            ..drawLine(r.centerLeft, r.centerRight, strokeP(wall, 1.1))
            ..drawLine(r.topCenter, r.bottomCenter, strokeP(wall, 1.1));
        }
      }
    }

    house(252, 50, 176, wood, const [14, 36]);
    house(186, 44, 198, green, const [22]);
    house(112, 60, 184, wood, const [16, 42]);
    if (!sea) return;
    // a boat with its slanting sail
    c
      ..drawPath(Path()..addPolygon(const [Offset(322, 262), Offset(330, 226), Offset(350, 256)], true), fillP(_away(const Color(0xFFFFF8E8), 0.05)))
      ..drawPath(
          Path()
            ..moveTo(310, 262)
            ..lineTo(356, 260)
            ..quadraticBezierTo(346, 271, 320, 270)
            ..close(),
          fillP(_away(_wood, 0.05)));
  }

  /// The machiya's tiled roofs and the hanok's curved ones, with a stone
  /// lantern and paper windows, under one big tree.
  void _pagoda(CrayonCanvas c) {
    final wood = _away(const Color(0xFF6E5238), 0.08), tile = _away(const Color(0xFF4A5A72), 0.1), paper = _away(const Color(0xFFEDD9A8), 0.06);
    final stone = _away(const Color(0xFFB9B0A0), 0.12);
    void roof(double x, double top, double wide, double drop) {
      final path = Path()
        ..moveTo(x - wide, 262)
        ..quadraticBezierTo(x - wide * 0.5, top, x, top - 8)
        ..quadraticBezierTo(x + wide * 0.5, top, x + wide, 262)
        ..lineTo(x + wide * 0.82, 262)
        ..quadraticBezierTo(x + wide * 0.42, top + drop * 0.7, x, top + drop * 0.4)
        ..quadraticBezierTo(x - wide * 0.42, top + drop * 0.7, x - wide * 0.82, 262)
        ..close();
      c.drawPath(path, fillP(tile));
      for (var k = 1; k < 7; k++) {
        final u = k / 7;
        c.drawLine(
            Offset(x - wide + wide * 2 * u, 262),
            Offset(x - wide * 0.82 + wide * 2 * 0.82 * u, 262 - (262 - top) * u * 0.72),
            strokeP(tile.withValues(alpha: 0.5), 1.0));
      }
    }

    void house(double x, double wide, double top, {bool papered = true}) {
      c.drawPath(Path()..addRect(Rect.fromLTRB(x, top, x + wide, 262)), fillP(_away(const Color(0xFFE8DFC8), 0.08)));
      if (papered) {
        for (var px = x + 8; px < x + wide - 8; px += 12) {
          c.drawPath(Path()..addRect(Rect.fromLTWH(px, top + 14, 7, 52)), fillP(paper));
        }
      }
      c.drawPath(Path()..addRect(Rect.fromLTRB(x, top, x + wide, top + 6)), fillP(wood));
    }

    house(96, 120, 200);
    roof(156, 176, 66, 26);
    house(216, 96, 220);
    roof(264, 196, 54, 24);
    // a stone lantern by the basin
    c
      ..drawPath(Path()..addRect(const Rect.fromLTRB(330, 236, 344, 262)), fillP(stone))
      ..drawPath(Path()..addRect(const Rect.fromLTRB(326, 228, 348, 238)), fillP(stone))
      ..drawPath(Path()..addPolygon(const [Offset(322, 228), Offset(352, 228), Offset(337, 214)], true), fillP(_away(const Color(0xFF8E8274), 0.14)))
      ..drawPath(Path()..addOval(const Rect.fromLTRB(324, 288, 352, 300)), fillP(stone));
    // one tree with a low crown
    c
      ..drawLine(const Offset(70, 262), const Offset(72, 216), strokeP(_away(const Color(0xFF5C4632), 0.1), 2.2))
      ..drawPath(Path()..addOval(const Rect.fromLTRB(48, 178, 104, 224)), fillP(_away(const Color(0xFF6E9A5E), 0.14)))
      ..drawPath(Path()..addOval(const Rect.fromLTRB(62, 166, 96, 196)), fillP(_away(const Color(0xFF7C9A5C), 0.1)));
  }

  /// Tuscany's bell tower over the cypress rows; the haveli's golden dome and
  /// jutting balconies.
  void _hillTown(CrayonCanvas c) {
    final gold = _away(const Color(0xFFD9A441), 0.14), shade = _away(const Color(0xFFB9863C), 0.14), terracotta = _away(const Color(0xFFC9704A), 0.12);
    final stone = _away(const Color(0xFFE8DCC4), 0.1), leaf = _away(const Color(0xFF4F6E42), 0.1);
    if (_look == RoomLook.it) {
      // the campanile and the red roofs, cypress rows climbing the hill
      c
        ..drawPath(Path()..addPolygon(const [Offset(280, 262), Offset(282, 168), Offset(300, 168), Offset(302, 262)], true), fillP(stone))
        ..drawPath(Path()..addPolygon(const [Offset(276, 168), Offset(306, 168), Offset(291, 148)], true), fillP(terracotta));
      void cypress(double x, double top) {
        c
          ..drawLine(Offset(x, 262), Offset(x, top + 14), strokeP(_away(const Color(0xFF3E5634), 0.12), 1.8))
          ..drawPath(
              Path()
                ..moveTo(x - 5, 262)
                ..quadraticBezierTo(x - 6, top + 16, x, top)
                ..quadraticBezierTo(x + 6, top + 16, x + 5, 262)
                ..close(),
              fillP(leaf));
      }

      for (final (x, top) in const [(64.0, 196.0), (98.0, 212.0), (132.0, 200.0), (352.0, 208.0), (324.0, 190.0)]) {
        cypress(x, top);
      }
      for (final (x, top, w) in const [(150.0, 228.0, 52.0), (208.0, 216.0, 62.0)]) {
        c
          ..drawPath(Path()..addRect(Rect.fromLTRB(x, top, x + w, 262)), fillP(stone))
          ..drawPath(Path()..addPolygon([Offset(x - 6, top), Offset(x + w + 6, top), Offset(x + w * 0.5, top - 12)], true), fillP(terracotta));
        for (var k = 0; k < w ~/ 22; k++) {
          c.drawPath(Path()..addRect(Rect.fromLTWH(x + 8 + k * 22, top + 12, 9, 20)), fillP(leaf));
        }
      }
      return;
    }
    // India: the golden haveli with its chhatri dome and jutting jharokhas
    c.drawPath(Path()..addRect(const Rect.fromLTRB(120, 214, 300, 262)), fillP(gold));
    for (var x = 120.0; x < 300; x += 14) {
      c.drawLine(Offset(x, 214), Offset(x, 262), strokeP(shade, 1.0));
    }
    final dome = Path()
      ..moveTo(178, 214)
      ..lineTo(178, 196)
      ..arcToPoint(const Offset(226, 196), radius: const Radius.circular(24))
      ..lineTo(226, 214)
      ..close();
    c.drawPath(dome, fillP(gold));
    c.drawPath(Path()..addRect(const Rect.fromLTRB(198, 178, 206, 196)), fillP(shade));
    for (final x in const [148.0, 244.0]) {
      // the jutting balcony
      c
        ..drawPath(Path()..addRect(Rect.fromLTWH(x, 232, 26, 16)), fillP(shade))
        ..drawPath(Path()..addPolygon([Offset(x, 232), Offset(x + 26, 232), Offset(x + 26, 226), Offset(x, 226)], true), fillP(gold));
      for (var k = 0; k < 4; k++) {
        c.drawLine(Offset(x + 3 + k * 6.6, 232), Offset(x + 3 + k * 6.6, 248), strokeP(gold, 1.6));
      }
    }
    c
      ..drawPath(Path()..addPolygon(const [Offset(336, 262), Offset(338, 212), Offset(352, 212), Offset(354, 262)], true), fillP(gold))
      ..drawPath(Path()..addOval(const Rect.fromLTRB(332, 196, 358, 214)), fillP(shade));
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
    if (_look.roshan) {
      _roshan(canvas, c, size);
      return _shelf(canvas, c, size);
    }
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
    if (_look == RoomLook.egypt) {
      // the lattice, open to either side
      _lattice(canvas, c, const Rect.fromLTRB(_l, 132, 108, _sill), _wood);
      _lattice(canvas, c, const Rect.fromLTRB(350, 132, _r, _sill), _wood);
    }
    canvas.restore();
    _shelf(canvas, c, size);
  }

  /// Turned wood: beads in rows, tied by thin spindles.
  void _lattice(Canvas canvas, CrayonCanvas c, Rect at, Color wood) {
    final col = _at(wood, Color.lerp(wood, _dark, 0.55)!), thin = Paint()
      ..color = col
      ..strokeWidth = 2;
    canvas.save();
    canvas.clipRect(at);
    canvas.drawRect(at, Paint()..color = col.withValues(alpha: 0.22));
    const step = 11.0;
    for (var y = at.top + 6; y < at.bottom + step; y += step) {
      for (var x = at.left + 5.5; x < at.right + step; x += step) {
        final o = Offset(x, y);
        canvas
          ..drawLine(o, o + const Offset(step, 0), thin)
          ..drawLine(o, o + const Offset(0, step), thin)
          ..drawCircle(o, 3.3, Paint()..color = col)
          ..drawCircle(o + const Offset(-1, -1), 1.1, Paint()..color = Colors.white.withValues(alpha: 0.35));
      }
    }
    canvas.restore();
    c.drawPath(Path()..addRect(at), strokeP(col, 5));
  }

  /// The Hijaz's wooden bay seen from inside: a carved crown over three lights,
  /// with lattice at their sides and their foot.
  void _roshan(Canvas canvas, CrayonCanvas c, Size size) {
    final wood = _at(_green, const Color(0xFF274B63)), deep = Color.lerp(wood, _dark, 0.35)!, pale = _at(const Color(0xFFF3E3C0), const Color(0xFF8F8DB8));
    // the crown, scalloped along its top
    final crown = Path()..moveTo(44, 98);
    crown.lineTo(44, 30);
    for (var i = 0; i < 8; i++) {
      final x = 44.0 + i * 43.5;
      crown
        ..quadraticBezierTo(x + 6, 8, x + 21.75, 2)
        ..quadraticBezierTo(x + 37.5, 8, x + 43.5, 30);
    }
    crown
      ..lineTo(392, 98)
      ..close();
    c.drawPath(crown, fillP(wood));
    for (var i = 0; i < 8; i++) {
      final o = Offset(65.75 + i * 43.5, 34);
      for (var k = 0; k < 8; k++) {
        c.drawPath(Path()..addOval(Rect.fromCenter(center: o + Offset.fromDirection(k * math.pi / 4, 7.5), width: 6, height: 6)), fillP(pale));
      }
      c.drawCircle(o, 3.4, fillP(_gold));
    }
    c
      ..drawPath(Path()..addRect(const Rect.fromLTRB(40, 54, 396, 60)), fillP(deep))
      ..drawPath(Path()..addRect(const Rect.fromLTRB(40, 92, 396, 101)), fillP(deep));
    // little arches of coloured glass under it
    for (var i = 0; i < 10; i++) {
      final x = 52.0 + i * 34;
      final arch = Path()
        ..moveTo(x, 90)
        ..lineTo(x, 76)
        ..quadraticBezierTo(x + 2, 66, x + 13, 63)
        ..quadraticBezierTo(x + 24, 66, x + 26, 76)
        ..lineTo(x + 26, 90)
        ..close();
      final glass = _panes[i % 4];
      canvas.drawPath(arch, fillP(_at(Color.lerp(glass, Colors.white, 0.12)!, Color.lerp(glass, _dark, 0.45)!)));
      c.drawPath(arch, strokeP(deep, 2.4));
    }
    canvas.save();
    canvas.clipRect(const Rect.fromLTRB(_l - 14, 96, _r + 14, _sill));
    _lattice(canvas, c, const Rect.fromLTRB(_l, 101, 104, _sill), wood);
    _lattice(canvas, c, const Rect.fromLTRB(352, 101, _r, _sill), wood);
    _lattice(canvas, c, const Rect.fromLTRB(104, 334, 352, _sill), wood);
    for (final x in const [104.0, 217.0, 352.0]) {
      c.drawLine(Offset(x, 101), Offset(x, _sill), strokeP(wood, 6));
    }
    c.drawPath(Path()..addRect(const Rect.fromLTRB(_l - 5, 96, _r + 5, _sill)), strokeP(wood, 12));
    canvas.restore();
  }

  /// The sill, the pots, then the seat with its cushion.
  void _shelf(Canvas canvas, CrayonCanvas c, Size size) {
    c.drawPath(Path()..addPolygon(const [Offset(30, 352), Offset(400, 352), Offset(400, 374), Offset(30, 374)], true), fillP(_at(const Color(0xFFF7E9CF), const Color(0xFF6D6AA5))));
    for (final (x, col) in _pots) {
      c.drawPath(Path()..addPolygon([Offset(x - 15, 332), Offset(x + 15, 332), Offset(x + 11, 358), Offset(x - 11, 358)], true), fillP(_at(col, Color.lerp(col, const Color(0xFF14204F), 0.4)!)));
    }
    c.drawPath(Path()..addRect(Rect.fromLTRB(-10, 374, size.width + 10, size.height + 10)), fillP(seat(_night, _look)));
    if (_look != RoomLook.korrasti) return _cushions(c, size);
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

  /// Appliqué in Egypt; velvet with a gold band in the Hijaz.
  void _cushions(CrayonCanvas c, Size size) {
    final cream = _at(const Color(0xFFFFF3DC), const Color(0xFFB9B4DA)), blue = _at(const Color(0xFF2F5E9E), const Color(0xFF263A78)), gold = _at(_gold, const Color(0xFFB08F5A));
    Path star(Offset o, double r) => Path()..addPolygon([for (var k = 0; k < 16; k++) o + Offset.fromDirection(k * math.pi / 8, k.isEven ? r : r * 0.62)], true);
    final cushion = Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(252, 338, 386, 440), const Radius.circular(26)));
    if (_look == RoomLook.egypt) {
      for (var i = 0; i < 9; i++) {
        final o = Offset(20.0 + i * 46, 398);
        c
          ..drawPath(star(o, 14), fillP(i.isEven ? cream : blue))
          ..drawPath(star(o, 6), fillP(i.isEven ? blue : gold));
      }
      const mid = Offset(319, 374);
      c
        ..drawPath(cushion, fillP(blue))
        ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(260, 346, 378, 434), const Radius.circular(20))), strokeP(cream, 2.4))
        ..drawPath(star(mid, 24), fillP(cream))
        ..drawPath(star(mid, 16), fillP(_at(const Color(0xFFC8453E), const Color(0xFF7C2F56))))
        ..drawCircle(mid, 5, fillP(gold));
      for (final x in const [276.0, 362.0]) {
        c.drawPath(star(Offset(x, 366), 8), fillP(gold));
      }
      return;
    }
    c
      ..drawLine(Offset(-10, 384), Offset(size.width + 10, 384), strokeP(gold, 3))
      ..drawLine(Offset(-10, 412), Offset(size.width + 10, 412), strokeP(gold, 3));
    for (var i = 0; i < 10; i++) {
      final o = Offset(14.0 + i * 42, 398);
      for (final a in const [0.0, 1.0, 2.0, 3.0]) {
        c.drawPath(Path()..addOval(Rect.fromCenter(center: o + Offset.fromDirection(a * math.pi / 2, 5), width: 7, height: 7)), fillP(cream));
      }
      c.drawCircle(o, 2.6, fillP(gold));
    }
    c.drawPath(cushion, fillP(_at(const Color(0xFFF7EBD3), const Color(0xFF8C86B4))));
    for (final x in const [274.0, 288.0, 350.0, 364.0]) {
      c.drawLine(Offset(x, 341), Offset(x, 436), strokeP(_at(const Color(0xFF9C2F45), const Color(0xFF5B2A5A)), 4));
    }
    c.drawPath(Path()..addPolygon(const [Offset(319, 350), Offset(337, 372), Offset(319, 394), Offset(301, 372)], true), fillP(_at(_green, const Color(0xFF274B63))));
    c.drawCircle(const Offset(319, 372), 6, fillP(gold));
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
    final rail = _look.roshan ? 101.0 : 78.0; // under the crown
    for (final s in const [1.0, -1.0]) {
      final edge = s > 0 ? 34.0 : 400.0, g = math.sin(t * 0.9 - edge * 0.012);
      Offset fold(double u, double k) => Offset(edge + s * (4 + 52 * k * (1 - 0.35 * math.sin(u * math.pi)) + (g + 1) * 13 * u * u * k), rail + (408 - rail) * u);
      final p = Path()..moveTo(edge - s * 60, rail);
      for (var i = 0; i <= 14; i++) {
        final o = fold(i / 14, 1);
        p.lineTo(o.dx, o.dy);
      }
      p
        ..lineTo(edge - s * 60, 408)
        ..close();
      c.drawPath(p, fillP(switch (_look) {
            RoomLook.korrasti => _at(const Color(0xFFF9D9DF), const Color(0xFF7C79B8)),
            RoomLook.egypt => _at(const Color(0xFFF6E3BE), const Color(0xFF7A709E)),
            RoomLook.hijaz || RoomLook.jeddah => _at(const Color(0xFFFFFAF0), const Color(0xFF8E90C0)),
            RoomLook.sa || RoomLook.tr || RoomLook.ye || RoomLook.ps => _at(const Color(0xFFF4E3C0), const Color(0xFF8E7AA8)),
            RoomLook.sy => _at(const Color(0xFFE7C9C4), const Color(0xFF8A7AA0)),
            RoomLook.ma || RoomLook.sd || RoomLook.it => _at(const Color(0xFFE4EEDD), const Color(0xFF6E7AA0)),
            RoomLook.iq => _at(const Color(0xFFC4DCE0), const Color(0xFF5E76A0)),
            RoomLook.tn => _at(const Color(0xFFFFFAF0), const Color(0xFF7C8AB8)),
            RoomLook.jp => _at(const Color(0xFFF8EFD9), const Color(0xFF7C76A8)),
            RoomLook.kr => _at(const Color(0xFFF4E3C0), const Color(0xFF7676A0)),
            RoomLook.ind => _at(const Color(0xFFF2E3B8), const Color(0xFF9A76A0)),
            RoomLook.mx => _at(const Color(0xFFE8C9A8), const Color(0xFF7C6AA0)),
          }));
      for (final k in const [0.3, 0.65]) {
        final q = Path()..moveTo(fold(0, k).dx, rail);
        for (var i = 1; i <= 14; i++) {
          q.lineTo(fold(i / 14, k).dx, fold(i / 14, k).dy);
        }
        c.drawPath(q, strokeP(
                switch (_look) {
                  RoomLook.korrasti => _at(const Color(0xFFD98AA0), const Color(0xFF4B4A88)),
                  RoomLook.egypt => _at(const Color(0xFFB8413A), const Color(0xFF4F3A72)),
                  RoomLook.hijaz || RoomLook.jeddah => _at(const Color(0xFFCDB27A), const Color(0xFF4B4A88)),
                  RoomLook.sa || RoomLook.tr || RoomLook.ye || RoomLook.ps => _at(const Color(0xFFB8564B), const Color(0xFF4B3A7A)),
                  RoomLook.sy => _at(const Color(0xFFB98BA6), const Color(0xFF4B3A7C)),
                  RoomLook.ma || RoomLook.sd || RoomLook.it => _at(const Color(0xFF7C9A5C), const Color(0xFF3E4A78)),
                  RoomLook.iq => _at(const Color(0xFF4FA3A5), const Color(0xFF3E4A80)),
                  RoomLook.tn => _at(const Color(0xFF5B7FA6), const Color(0xFF3E4880)),
                  RoomLook.jp => _at(const Color(0xFFD9797F), const Color(0xFF4A4288)),
                  RoomLook.kr => _at(const Color(0xFFE8B4A0), const Color(0xFF4E4480)),
                  RoomLook.ind => _at(const Color(0xFFD9A441), const Color(0xFF544A88)),
                  RoomLook.mx => _at(const Color(0xFFC96F4A), const Color(0xFF4E4280)),
                },
                _look == RoomLook.korrasti ? 1.6 : 2.6));
      }
    }
    c.drawLine(Offset(6, rail), Offset(392, rail - 4), strokeP(_gold, 5));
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

/// The curtain that is passed when the head turns from the window to the room.
class RoomCurtain extends StatelessWidget {
  const RoomCurtain({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(painter: _CurtainPainter());
}

class _CurtainPainter extends CustomPainter {
  const _CurtainPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final edge = Path()..moveTo(6, 0);
    for (var y = 0.0; y <= s.height; y += 20) {
      edge.lineTo(6 + math.sin(y * 0.02) * 4, y);
    }
    for (var y = s.height; y >= 0; y -= 20) {
      edge.lineTo(s.width - 6 + math.sin(y * 0.02 + 1) * 4, y);
    }
    edge.close();
    canvas.drawPath(edge, Paint()..color = const Color(0xFFB84A5C));
    for (final x in const [18.0, 31.0, 45.0]) {
      final fold = Path()..moveTo(x, 0);
      for (var y = 0.0; y <= s.height; y += 24) {
        fold.lineTo(x + math.sin(y * 0.02 + x) * 3, y);
      }
      canvas.drawPath(fold, strokeP(const Color(0x55702438), 4));
    }
    canvas.drawPath(edge, strokeP(const Color(0xFF3B2A22), 1.6));
  }

  @override
  bool shouldRepaint(_CurtainPainter old) => false;
}
