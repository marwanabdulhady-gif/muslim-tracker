import 'package:flutter/material.dart';

import '../../logic/room_look.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/room.dart';

/// The walls and floor going on past the drawn room, so it's all around you.
class RoomBeyond extends CustomPainter {
  final double night;
  final RoomLook look;

  /// How many rooms wide its picture is.
  static const rooms = 3.0;
  const RoomBeyond(this.night, [this.look = RoomLook.korrasti]);
  @override
  void paint(Canvas plain, Size size) {
    plain.translate(roomSize.width, roomSize.height);
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    Path poly(List<Offset> p) => Path()..addPolygon(p, true);
    if (look == RoomLook.reef) {
      // all but the room itself, which is drawn closer
      plain.save();
      plain.clipPath(Path.combine(PathOperation.difference, Path()..addRect(const Rect.fromLTRB(-360, -352, 720, 704)), poly([roomAt(0, 10), roomAt(0, 10, 8), roomAt(0, 0, 8), roomAt(10, 0, 8), roomAt(10, 0), roomAt(10, 10)])));
    plain.saveLayer(null, Paint()); // its edge is softened once, so no seam shows
      countryShell(plain, c);
      if (night > 0.02) {
        plain.drawRect(const Rect.fromLTRB(-360, -352, 720, 704), Paint()
          ..blendMode = BlendMode.multiply
          ..color = Color.lerp(Colors.white, const Color(0xFFB4B2D6), night)!);
      }
      plain.restore();
      plain.restore();
      return;
    }
    final colors = roomColors(look), sage = colors.left, sand = colors.right, boards = colors.boards;
    final parts = [
      (poly([roomAt(0, 0, 8), roomAt(0, 16, 8), roomAt(0, 16, 26), roomAt(0, 0, 26)]), sage),
      (poly([roomAt(0, 10, 0), roomAt(0, 16, 0), roomAt(0, 16, 8), roomAt(0, 10, 8)]), sage),
      (poly([roomAt(0, 0, 8), roomAt(16, 0, 8), roomAt(16, 0, 26), roomAt(0, 0, 26)]), sand),
      (poly([roomAt(10, 0, 0), roomAt(16, 0, 0), roomAt(16, 0, 8), roomAt(10, 0, 8)]), sand),
      (poly([roomAt(0, 9.8), roomAt(9.8, 9.8), roomAt(9.8, 0), roomAt(24, 0), roomAt(24, 24), roomAt(0, 24)]), boards),
    ];
    for (final (p, col) in parts) {
      plain.drawPath(p, Paint()..color = Color.lerp(const Color(0xFFFFFBF2), col, 0.86)!);
      plain.save();
      plain.clipPath(p);
      final box = p.getBounds();
      final pen = Paint()
        ..color = Colors.white.withValues(alpha: 0.22)
        ..strokeWidth = 0.9;
      for (var x = box.left - box.height; x < box.right; x += 5.2) {
        plain.drawLine(Offset(x, box.bottom), Offset(x + box.height * 0.75, box.top), pen);
      }
      plain.restore();
    }
    for (var i = 10; i < 24; i++) {
      c.drawLine(roomAt(0, i.toDouble()), roomAt(24, i.toDouble()), strokeP(const Color(0x66946038), 0.9));
    }
    for (var i = 1; i < 10; i++) {
      c.drawLine(roomAt(10, i.toDouble()), roomAt(24, i.toDouble()), strokeP(const Color(0x66946038), 0.9));
    }
    c.drawLine(roomAt(0, 0, 8), roomAt(0, 0, 26), strokeP(const Color(0x88705038), 1.2));
    // a wooden rail along both walls
    for (final (a, b) in [(roomAt(0, 0, 8), roomAt(0, 16, 8)), (roomAt(0, 0, 8), roomAt(16, 0, 8))]) {
      c.drawLine(a, b, strokeP(const Color(0xFFB9824F), 2.6));
    }
    if (night > 0.02) {
      for (final (p, _) in parts) {
        plain.drawPath(p, Paint()
          ..blendMode = BlendMode.multiply
          ..color = Color.lerp(Colors.white, const Color(0xFFB4B2D6), night)!);
      }
    }
  }

  @override
  bool shouldRepaint(RoomBeyond old) => old.night != night || old.look != look;
}
