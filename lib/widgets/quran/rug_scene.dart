import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../illustrations/base.dart' show fillP, strokeP;

const _ink = Color(0xFF4A3A2A);

/// One place round the rug.
class RugSeat {
  final bool taken, you, lit; // lit: reading a part right now
  final int look; // which clothes and headwear
  final double arrive; // 1 seated; below 1 still walking in
  const RugSeat({this.taken = false, this.you = false, this.lit = false, this.look = 0, this.arrive = 1});
}

/// Where things sit on the rug, seen at a slight angle.
class RugGeometry {
  final Size size;
  const RugGeometry(this.size);
  Offset get c => Offset(size.width / 2, size.height * 0.575);
  double get rx => size.width * 0.46;
  double get ry => rx * 0.6;
  static const ring = 0.72;
  double angle(int i, int n) => math.pi / 2 + i * 2 * math.pi / n;
  Offset seat(int i, int n) {
    final a = angle(i, n);
    return c + Offset(math.cos(a) * rx * ring, math.sin(a) * ry * ring);
  }

  /// Nearer places draw a little bigger.
  double depth(int i, int n) => 0.84 + 0.24 * (math.sin(angle(i, n)) + 1) / 2;
  double unit(int i, int n) => size.width / 42 * depth(i, n);

  /// Whether a point sits inside the rug, a little in from its edge.
  bool inside(Offset p, [double inset = 0.93]) {
    final d = p - c;
    return math.pow(d.dx / (rx * inset), 2) + math.pow(d.dy / (ry * inset), 2) <= 1;
  }
}

/// The order places fill in: yours at the front, then both ways round, so a
/// few people sit evenly about you.
List<int> seatOrder(int n) => [0, for (var k = 1; k < n; k++) k.isOdd ? (k + 1) ~/ 2 : n - k ~/ 2];

const _clothes = [Color(0xFF3F6E8C), Color(0xFF7A5C8E), Color(0xFF5E7F5A), Color(0xFFB0603F), Color(0xFF3C4A5E), Color(0xFFC49A3E), Color(0xFF8C4A5A), Color(0xFF6E6A62)];
const _wraps = [Color(0xFFF3EEE2), Color(0xFF2F3B4F), Color(0xFF3A2A22), Color(0xFFE9E2D6), Color(0xFF3A2A22), Color(0xFFD9C3A5), Color(0xFFF3EEE2), Color(0xFF6B4E6E)];
const _heads = [0, 1, 2, 3, 2, 1, 0, 1]; // 0 cap, 1 hijab, 2 hair, 3 shemagh
const _skins = [Color(0xFFE8C4A0), Color(0xFFC99A6E), Color(0xFF8D5A3B), Color(0xFFF1D2B6), Color(0xFFB07B52)];

/// A woven rug in the room, lit by a lantern above, with the stand and the
/// open mushaf in the middle and people sitting round it on cushions, facing
/// it. Nobody has a face or a name here: the circle is the point.
class RugScenePainter extends CustomPainter {
  final List<RugSeat> seats;
  final double breathe; // 0 to 1, a slow rise and fall
  final int lights; // those reading elsewhere, shown round the rug when you sit alone
  const RugScenePainter(this.seats, {this.breathe = 0, this.lights = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final g = RugGeometry(size);
    final c = g.c, rx = g.rx, ry = g.ry;
    final n = seats.length;

    // the lantern's light falls on the floor
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(colors: [const Color(0xFFF6D58A).withValues(alpha: 0.42), const Color(0xFFF6D58A).withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: c - Offset(0, ry * 0.5), radius: rx * 1.2)),
    );
    _lantern(canvas, Offset(c.dx, size.height * 0.035), size.width / 46);

    // shadow, fringe, then the weave
    canvas.drawOval(Rect.fromCenter(center: c + Offset(0, ry * 0.07), width: rx * 2.1, height: ry * 2.12), fillP(const Color(0x1F3A2A1A)));
    final fringe = strokeP(const Color(0xFFE8DCC2), 1.3)..strokeCap = StrokeCap.round;
    for (var k = 0; k < 90; k++) {
      final a = k * 2 * math.pi / 90;
      final p = c + Offset(math.cos(a) * rx, math.sin(a) * ry);
      canvas.drawLine(p, p + Offset(math.cos(a) * 6, math.sin(a) * 4), fringe);
    }
    Rect o(double f) => Rect.fromCenter(center: c, width: rx * 2 * f, height: ry * 2 * f);
    canvas.drawOval(o(1), fillP(const Color(0xFF8E4630)));
    // cream diamonds woven into the outer band
    for (var k = 0; k < 36; k++) {
      final a = k * 2 * math.pi / 36;
      final p = c + Offset(math.cos(a) * rx * 0.95, math.sin(a) * ry * 0.95);
      final d = Path()
        ..moveTo(p.dx, p.dy - 2.6)
        ..lineTo(p.dx + 2.6, p.dy)
        ..lineTo(p.dx, p.dy + 2.6)
        ..lineTo(p.dx - 2.6, p.dy)
        ..close();
      canvas.drawPath(d, fillP(const Color(0xFFE9D6AE).withValues(alpha: 0.85)));
    }
    canvas.drawOval(o(0.9), fillP(const Color(0xFFE6CFA2)));
    canvas.drawOval(o(0.86), fillP(const Color(0xFFB8643F)));
    // the weave: fine rows across the field
    canvas.save();
    canvas.clipPath(Path()..addOval(o(0.86)));
    final row = strokeP(const Color(0xFF7E3E2A).withValues(alpha: 0.13), 0.8);
    for (var y = c.dy - ry; y < c.dy + ry; y += 3.2) {
      canvas.drawLine(Offset(c.dx - rx, y), Offset(c.dx + rx, y), row);
    }
    canvas.restore();
    canvas.drawOval(o(0.83), strokeP(const Color(0xFFE6CFA2).withValues(alpha: 0.8), 1.1));
    // the middle medallion
    canvas.drawOval(o(0.38), fillP(const Color(0xFFE6CFA2)));
    canvas.drawOval(o(0.3), fillP(const Color(0xFF5E7F68).withValues(alpha: 0.85)));
    canvas.drawOval(o(0.38), strokeP(const Color(0xFF7E3E2A).withValues(alpha: 0.6), 1.1));
    // pencil lines round the edge, twice, as if drawn by hand
    canvas.drawOval(o(1), strokeP(_ink.withValues(alpha: 0.55), 1.4));
    canvas.drawOval(o(1).shift(const Offset(0.8, -0.6)), strokeP(_ink.withValues(alpha: 0.18), 1));
    canvas.drawOval(o(0.9), strokeP(_ink.withValues(alpha: 0.25), 0.9));

    // lights round the rug for those reading elsewhere, clear of the front
    for (var i = 0; i < math.min(lights, 18); i++) {
      final a = math.pi / 2 + 0.7 + (i + 0.5) * (2 * math.pi - 1.4) / math.min(lights, 18);
      final at = c + Offset(math.cos(a) * rx * 1.1, math.sin(a) * ry * 1.14);
      final glow = 0.5 + 0.5 * math.sin((breathe + i / 7) * 2 * math.pi);
      canvas.drawCircle(at, 7, fillP(const Color(0xFFF2C66D).withValues(alpha: 0.32 * glow)));
      canvas.drawCircle(at, 2.6, fillP(const Color(0xFFE0A93E).withValues(alpha: 0.65 + 0.3 * glow)));
    }

    // back to front: cushions and people, and the stand in its place
    final order = [for (var i = 0; i < n; i++) i]..sort((a, b) => g.seat(a, n).dy.compareTo(g.seat(b, n).dy));
    var standDone = false;
    for (final i in order) {
      if (!standDone && g.seat(i, n).dy > c.dy) {
        _stand(canvas, c, rx);
        standDone = true;
      }
      _place(canvas, g, i, n, seats[i]);
    }
    if (!standDone) _stand(canvas, c, rx);
  }

  void _lantern(Canvas canvas, Offset top, double u) {
    canvas.drawLine(top, top + Offset(0, u * 1.6), strokeP(_ink.withValues(alpha: 0.5), 1));
    final body = Rect.fromCenter(center: top + Offset(0, u * 2.8), width: u * 1.6, height: u * 2.2);
    canvas.drawCircle(body.center, u * 2.4, fillP(const Color(0xFFF6D58A).withValues(alpha: 0.35)));
    canvas.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(u * 0.5)), fillP(const Color(0xFFF2C66D)));
    canvas.drawRRect(RRect.fromRectAndRadius(body, Radius.circular(u * 0.5)), strokeP(_ink.withValues(alpha: 0.6), 1.1));
    canvas.drawLine(body.topCenter, body.bottomCenter, strokeP(_ink.withValues(alpha: 0.35), 0.9));
  }

  void _stand(Canvas canvas, Offset c, double rx) {
    final w = rx * 0.17;
    final legs = strokeP(const Color(0xFF7A4E33), w * 0.22)..strokeCap = StrokeCap.round;
    canvas.drawLine(c + Offset(-w, w * 0.5), c + Offset(w * 0.7, -w * 0.55), legs);
    canvas.drawLine(c + Offset(w, w * 0.5), c + Offset(-w * 0.7, -w * 0.55), legs);
    for (final side in const [-1.0, 1.0]) {
      final page = Path()
        ..moveTo(c.dx, c.dy - w * 0.45)
        ..quadraticBezierTo(c.dx + side * w * 0.5, c.dy - w * 0.62, c.dx + side * w * 1.05, c.dy - w * 0.5)
        ..lineTo(c.dx + side * w * 1.05, c.dy - w * 1.15)
        ..quadraticBezierTo(c.dx + side * w * 0.5, c.dy - w * 1.3, c.dx, c.dy - w * 1.08)
        ..close();
      canvas.drawPath(page, fillP(const Color(0xFFFFFBF2)));
      canvas.drawPath(page, strokeP(_ink.withValues(alpha: 0.6), 1.1));
    }
    canvas.drawLine(c - Offset(0, w * 1.08), c - Offset(0, w * 0.45), strokeP(const Color(0xFF4F8F6E), 1.4));
  }

  void _place(Canvas canvas, RugGeometry g, int i, int n, RugSeat s) {
    final u = g.unit(i, n);
    final seat = g.seat(i, n);
    final a = g.angle(i, n);
    // the cushion: quiet when nobody sits there
    final cushion = Rect.fromCenter(center: seat, width: u * 3.8, height: u * 1.5);
    final empty = !s.taken;
    canvas.drawOval(cushion.shift(Offset(0, u * 0.25)), fillP(const Color(0x22000000)));
    canvas.drawOval(
        cushion,
        fillP(s.you
            ? const Color(0xFFCFE3D4)
            : empty
                ? const Color(0xFFD9B68C).withValues(alpha: 0.55)
                : const Color(0xFFD9A774)));
    canvas.drawOval(cushion, strokeP(_ink.withValues(alpha: empty ? 0.18 : 0.4), 1));
    if (empty) return;

    // walking in from beyond the rug, then sitting down
    final walk = (s.arrive / 0.72).clamp(0.0, 1.0);
    final sit = ((s.arrive - 0.72) / 0.28).clamp(0.0, 1.0);
    final from = seat + Offset(math.cos(a) * g.rx * 0.6, math.sin(a) * g.ry * 0.6 + (math.sin(a) < 0 ? -u * 2 : u * 2));
    final at = Offset.lerp(from, seat, Curves.easeOut.transform(walk))!;
    final bob = walk < 1 ? (math.sin(walk * math.pi * 6)).abs() * u * 0.35 : 0.0;
    final rise = (1 - Curves.easeInOut.transform(sit)) * u * 1.5 + bob;
    final lean = -math.cos(a); // toward the middle
    final away = math.sin(a) > 0.25; // the near side: seen from behind
    final breath = math.sin((breathe + i / n) * 2 * math.pi) * u * 0.07;
    final look = s.look % _clothes.length;
    final cloth = s.you ? const Color(0xFF4F8F6E) : _clothes[look];

    if (s.lit) canvas.drawCircle(at - Offset(0, u * 1.8), u * 2.6, fillP(const Color(0xFFF2C66D).withValues(alpha: 0.28)));
    // legs, while still standing
    if (sit < 1) {
      final leg = strokeP(const Color(0xFF3A2E26).withValues(alpha: 1 - sit), u * 0.42)..strokeCap = StrokeCap.round;
      final step = math.sin(walk * math.pi * 6) * u * 0.4;
      canvas.drawLine(at - Offset(u * 0.5, rise - u * 0.1), at + Offset(-u * 0.5 + step, u * 0.2), leg);
      canvas.drawLine(at - Offset(-u * 0.5, rise - u * 0.1), at + Offset(u * 0.5 - step, u * 0.2), leg);
    }
    // the robe, sitting cross-legged
    final b = at - Offset(0, rise);
    final robe = Path()
      ..moveTo(b.dx - u * 1.6, b.dy + u * 0.1)
      ..quadraticBezierTo(b.dx - u * 1.7, b.dy - u * 1.5, b.dx - u * 0.85 + lean * u * 0.2, b.dy - u * 2.3 + breath)
      ..lineTo(b.dx + u * 0.85 + lean * u * 0.2, b.dy - u * 2.3 + breath)
      ..quadraticBezierTo(b.dx + u * 1.7, b.dy - u * 1.5, b.dx + u * 1.6, b.dy + u * 0.1)
      ..quadraticBezierTo(b.dx, b.dy + u * 0.55, b.dx - u * 1.6, b.dy + u * 0.1)
      ..close();
    canvas.drawPath(robe, fillP(cloth));
    canvas.drawPath(robe, strokeP(_ink.withValues(alpha: 0.5), 1));
    // a fold down the back or the front
    canvas.drawLine(b + Offset(lean * u * 0.15, -u * 2.1 + breath), b + Offset(lean * u * 0.05, -u * 0.2), strokeP(_ink.withValues(alpha: 0.18), 0.9));

    // the head, turned to the middle, with no face
    final h = b + Offset(lean * u * 0.45, -u * 3.05 + breath);
    final r = u * 0.78;
    final skin = _skins[(look * 3 + i) % _skins.length];
    final wrap = s.you ? const Color(0xFFF3EEE2) : _wraps[look];
    switch (s.you ? 0 : _heads[look]) {
      case 1: // hijab: falls onto the shoulders
        final drape = Path()
          ..addOval(Rect.fromCircle(center: h + Offset(0, r * 0.1), radius: r * 1.2))
          ..moveTo(h.dx - r * 1.15, h.dy + r * 0.2)
          ..lineTo(h.dx - r * 1.5, h.dy + r * 1.7)
          ..lineTo(h.dx + r * 1.5, h.dy + r * 1.7)
          ..lineTo(h.dx + r * 1.15, h.dy + r * 0.2)
          ..close();
        canvas.drawPath(drape, fillP(wrap));
        canvas.drawPath(drape, strokeP(_ink.withValues(alpha: 0.45), 1));
        if (!away) canvas.drawOval(Rect.fromCenter(center: h + Offset(lean * r * 0.2, r * 0.15), width: r * 1.2, height: r * 1.4), fillP(skin));
      case 3: // shemagh, red on white
        canvas.drawCircle(h, r, fillP(skin));
        final cloth3 = Path()
          ..addOval(Rect.fromCircle(center: h - Offset(0, r * 0.12), radius: r * 1.12))
          ..moveTo(h.dx - r * 1.1, h.dy)
          ..lineTo(h.dx - r * 1.3, h.dy + r * 1.5)
          ..lineTo(h.dx + r * 1.3, h.dy + r * 1.5)
          ..lineTo(h.dx + r * 1.1, h.dy)
          ..close();
        canvas.drawPath(cloth3, fillP(wrap));
        for (var k = 0; k < 7; k++) {
          canvas.drawCircle(h + Offset(math.cos(k * 0.9) * r * 0.75, math.sin(k * 0.9) * r * 0.6 - r * 0.15), r * 0.09, fillP(const Color(0xFFB23A32)));
        }
        canvas.drawPath(cloth3, strokeP(_ink.withValues(alpha: 0.45), 1));
        if (!away) canvas.drawOval(Rect.fromCenter(center: h + Offset(lean * r * 0.2, r * 0.25), width: r * 1.1, height: r * 1.1), fillP(skin));
        canvas.drawArc(Rect.fromCircle(center: h - Offset(0, r * 0.15), radius: r * 0.95), math.pi * 1.1, math.pi * 0.8, false, strokeP(const Color(0xFF2B2420), r * 0.22));
      default: // a cap, or hair
        canvas.drawCircle(h, r, fillP(away && _heads[look] == 2 && !s.you ? wrap : skin));
        if (!away || _heads[look] != 2 || s.you) {
          canvas.drawArc(Rect.fromCircle(center: h, radius: r), math.pi, math.pi, true, fillP(wrap));
        }
        canvas.drawCircle(h, r, strokeP(_ink.withValues(alpha: 0.45), 1));
    }
  }

  @override
  bool shouldRepaint(RugScenePainter old) => true;
}

/// The world halaqa on the rug: you at the front, those on your page round
/// you, and each newcomer walking in and sitting down. Alone, the empty
/// places are left out and those reading elsewhere glow round the rug.
class HalaqaScene extends StatefulWidget {
  final int here, elsewhere;
  final double width;
  const HalaqaScene({super.key, required this.here, this.elsewhere = 0, this.width = 320});

  @override
  State<HalaqaScene> createState() => _HalaqaSceneState();
}

class _HalaqaSceneState extends State<HalaqaScene> with TickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  late final _arrive = AnimationController(vsync: this, duration: const Duration(milliseconds: 2800), value: 1);
  int _from = 0; // readers already seated when the newest began walking in

  @override
  void didUpdateWidget(HalaqaScene old) {
    super.didUpdateWidget(old);
    if (widget.here > old.here) {
      _from = old.here;
      _arrive.forward(from: 0);
    } else if (widget.here < old.here) {
      _from = widget.here;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    _arrive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final others = widget.here;
    final alone = others == 0 && widget.elsewhere > 0;
    final n = alone ? 1 : (others + 1).clamp(8, 12);
    final order = seatOrder(n);
    return SizedBox(
      width: widget.width,
      height: widget.width * 0.72,
      child: AnimatedBuilder(
        animation: Listenable.merge([_breath, _arrive]),
        builder: (context, _) {
          final seats = List.generate(n, (_) => const RugSeat());
          for (var k = 0; k < math.min(others + 1, n); k++) {
            final i = order[k];
            seats[i] = RugSeat(taken: true, you: k == 0, look: k * 3 + 1, arrive: k > _from ? _arrive.value : 1);
          }
          return CustomPaint(painter: RugScenePainter(seats, breathe: _breath.value, lights: alone ? widget.elsewhere : 0));
        },
      ),
    );
  }
}
