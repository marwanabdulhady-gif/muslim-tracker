part of 'room.dart';

/// The halaqa in the middle of the room's floor.
const halaqaMid = (x: 5.0, y: 5.2), halaqaRing = 2.95, _rugR = 3.8;

/// The place of seat [i] of [n] round the rug, on the floor; the first is the
/// nearest, at the front.
Offset halaqaSeat(int i, int n) {
  final a = math.pi / 4 + i * 2 * math.pi / n;
  return roomAt(halaqaMid.x + math.cos(a) * halaqaRing, halaqaMid.y + math.sin(a) * halaqaRing);
}

/// A big round rug, woven, with its fringe; a cushion for each place round
/// it; and the mushaf open on its stand in the middle. Drawn with the room's
/// own crayon, over [RoomPainter] with its floor cleared.
class HalaqaRugPainter extends CustomPainter {
  final RoomLook look;
  final List<bool> taken, lit; // one for each place
  final int lights; // those reading elsewhere: small lights round the rug
  final double glow; // 0 to 1, how the lights breathe
  final bool stand; // the mushaf on its stand in the middle
  const HalaqaRugPainter({required this.look, required this.taken, this.lit = const [], this.lights = 0, this.glow = 0, this.stand = true});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / roomSize.width);
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    final mid = roomAt(halaqaMid.x, halaqaMid.y);
    final colours = roomColors(look);
    final band = look == RoomLook.korrasti ? _clay : colours.seat;
    // a soft shadow under the rug, then its fringe
    canvas.drawOval(_disc(mid + const Offset(0, 4), _rugR + 0.05), Paint()
      ..color = const Color(0x2A3A2A1A)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
    for (var k = 0; k < 72; k++) {
      final a = k * 2 * math.pi / 72;
      final p = mid + Offset(math.cos(a) * _rugR * 24, math.sin(a) * _rugR * 12.3);
      c.drawLine(p, p + Offset(math.cos(a) * 3.6, math.sin(a) * 1.9), strokeP(_tint(_gold, 0.55), 1.1));
    }
    c
      ..drawOval(_disc(mid, _rugR), fillP(band))
      ..drawOval(_disc(mid, _rugR * 0.85), fillP(_cream))
      ..drawOval(_disc(mid, _rugR * 0.79), fillP(colours.rug))
      ..drawOval(_disc(mid, _rugR * 0.62), strokeP(_tint(_gold, 0.1), 1.4))
      ..drawOval(_disc(mid, 1.1), fillP(_tint(_gold)))
      ..drawOval(_disc(mid, 0.8), fillP(colours.rugLight));
    // the woven band: cream diamonds all round
    for (var k = 0; k < 32; k++) {
      final a = k * 2 * math.pi / 32;
      final p = mid + Offset(math.cos(a) * _rugR * 0.925 * 24, math.sin(a) * _rugR * 0.925 * 12.3);
      c.drawPath(_poly([p + const Offset(0, -3), p + const Offset(4, 0), p + const Offset(0, 3), p + const Offset(-4, 0)]), fillP(_cream));
    }
    // small knots in the field, as on the room's own carpet
    for (var k = 0; k < 10; k++) {
      final a = k * 2 * math.pi / 10 + 0.3;
      c.drawCircle(mid + Offset(math.cos(a) * 1.8 * 24, math.sin(a) * 1.8 * 12.3), 1.8, fillP(_gold));
    }
    // a small light round the rug for each one reading somewhere else,
    // leaving the front clear
    final shown = math.min(lights, 16);
    for (var i = 0; i < shown; i++) {
      final a = math.pi / 4 + 0.75 + (i + 0.5) * (2 * math.pi - 1.5) / shown;
      final p = roomAt(halaqaMid.x + math.cos(a) * (_rugR + 0.5), halaqaMid.y + math.sin(a) * (_rugR + 0.5)) - const Offset(0, 6);
      final g = 0.55 + 0.45 * math.sin((glow + i / 5) * 2 * math.pi);
      canvas.drawCircle(p, 7, Paint()
        ..color = const Color(0xFFF6D58A).withValues(alpha: 0.5 * g)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4));
      canvas.drawCircle(p, 2.2, Paint()..color = const Color(0xFFF2C66D).withValues(alpha: 0.75 + 0.25 * g));
    }
    // a cushion at each place: quieter where nobody sits yet
    final n = taken.length;
    for (var i = 0; i < n; i++) {
      final at = halaqaSeat(i, n);
      final on = taken[i];
      final tint = [_blue, _red, _green, _gold, _clay, _blue][i % 6];
      if (i < lit.length && lit[i]) {
        canvas.drawCircle(at - const Offset(0, 22), 26, Paint()
          ..color = const Color(0x40F6D58A)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
      }
      c
        ..drawOval(_disc(at + const Offset(0, 2.5), 0.72), fillP(_shade(on ? tint : _tint(tint, 0.55))))
        ..drawOval(_disc(at, 0.72), fillP(on ? tint : _tint(tint, 0.55)))
        ..drawOval(_disc(at, 0.5), strokeP(_cream, 1.1));
    }
    if (!stand) return canvas.restore();
    // the stand in the middle, and the mushaf open on it
    final s = mid + const Offset(0, 2);
    c
      ..drawLine(s + const Offset(-12, 1), s + const Offset(10, -14), strokeP(_dark, 3.6))
      ..drawLine(s + const Offset(12, 1), s + const Offset(-10, -14), strokeP(_dark, 3.6));
    for (final side in const [-1.0, 1.0]) {
      Path leaf(double by) => Path()
        ..moveTo(s.dx, s.dy - 12 - by)
        ..quadraticBezierTo(s.dx + side * 9, s.dy - 21 - by, s.dx + side * 18, s.dy - 18 - by)
        ..lineTo(s.dx + side * 17, s.dy - 7 - by)
        ..quadraticBezierTo(s.dx + side * 9, s.dy - 9 - by, s.dx, s.dy - 2 - by)
        ..close();
      c
        ..drawPath(leaf(-2), fillP(_green))
        ..drawPath(leaf(0), fillP(_cream));
      for (var l = 0; l < 3; l++) {
        c.drawLine(s + Offset(side * 4, -12.5 + l * 3), s + Offset(side * 13, -15.5 + l * 3), strokeP(_dark.withValues(alpha: 0.6), 0.7));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(HalaqaRugPainter old) => old.lights != lights || old.glow != glow || old.look != look || old.taken.length != taken.length || !_same(old.taken, taken) || !_same(old.lit, lit);
  static bool _same(List<bool> a, List<bool> b) => a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);
}

/// The halaqa as a small picture, for a button or a badge: the same rug from
/// the same corner, with [people] sitting round the mushaf.
class HalaqaIconPainter extends CustomPainter {
  final int people;
  final RoomLook look;
  const HalaqaIconPainter(this.people, {this.look = RoomLook.korrasti});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    final mid = Offset(size.width / 2, size.height * 0.62);
    Rect o(double f) => Rect.fromCenter(center: mid, width: s * 0.96 * f, height: s * 0.5 * f);
    final colours = roomColors(look);
    c
      ..drawOval(o(1), fillP(look == RoomLook.korrasti ? _clay : colours.seat))
      ..drawOval(o(0.82), fillP(_cream))
      ..drawOval(o(0.74), fillP(colours.rug));
    // the open book on its stand
    final b = mid - Offset(0, s * 0.03);
    c.drawPath(_poly([b + Offset(-s * 0.13, -s * 0.02), b + Offset(0, s * 0.03), b + Offset(s * 0.13, -s * 0.02), b + Offset(s * 0.13, -s * 0.1), b + Offset(0, -s * 0.05), b + Offset(-s * 0.13, -s * 0.1)]), fillP(_cream));
    final n = people.clamp(0, 6);
    if (n == 0) return;
    const clothes = [Color(0xFF4F8472), Color(0xFFB8564B), Color(0xFF6F93B0), Color(0xFFE2AC48), Color(0xFF8A5B38), Color(0xFF9C6FA8)];
    final seats = [
      for (var i = 0; i < n; i++)
        () {
          final a = math.pi / 2 + i * 2 * math.pi / n + 0.35;
          return mid + Offset(math.cos(a) * s * 0.34, math.sin(a) * s * 0.17);
        }(),
    ]..sort((x, y) => x.dy.compareTo(y.dy));
    for (final (i, at) in seats.indexed) {
      final u = s * 0.055;
      c
        ..drawOval(Rect.fromCenter(center: at, width: u * 3, height: u * 1.3), fillP(_shade(_gold, 0.1)))
        ..drawPath(Path()..addRRect(RRect.fromRectAndCorners(Rect.fromCenter(center: at - Offset(0, u * 1.1), width: u * 2.2, height: u * 2.2), topLeft: Radius.circular(u), topRight: Radius.circular(u))), fillP(clothes[i % clothes.length]))
        ..drawCircle(at - Offset(0, u * 2.75), u * 0.75, fillP(const Color(0xFFE2B48C)));
    }
  }

  @override
  bool shouldRepaint(HalaqaIconPainter old) => old.people != people || old.look != look;
}
