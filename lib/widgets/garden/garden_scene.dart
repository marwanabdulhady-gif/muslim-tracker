import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ambience.dart';
import '../../providers/companion_provider.dart';
import '../illustrations/base.dart';
import '../illustrations/coach.dart' show CoachMood;
import '../illustrations/crayon_canvas.dart';
import '../illustrations/garden_plants.dart' show gardenNight;
import '../illustrations/room.dart' show moonShade;
import '../sky/page_scene.dart' show CoachWhole;
import '../sky/sky_strip.dart' show coachFigure;
import 'garden_card.dart';

const _sky = 92.0; // above the garden's own picture
const _box = Size(360, 400);

/// The garden from outside, across the page: the same hour, season and time of
/// year as in the room, and the coach watering at the end of the hedge.
class GardenScene extends ConsumerWidget {
  const GardenScene({super.key});

  static double heightFor(double width) => width * _box.height / _box.width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final around = ref.watch(ambienceProvider), rtl = Directionality.of(context) == TextDirection.rtl;
    return AspectRatio(
      aspectRatio: _box.aspectRatio,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: _box,
          child: Stack(children: [
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _FieldPainter(around)))),
            Positioned(
              left: 0,
              right: 0,
              top: _sky,
              child: ColorFiltered(colorFilter: ColorFilter.mode(_mix(Colors.white, gardenNight, around.light.stars), BlendMode.modulate), child: const GardenView(shown: 4)),
            ),
            Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _LightsPainter(around)))),
            Positioned(
              left: rtl ? 2 : null,
              right: rtl ? null : 2,
              top: _sky - 18,
              child: ExcludeSemantics(
                child: CoachWhole(style: coachFigure(ref), look: ref.watch(coachLookProvider), mood: CoachMood.pour, size: 112, sits: false),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

Canvas _hand(Canvas c) => CrayonCanvas(c, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
Color _multiply(Color a, Color b) => Color.from(alpha: 1, red: a.r * b.r, green: a.g * b.g, blue: a.b * b.b);
Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// Everything behind the beds: the sky, the city far off, and the field.
class _FieldPainter extends CustomPainter {
  final Ambience around;
  const _FieldPainter(this.around);

  @override
  void paint(Canvas canvas, Size size) {
    final light = around.light, c = _hand(canvas);
    const ground = _sky + 74;
    canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, ground + 10),
        Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light.skyTop, light.skyLow]).createShader(Rect.fromLTWH(0, 0, size.width, ground)));
    if (light.stars > 0.1) {
      for (final (x, y, r) in const [(30.0, 30.0, 4.0), (82.0, 62.0, 3.0), (128.0, 22.0, 4.0), (176.0, 50.0, 3.0), (232.0, 26.0, 4.0), (286.0, 58.0, 3.0), (330.0, 24.0, 4.0), (60.0, 96.0, 3.0), (206.0, 82.0, 3.0)]) {
        sparkle(canvas, Offset(x, y), r, const Color(0xFFFFEFC2).withValues(alpha: light.stars));
      }
    }
    // clouds, more of them in winter
    final cloud = Paint()..color = _mix(Colors.white, light.skyTop, light.stars * 0.75).withValues(alpha: 0.8);
    for (final (x, y, k) in [(98.0, 40.0, 1.0), if (around.weather != Weather.summer) (262.0, 70.0, 0.8), if (around.weather == Weather.winter) ...[(200.0, 24.0, 1.2), (24.0, 74.0, 0.9)]]) {
      for (final (dx, dy, r) in const [(-15.0, 2.0, 9.0), (0.0, -4.0, 13.0), (15.0, 2.0, 9.0)]) {
        canvas.drawOval(Rect.fromCenter(center: Offset(x + dx * k, y + dy * k), width: r * 2.4 * k, height: r * 1.5 * k), cloud);
      }
    }
    final u = light.sun ?? light.moon ?? 0.5, orb = Offset(60 + u * 240, 78 - math.sin(u * math.pi) * 42);
    if (light.sun != null) glow(canvas, orb, 54, const Color(0xFFFFE08A), 1);
    canvas.drawCircle(orb, 19, Paint()..color = light.sun == null ? const Color(0xFFFFF1CC) : const Color(0xFFFFD562));
    if (light.sun == null) moonShade(canvas, orb, 19, around.feast.day, _mix(light.skyTop, light.skyLow, 0.3));
    // the city, as it is from the window
    final far = Paint()..color = _mix(light.skyLow, const Color(0xFF35507A), 0.32);
    for (final (x, w, h) in const [(8.0, 34.0, 34.0), (52.0, 26.0, 52.0), (92.0, 40.0, 38.0), (206.0, 44.0, 36.0), (262.0, 28.0, 56.0), (300.0, 44.0, 40.0), (340.0, 30.0, 48.0)]) {
      canvas.drawRect(Rect.fromLTWH(x, ground - h, w, h), far);
    }
    canvas
      ..drawCircle(const Offset(168, ground - 38), 24, far)
      ..drawRect(const Rect.fromLTWH(144, ground - 38, 48, 40), far)
      ..drawRect(const Rect.fromLTWH(196, ground - 92, 7, 92), far)
      ..drawCircle(const Offset(199.5, ground - 94), 5, far);
    // the field runs on past the garden
    c.drawPath(
        Path()
          ..moveTo(-6, ground)
          ..quadraticBezierTo(180, ground - 14, size.width + 6, ground)
          ..lineTo(size.width + 6, size.height + 6)
          ..lineTo(-6, size.height + 6)
          ..close(),
        fillP(_multiply(const Color(0xFFA9C486), _mix(Colors.white, gardenNight, light.stars))));
    if (around.weather == Weather.spring) {
      for (var i = 0; i < 9; i++) {
        final at = Offset(i.isEven ? 6.0 + i * 2 : 354.0 - i * 2, ground + 40 + i * 21);
        canvas
          ..drawCircle(at, 3.4, Paint()..color = const Color(0xFFF3B7C0))
          ..drawCircle(at, 1.4, Paint()..color = const Color(0xFFE2AC48));
      }
    }
  }

  @override
  bool shouldRepaint(_FieldPainter old) => old.around != around;
}

/// Lights over the hedge in Ramadan, and flags on a feast.
class _LightsPainter extends CustomPainter {
  final Ambience around;
  const _LightsPainter(this.around);

  @override
  void paint(Canvas canvas, Size size) {
    if (!around.ramadan && !around.eid) return;
    final line = Path()..moveTo(-4, 84);
    const n = 9;
    Offset at(int i) => Offset(size.width * (i + 0.5) / n, 88 + math.sin((i + 0.5) / n * math.pi) * 14);
    for (var i = 0; i < n; i++) {
      line.lineTo(at(i).dx, at(i).dy);
    }
    line.lineTo(size.width + 4, 84);
    canvas.drawPath(line, strokeP(const Color(0xFF6B4630), 1.3));
    const flags = [Color(0xFFB8564B), Color(0xFFE2AC48), Color(0xFF4F8472), Color(0xFF6F93B0)];
    final c = _hand(canvas);
    for (var i = 0; i < n; i++) {
      final p = at(i);
      if (around.eid) {
        c.drawPath(Path()..addPolygon([p + const Offset(-8, 0), p + const Offset(8, 0), p + const Offset(0, 15)], true), fillP(flags[i % 4]));
      } else {
        glow(canvas, p + const Offset(0, 8), 22, const Color(0xFFFFC65A), 0.6 + around.light.stars);
        c.drawPath(Path()..addPolygon([p + const Offset(-3, 1), p + const Offset(3, 1), p + const Offset(6, 7), p + const Offset(3, 15), p + const Offset(-3, 15), p + const Offset(-6, 7)], true), fillP(const Color(0xFFFFD562)));
      }
    }
  }

  @override
  bool shouldRepaint(_LightsPainter old) => old.around != around;
}
