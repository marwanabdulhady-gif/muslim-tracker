import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';

import '../../logic/day_light.dart';
import '../../logic/prayer_schedule.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';

/// The sky outside, coloured in at the top of today's page. The sun crosses
/// it from sunrise to Maghrib and the moon after that, in tonight's shape;
/// clouds drift, birds pass and stars come out in between.
class SkyStrip extends ConsumerWidget {
  static const height = 112.0;
  const SkyStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final light = ref.watch(dayLightProvider);
    final now = currentTime(ref);
    // The Hijri day turns at Maghrib.
    final night = light.part == DayPart.maghrib || light.part == DayPart.isha ? now.add(const Duration(days: 1)) : now;
    return ExcludeSemantics(
      child: SkyPicture(light: light, moonDay: HijriCalendar.fromDate(night).hDay),
    );
  }
}

class SkyPicture extends StatefulWidget {
  final DayLight light;
  final int moonDay; // day of the Hijri month
  const SkyPicture({super.key, required this.light, required this.moonDay});

  @override
  State<SkyPicture> createState() => _SkyPictureState();
}

class _SkyPictureState extends State<SkyPicture> with SingleTickerProviderStateMixin {
  static const _seconds = 96, _fps = 8;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: _seconds))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final ink = context.palette.ink;
    final dark = context.isDark;
    return SizedBox(
      height: SkyStrip.height,
      width: double.infinity,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(child: CustomPaint(painter: _SkyPainter(widget.light, context.palette.paper))),
            RepaintBoundary(
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => CustomPaint(
                  painter: _MovingPainter(widget.light, widget.moonDay, still ? 40 : (_c.value * _seconds * _fps).floor(), _seconds * _fps),
                ),
              ),
            ),
            RepaintBoundary(child: CustomPaint(painter: _LandPainter(widget.light, ink, dark))),
          ],
        ),
      ),
    );
  }
}

const _ink = Color(0xFF22304A);

/// Where the ground is at [x] (0 to 1), as a fraction of the height.
double _ground(double x) => 0.84 + 0.05 * math.sin(x * 5.2 + 0.6) + 0.02 * math.sin(x * 13);

/// Crayon going back and forth from the horizon up.
class _SkyPainter extends CustomPainter {
  final DayLight light;
  final Color paper;
  _SkyPainter(this.light, this.paper);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(paper, light.skyTop, 0.72)!, Color.lerp(paper, light.skyLow, 0.72)!],
        ).createShader(rect),
    );
    final rnd = math.Random(11);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.1
      ..strokeCap = StrokeCap.round;
    const slope = 9.0;
    for (double y = -slope; y < size.height + slope; y += 3.7) {
      final path = Path()..moveTo(-4, y + rnd.nextDouble() * 1.5);
      for (double x = 0; x < size.width; x += 38) {
        path.quadraticBezierTo(x + 19, y - slope * (x + 19) / size.width + (rnd.nextDouble() - 0.5) * 3.4, x + 38,
            y - slope * (x + 38) / size.width + (rnd.nextDouble() - 0.5) * 2);
      }
      final t = (y / size.height).clamp(0.0, 1.0);
      pen.color = Color.lerp(light.skyTop, light.skyLow, Curves.easeIn.transform(t))!.withValues(alpha: 0.5 + rnd.nextDouble() * 0.35);
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(_SkyPainter old) => old.light != light || old.paper != paper;
}

/// Hills, a small mosque, houses and a palm, with the windows lit after dark.
class _LandPainter extends CustomPainter {
  final DayLight light;
  final Color ink;
  final bool dark;
  _LandPainter(this.light, this.ink, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    double gy(double x) => _ground(x / w) * h;
    final line = Sketch.pen(dark ? const Color(0xFF10182C) : _ink, width: 1.5);
    final lit = light.stars > 0.3;
    final lamp = Paint()..color = const Color(0xFFFFD66E);

    void shape(Path p, Color c) {
      canvas.drawPath(p, Paint()..color = c);
      canvas.save();
      canvas.clipPath(p);
      final b = p.getBounds();
      final crayon = Paint()
        ..color = Color.lerp(c, _ink, 0.16)!.withValues(alpha: 0.55)
        ..strokeWidth = 1.4;
      for (double x = b.left - b.height; x < b.right; x += 4.2) {
        canvas.drawLine(Offset(x, b.bottom), Offset(x + b.height * 0.8, b.top), crayon);
      }
      canvas.restore();
      canvas.drawPath(p, line);
    }

    Color shade(Color c) => Color.lerp(c, const Color(0xFF2A3658), light.stars * 0.55)!;
    final wall = shade(const Color(0xFFF1E2C4)), dome = shade(const Color(0xFF7FB3A2)), roof = shade(const Color(0xFFD99B74));

    // the mosque
    final m = w * 0.27, base = gy(m) + 4;
    shape(Path()..addRect(Rect.fromLTRB(m - 20, base - 20, m + 20, base)), wall);
    shape(
      Path()
        ..moveTo(m - 15, base - 20)
        ..cubicTo(m - 20, base - 34, m - 6, base - 38, m, base - 45)
        ..cubicTo(m + 6, base - 38, m + 20, base - 34, m + 15, base - 20)
        ..close(),
      dome,
    );
    final t = m + 30;
    shape(Path()..addRect(Rect.fromLTRB(t - 4.5, base - 50, t + 4.5, base)), wall);
    shape(Path()..addRect(Rect.fromLTRB(t - 7, base - 53, t + 7, base - 48)), wall);
    shape(
      Path()
        ..moveTo(t - 4, base - 53)
        ..quadraticBezierTo(t - 5, base - 60, t, base - 67)
        ..quadraticBezierTo(t + 5, base - 60, t + 4, base - 53)
        ..close(),
      dome,
    );
    final door = Path()
      ..moveTo(m - 4.5, base)
      ..lineTo(m - 4.5, base - 8)
      ..quadraticBezierTo(m, base - 15, m + 4.5, base - 8)
      ..lineTo(m + 4.5, base)
      ..close();
    canvas.drawPath(door, lit ? lamp : (Paint()..color = const Color(0xFF8A6A48)));
    canvas.drawPath(door, line);

    // houses
    for (final (x, ww, hh) in [(0.64, 22.0, 18.0), (0.71, 17.0, 25.0)]) {
      final l = w * x, b = gy(l) + 5;
      shape(Path()..addRect(Rect.fromLTWH(l, b - hh, ww, hh)), Color.lerp(wall, roof, x > 0.7 ? 0.25 : 0.55)!);
      for (var i = 0; i < 2; i++) {
        final r = Rect.fromLTWH(l + 4 + i * (ww - 12), b - hh + 5, 4, 5);
        canvas.drawRect(r, lit ? lamp : (Paint()..color = const Color(0xFF7C8AA0)));
        canvas.drawRect(r, Sketch.pen(line.color, width: 0.8));
      }
    }

    // a palm
    final px = w * 0.86, pb = gy(px) + 4;
    final trunk = Path()
      ..moveTo(px, pb)
      ..quadraticBezierTo(px + 5, pb - 18, px + 1, pb - 34);
    canvas.drawPath(trunk, Sketch.pen(shade(const Color(0xFF9A7448)), width: 4));
    final leaf = Sketch.pen(shade(const Color(0xFF5E9263)), width: 2.8);
    for (final (dx, dy) in [(-19.0, 2.0), (-14.0, -10.0), (-3.0, -15.0), (10.0, -12.0), (19.0, -2.0), (13.0, 8.0), (-11.0, 9.0)]) {
      canvas.drawPath(
        Path()
          ..moveTo(px + 1, pb - 34)
          ..quadraticBezierTo(px + 1 + dx * 0.6, pb - 38 + dy - 4, px + 1 + dx, pb - 32 + dy),
        leaf,
      );
    }

    // the ground in front, coloured in and fading into the page
    final land = Path()..moveTo(-4, gy(0));
    for (double x = 0; x <= w + 8; x += 8) {
      land.lineTo(x, gy(x));
    }
    final field = Path.from(land)
      ..lineTo(w + 8, h + 4)
      ..lineTo(-4, h + 4)
      ..close();
    canvas.drawPath(field, Paint()..color = Color.lerp(light.land, Colors.white, dark ? 0 : 0.25)!);
    canvas.save();
    canvas.clipPath(field);
    final grass = Paint()
      ..color = light.land
      ..strokeWidth = 2.2;
    for (double x = -30; x < w; x += 4.6) {
      canvas.drawLine(Offset(x, h + 2), Offset(x + 22, h * 0.72), grass);
    }
    canvas.restore();
    canvas.drawPath(land, line);
    canvas.drawPath(
      Path()
        ..moveTo(-4, h - 1.2)
        ..quadraticBezierTo(w * 0.3, h - 2.4, w * 0.55, h - 1.2)
        ..quadraticBezierTo(w * 0.8, h, w + 4, h - 1.6),
      Sketch.pen(ink.withValues(alpha: 0.7), width: 1.4),
    );
  }

  @override
  bool shouldRepaint(_LandPainter old) => old.light != light || old.ink != ink || old.dark != dark;
}

/// Sun, moon, stars, clouds and birds, drawn like a flip book.
class _MovingPainter extends CustomPainter {
  final DayLight light;
  final int moonDay, frame, frames;
  _MovingPainter(this.light, this.moonDay, this.frame, this.frames);

  Offset _arc(double t, Size s) => Offset(s.width * (0.08 + 0.84 * t), s.height * (0.66 - 0.44 * math.sin(math.pi * t)));

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final loop = frame / frames;
    final hand = (frame ~/ 2) % 3; // the hand shakes a little

    if (light.stars > 0.05) {
      final rnd = math.Random(5);
      for (var i = 0; i < 26; i++) {
        final at = Offset(rnd.nextDouble() * w, rnd.nextDouble() * h * 0.62);
        final twinkle = 0.55 + 0.45 * math.sin(frame * 0.16 + i * 1.9);
        final r = (0.9 + rnd.nextDouble() * 1.5) * (0.7 + 0.5 * twinkle);
        final p = Paint()
          ..color = const Color(0xFFFFF0BF).withValues(alpha: light.stars * twinkle)
          ..strokeWidth = 1
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(at.translate(-r, 0), at.translate(r, 0), p);
        canvas.drawLine(at.translate(0, -r), at.translate(0, r), p);
      }
    }

    if (light.sun case final double t) _sun(canvas, _arc(t, size), hand);
    if (light.moon case final double t) _moon(canvas, _arc(t, size), light.stars);

    final day = 1 - light.stars;
    for (final (at, y, s, laps) in [(0.05, 0.2, 1.0, 1), (0.48, 0.36, 0.72, 2), (0.78, 0.13, 0.85, 1)]) {
      final x = ((at + loop * laps) % 1.0) * (w + 90) - 45;
      _cloud(canvas, Offset(x, h * y), s, Color.lerp(const Color(0xFF8E9AC0), Colors.white, day)!.withValues(alpha: 0.35 + 0.55 * day), day);
    }

    // birds leave in the morning and come home before Maghrib
    if (light.stars < 0.4) {
      for (final (start, dir) in [(0.10, 1), (0.62, -1)]) {
        final u = (loop - start) / 0.24;
        if (u < 0 || u > 1) continue;
        final x = (dir > 0 ? u : 1 - u) * (w + 80) - 40;
        for (var i = 0; i < 4; i++) {
          final flap = (frame + i * 2) % 5 < 2 ? -1.0 : 1.0;
          final c = Offset(x - dir * (i * 11.0), h * 0.3 - 10 * math.sin(u * 3) + (i.isEven ? 1 : -1) * i * 3.0);
          canvas.drawPath(
            Path()
              ..moveTo(c.dx - 5, c.dy - 2.4 * flap)
              ..quadraticBezierTo(c.dx - 2, c.dy - 2.6 * flap, c.dx, c.dy)
              ..quadraticBezierTo(c.dx + 2, c.dy - 2.6 * flap, c.dx + 5, c.dy - 2.4 * flap),
            Sketch.pen(_ink.withValues(alpha: 0.8), width: 1.4),
          );
        }
      }
    }

    // the call to prayer from the minaret
    if (light.adhan) {
      final top = Offset(w * 0.27 + 30, _ground(0.27) * h - 52);
      for (var i = 0; i < 3; i++) {
        final u = ((frame / 14 + i / 3) % 1);
        for (final side in [0.0, math.pi]) {
          canvas.drawArc(Rect.fromCircle(center: top, radius: 10 + u * 20), side - 0.5, 1, false,
              Sketch.pen((light.stars > 0.4 ? const Color(0xFFFFE9A8) : _ink).withValues(alpha: 0.75 * (1 - u)), width: 1.6));
        }
      }
    }
  }

  void _sun(Canvas canvas, Offset c, int hand) {
    const gold = Color(0xFFF7B733);
    canvas.drawCircle(
      c,
      40,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFFFE08A).withValues(alpha: 0.55), const Color(0x00FFE08A)])
            .createShader(Rect.fromCircle(center: c, radius: 40)),
    );
    final turn = frame * 0.012;
    for (var i = 0; i < 10; i++) {
      final a = turn + i * math.pi / 5;
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(c + d * 17, c + d * (21.5 + (i + hand).remainder(3)), Sketch.pen(const Color(0xFFE8952B), width: 2));
    }
    canvas.drawCircle(c, 12.5, Paint()..color = const Color(0xFFFFD25E));
    canvas.save();
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: 12.5)));
    for (double x = -24; x < 14; x += 3.6) {
      canvas.drawLine(c + Offset(x + hand * 0.4, 14), c + Offset(x + 13, -14), Sketch.pen(gold, width: 2));
    }
    canvas.restore();
    canvas.drawCircle(c + Offset(hand * 0.3, 0), 12.7, Sketch.pen(const Color(0xFFB8701C), width: 1.5));
  }

  void _moon(Canvas canvas, Offset c, double shine) {
    const r = 12.0;
    canvas.drawCircle(
      c,
      32,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFFFF3C4).withValues(alpha: 0.4 * shine), const Color(0x00FFF3C4)])
            .createShader(Rect.fromCircle(center: c, radius: 32)),
    );
    canvas.drawPath(moonShape(c, r, moonDay), Paint()..color = const Color(0xFFFFEDB0).withValues(alpha: 0.35 + 0.65 * shine));
    canvas.drawPath(moonShape(c, r, moonDay), Sketch.pen(const Color(0xFFC9A44C).withValues(alpha: 0.35 + 0.65 * shine), width: 1.2));
  }

  void _cloud(Canvas canvas, Offset c, double s, Color color, double day) {
    final p = Path()
      ..moveTo(c.dx - 22 * s, c.dy + 6 * s)
      ..quadraticBezierTo(c.dx - 31 * s, c.dy - 3 * s, c.dx - 18 * s, c.dy - 5 * s)
      ..quadraticBezierTo(c.dx - 13 * s, c.dy - 16 * s, c.dx - 1 * s, c.dy - 9 * s)
      ..quadraticBezierTo(c.dx + 11 * s, c.dy - 15 * s, c.dx + 15 * s, c.dy - 4 * s)
      ..quadraticBezierTo(c.dx + 29 * s, c.dy - 3 * s, c.dx + 22 * s, c.dy + 6 * s)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
    canvas.drawPath(p, Sketch.pen(_ink.withValues(alpha: 0.2 + 0.35 * day), width: 1.3));
  }

  @override
  bool shouldRepaint(_MovingPainter old) => old.frame != frame || old.light != light || old.moonDay != moonDay;
}

/// The lit part of the moon on [day] of the Hijri month: a thin crescent at
/// first, full at the middle, thin again on the other side at the end.
Path moonShape(Offset c, double r, int day) {
  final age = ((day - 0.5) / 29.5).clamp(0.02, 0.98); // 0 new, 0.5 full
  final waxing = age <= 0.5;
  final lit = (1 - math.cos(age * 2 * math.pi)) / 2;
  final box = Rect.fromCircle(center: c, radius: r);
  final bulge = r * (2 * lit - 1); // the inner edge: inwards for a crescent, outwards near full
  final side = waxing ? 1.0 : -1.0;
  final p = Path()..arcTo(box, -math.pi / 2, math.pi * side, true);
  // back up along half an ellipse
  for (var i = 1; i <= 16; i++) {
    final a = math.pi / 2 - math.pi * i / 16;
    p.lineTo(c.dx - side * bulge * math.cos(a), c.dy + r * math.sin(a));
  }
  return p..close();
}
