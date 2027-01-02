import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../logic/room_look.dart';
import '../../providers/preferences_provider.dart' show Care;
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/room.dart';

/// The drawings of the way in: the coach's door and what stands by it, the
/// lights in the room, the curtains, the clothes line and the tea.

const _wood = Color(0xFFB9824F), _dark = Color(0xFF8A5B38), _gold = Color(0xFFE2AC48), _green = Color(0xFF4F8472);
const _red = Color(0xFFB8564B), _cream = Color(0xFFFFF6E3), _ink = Color(0xFF3B2A22);

Path _poly(List<Offset> p) => Path()..addPolygon(p, true);
CrayonCanvas _crayon(Canvas canvas, [int hand = 0]) => CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: _ink, hand: hand);

// ---------------------------------------------------------------- the door

/// Where things are in the picture of the door, which is 390 wide and stands
/// on the paper at [entryFloor].
const entryDoor = Rect.fromLTRB(84, 138, 306, 588), entryFloor = 676.0, entryKnocker = Offset(122, 384);

/// The man's, the woman's and the child's slippers.
const entrySlippers = [Offset(292, 634), Offset(195, 634), Offset(102, 638)];

Path entryArch(Rect r) {
  final h = r.width / 2;
  return Path()
    ..moveTo(r.left, r.bottom)
    ..lineTo(r.left, r.top + h * 1.05)
    ..quadraticBezierTo(r.left + 6, r.top + h * 0.32, r.center.dx, r.top)
    ..quadraticBezierTo(r.right - 6, r.top + h * 0.32, r.right, r.top + h * 1.05)
    ..lineTo(r.right, r.bottom)
    ..close();
}

/// The wall around the door, which is left open: the room is seen through it.
/// [box] is the part of the picture that's drawn.
class HallPainter extends CustomPainter {
  final Rect box;
  const HallPainter(this.box);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..translate(-box.left, -box.top)
      ..clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(box)
        ..addPath(entryArch(entryDoor), Offset.zero));
    final c = _crayon(canvas), l = box.left - 10, r = box.right + 10;
    const sage = Color(0xFFBFD2B4), boards = Color(0xFFE6BD8C);
    final wall = Rect.fromLTRB(l, box.top - 10, r, 604), floor = Rect.fromLTRB(l, 596, r, box.bottom + 10);
    // the paper under the crayon, so nothing shows through it
    canvas.drawRect(box, Paint()..color = const Color(0xFFFFFBF2));
    c.drawRect(wall, fillP(sage));
    canvas.drawRect(wall, Paint()..color = sage.withValues(alpha: 0.62));
    c
      ..drawRect(floor, fillP(boards))
      ..drawRect(Rect.fromLTRB(l, 582, r, 598), fillP(_cream));
    canvas.drawRect(Rect.fromLTRB(l, 600, r, box.bottom + 10), Paint()..color = boards.withValues(alpha: 0.5));
    for (var i = 0; i < 5; i++) {
      final y = 622 + i * 27 + i * i * 2.5;
      c.drawLine(Offset(l, y), Offset(r, y), strokeP(const Color(0x66946038), 1.2));
    }
    // a band of tiles goes round the doorway
    c
      ..drawPath(entryArch(Rect.fromLTRB(entryDoor.left - 34, entryDoor.top - 40, entryDoor.right + 34, 598)), fillP(const Color(0xFF2F8A8C)))
      ..drawPath(entryArch(Rect.fromLTRB(entryDoor.left - 13, entryDoor.top - 13, entryDoor.right + 13, 598)), fillP(_gold));
    for (final x in const [62.0, 328.0]) {
      for (var i = 0; i < 9; i++) {
        final o = Offset(x, 290.0 + i * 34);
        c.drawPath(_poly([o + const Offset(0, -10), o + const Offset(7, 0), o + const Offset(0, 10), o + const Offset(-7, 0)]), fillP(const [_gold, Color(0xFFE2486B), _cream][i % 3]));
      }
    }
    // a lamp, and a plant by the door
    glow(canvas, const Offset(28, 262), 46, const Color(0xFFFFD27A), 1.3);
    c
      ..drawLine(const Offset(-6, 218), const Offset(28, 226), strokeP(_dark, 4))
      ..drawLine(const Offset(28, 226), const Offset(28, 240), strokeP(_dark, 2))
      ..drawPath(_poly(const [Offset(20, 240), Offset(36, 240), Offset(44, 256), Offset(38, 286), Offset(18, 286), Offset(12, 256)]), fillP(_gold))
      ..drawPath(_poly(const [Offset(22, 250), Offset(34, 250), Offset(38, 258), Offset(34, 278), Offset(22, 278), Offset(18, 258)]), fillP(const Color(0xFFFFEE9E)));
    for (var i = -4; i <= 4; i++) {
      final tip = Offset(362 + i * 11.0, 486 + i * i * 5.0);
      c.drawPath(
          Path()
            ..moveTo(358, 556)
            ..quadraticBezierTo(356 + i * 9.0, 520, tip.dx, tip.dy)
            ..quadraticBezierTo(366 + i * 8.0, 530, 364, 556)
            ..close(),
          fillP(i.isEven ? const Color(0xFF2F8A6A) : const Color(0xFF7CC26B)));
    }
    c
      ..drawPath(_poly(const [Offset(336, 552), Offset(388, 552), Offset(380, 612), Offset(344, 612)]), fillP(const Color(0xFF3C6FD1)))
      // the mat
      ..drawPath(_poly(const [Offset(92, 606), Offset(298, 606), Offset(318, 664), Offset(72, 664)]), fillP(_red));
    canvas.drawPath(_poly(const [Offset(101, 612), Offset(289, 612), Offset(304, 657), Offset(86, 657)]), strokeP(_cream, 2));
  }

  @override
  bool shouldRepaint(HallPainter old) => old.box != box;
}

/// The door itself, in its own box.
class LeafPainter extends CustomPainter {
  const LeafPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(-entryDoor.left, -entryDoor.top);
    final c = _crayon(canvas), arch = entryArch(entryDoor);
    canvas
      ..clipPath(arch)
      ..drawPath(arch, Paint()..color = const Color(0xFFB98A66));
    c.drawPath(arch, fillP(const Color(0xFF9A5F3A)));
    canvas.drawPath(arch, Paint()..color = const Color(0xFF9A5F3A).withValues(alpha: 0.45));
    // coloured glass up in the arch
    const mid = Offset(195, 262);
    const panes = [Color(0xFFF2A81D), Color(0xFFE2486B), Color(0xFF2FA7A0), Color(0xFF3C6FD1)];
    for (var i = 0; i < 7; i++) {
      final a = math.pi + i * math.pi / 7, b = a + math.pi / 7;
      for (final (n, r0, r1) in const [(0, 24.0, 52.0), (1, 52.0, 80.0)]) {
        final p = _poly([for (final (an, d) in [(a, r0), (a, r1), ((a + b) / 2, r1 + 4), (b, r1), (b, r0)]) mid + Offset.fromDirection(an, d)]);
        canvas.drawPath(p, Paint()..color = panes[(i + n * 2) % 4]);
        c.drawPath(p, strokeP(const Color(0xFF5B2F3E), 2.6));
      }
    }
    c.drawPath(Path()..addArc(Rect.fromCircle(center: mid, radius: 24), math.pi, math.pi)..close(), fillP(panes[0]));
    // two carved panels, a star in each
    for (final top in const [292.0, 440.0]) {
      final box = Rect.fromLTRB(110, top, 280, top + 128);
      c
        ..drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), fillP(const Color(0xFFB4764A)))
        ..drawRRect(RRect.fromRectAndRadius(box.deflate(8), const Radius.circular(5)), strokeP(const Color(0xFF6B3F28), 1.6));
      for (final turn in const [0.0, math.pi / 4]) {
        c.drawPath(_poly([for (var i = 0; i < 4; i++) box.center + Offset.fromDirection(turn + i * math.pi / 2, 42)]), fillP(const Color(0xFFD9A15F)));
      }
      c.drawCircle(box.center, 13, fillP(const Color(0xFF8A4F2E)));
    }
    c.drawRect(Rect.fromLTRB(entryDoor.left, entryDoor.bottom - 14, entryDoor.right, entryDoor.bottom), fillP(const Color(0xFF6B3F28)));
  }

  @override
  bool shouldRepaint(LeafPainter old) => false;
}

/// The knocker, in a box of 120 with the ring in the middle. It glows, softly,
/// until it has been knocked. [knock] runs from 0 to 1 for two knocks.
class KnockerPainter extends CustomPainter {
  final Animation<double> knock;
  final int page;
  final bool calls, rtl;
  final String word;
  const KnockerPainter(this.knock, {required this.page, required this.calls, required this.word, required this.rtl});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    const at = Offset(60, 48);
    final c = _crayon(canvas), u = knock.value;
    if (calls) glow(canvas, at + const Offset(0, 16), 34 + 5 * math.sin(page * 0.4), const Color(0xFFFFF0A0), 1.7);
    var lift = 0.0;
    for (final from in const [0.0, 0.3]) {
      lift += math.sin(((u - from) / 0.24).clamp(0.0, 1.0) * math.pi) * 0.9;
    }
    c.drawCircle(at, 8, fillP(_gold));
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..scale(1 + lift * 0.06, 1 - lift * 0.4);
    c.drawCircle(const Offset(0, 18), 15, strokeP(_gold, 6));
    canvas.restore();
    if (u <= 0 || u >= 1) return;
    for (final (i, from) in const [0.2, 0.5].indexed) {
      final v = (u - from) / 0.5;
      if (v <= 0 || v >= 1) continue;
      final p = TextPainter(
        text: TextSpan(text: word, style: TextStyle(fontFamily: 'Marhey', fontWeight: FontWeight.w700, fontSize: 24 - i * 2.0, color: const Color(0xFFFFF6E3).withValues(alpha: 1 - v * v))),
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      )..layout();
      p.paint(canvas, Offset(88.0 + i * 16 - p.width / 2, 26.0 - i * 30 - v * 14));
      p.dispose();
      for (var k = 0; k < 3; k++) {
        final d = Offset.fromDirection(-0.7 - k * 0.4);
        canvas.drawLine(at + d * (14 + 10 * v), at + d * (24 + 14 * v), strokeP(const Color(0xFFFFE9A8).withValues(alpha: 1 - v), 2.6));
      }
    }
  }

  @override
  bool shouldRepaint(KnockerPainter old) => old.page != page || old.calls != calls;
}

/// Three pairs by the door. [mine] is the one that was taken, [taken] of the
/// way.
class SlippersPainter extends CustomPainter {
  final Animation<double> taken;
  final int? mine;
  SlippersPainter(this.taken, this.mine) : super(repaint: taken);

  @override
  void paint(Canvas canvas, Size size) {
    const pairs = [(1.0, Color(0xFF8A5B38), Color(0xFF8A5B38)), (0.9, Color(0xFFD9788C), Color(0xFFD9788C)), (0.66, Color(0xFFF2B93B), Color(0xFF3C6FD1))];
    for (final (i, (k, col, strap)) in pairs.indexed) {
      final at = entrySlippers[i], u = i == mine ? taken.value : 0.0;
      canvas
        ..save()
        ..translate(at.dx, at.dy - math.sin(u * math.pi) * 14);
      if (i == mine) glow(canvas, Offset.zero, 44, const Color(0xFFFFF0A0), 1.5 * (1 - u * 0.4));
      canvas.scale(k);
      final c = _crayon(canvas);
      for (final s in const [-1.0, 1.0]) {
        canvas
          ..save()
          ..translate(s * 14, 0)
          ..rotate(s * 0.12);
        c
          ..drawPath(
              Path()
                ..moveTo(-9, 20)
                ..quadraticBezierTo(-10, 6, -11, -8)
                ..quadraticBezierTo(-9, -25, 1, -25)
                ..quadraticBezierTo(12, -23, 11, -7)
                ..quadraticBezierTo(9, 6, 9, 20)
                ..quadraticBezierTo(0, 29, -9, 20)
                ..close(),
              fillP(Color.lerp(col, Colors.white, 0.35)!))
          ..drawPath(
              Path()
                ..moveTo(-12, 1)
                ..quadraticBezierTo(-11, -16, 0, -17)
                ..quadraticBezierTo(12, -16, 12, 1)
                ..quadraticBezierTo(0, -6, -12, 1)
                ..close(),
              fillP(strap));
        if (i == 1) {
          c.drawCircle(const Offset(0, -10), 4.4, fillP(_cream));
          canvas.drawCircle(const Offset(0, -10), 1.8, Paint()..color = _gold);
        }
        canvas.restore();
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(SlippersPainter old) => old.mine != mine;
}

// ---------------------------------------------------------------- the room

/// Plain walls and floor, far past what is drawn of the room.
class BeyondWallsPainter extends CustomPainter {
  final double night;
  final RoomLook look;
  const BeyondWallsPainter(this.night, this.look);

  @override
  void paint(Canvas canvas, Size size) {
    final colors = roomColors(look), back = roomAt(0, 0);
    void part(Rect r, Color col) => canvas.drawRect(r, Paint()..color = Color.lerp(const Color(0xFFFFFBF2), col, 0.86)!);
    part(Rect.fromLTRB(-2000, -2000, back.dx, back.dy), colors.left);
    part(Rect.fromLTRB(back.dx, -2000, 2400, back.dy), colors.right);
    part(Rect.fromLTRB(-2000, back.dy, 2400, 2400), colors.boards);
    // the night falls on them as it does on the drawn ones
    if (night > 0.02) {
      canvas.drawRect(
          const Rect.fromLTRB(-2000, -2000, 2400, 2400),
          Paint()
            ..blendMode = BlendMode.multiply
            ..color = Color.lerp(Colors.white, const Color(0xFFB4B2D6), night)!);
    }
  }

  @override
  bool shouldRepaint(BeyondWallsPainter old) => old.night != night || old.look != look;
}

/// Where each care is in the room: its name, its light and how far that goes.
typedef CareSpot = ({Offset tag, Offset light, double reach, Color patch});

const careSpots = <Care, CareSpot>{
  Care.faith: (tag: Offset(92, 246), light: Offset(94, 170), reach: 92, patch: Color(0xFFA9CDB6)),
  Care.work: (tag: Offset(166, 92), light: Offset(196, 128), reach: 56, patch: Color(0xFFCDB6DA)),
  Care.money: (tag: Offset(272, 118), light: Offset(228, 150), reach: 48, patch: Color(0xFFE8C39A)),
  Care.family: (tag: Offset(318, 196), light: Offset(314, 206), reach: 66, patch: Color(0xFFF0B8C4)),
  Care.body: (tag: Offset(178, 306), light: Offset(180, 296), reach: 62, patch: Color(0xFFB9D08B)),
};

/// Dims the room, except for what is lit in it. Painted over the room, in the
/// room's own places.
class RoomLightsPainter extends CustomPainter {
  final Animation<double> dim;
  final Map<Care, Animation<double>> lit;
  RoomLightsPainter(this.dim, this.lit) : super(repaint: Listenable.merge([dim, ...lit.values]));

  @override
  void paint(Canvas canvas, Size size) {
    // coins kept in a jar on the end of the desk
    final c = _crayon(canvas), jar = roomAt(3.6, 1.35, 2.55), d = dim.value;
    c
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: jar + const Offset(8, -7), width: 15, height: 17), const Radius.circular(4)), fillP(const Color(0xFFCFE6E8)))
      ..drawRect(Rect.fromCenter(center: jar + const Offset(8, -4), width: 11, height: 9), fillP(_gold))
      ..drawLine(jar + const Offset(2, -16), jar + const Offset(14, -16), strokeP(_green, 3));
    if (d <= 0) return;
    final box = Rect.fromLTRB(-roomSize.width, -roomSize.height, roomSize.width * 2, roomSize.height * 2);
    canvas
      ..saveLayer(box, Paint()..blendMode = BlendMode.multiply)
      ..drawRect(box, Paint()..color = Color.lerp(Colors.white, const Color(0xFF9A98C2), d)!);
    for (final MapEntry(key: care, value: on) in lit.entries) {
      final spot = careSpots[care]!, r = spot.reach * 1.15 * Curves.easeOutCubic.transform(on.value);
      if (r > 0) canvas.drawCircle(spot.light, r, Paint()..shader = ui.Gradient.radial(spot.light, r, const [Color(0xFFFFF6DC), Color(0xFFFFF6DC), Color(0x00FFF6DC)], const [0, 0.55, 1]));
    }
    canvas.restore();
    for (final MapEntry(key: care, value: on) in lit.entries) {
      glow(canvas, careSpots[care]!.light, careSpots[care]!.reach, const Color(0xFFFFD98A), 0.7 * on.value * d);
    }
  }

  @override
  bool shouldRepaint(RoomLightsPainter old) => false;
}

// -------------------------------------------------------------- the window

/// The curtains over the window, drawn apart as [open] goes from 0 to 1.
/// Painted in the window seat's own places.
class CurtainsPainter extends CustomPainter {
  final Animation<double> open;
  CurtainsPainter(this.open) : super(repaint: open);

  @override
  void paint(Canvas canvas, Size size) {
    final u = Curves.easeInOutCubic.transform(open.value);
    if (u >= 1) return;
    final c = _crayon(canvas);
    for (final s in const [1.0, -1.0]) {
      final edge = s > 0 ? 20.0 : 410.0, reach = 198 * (1 - u) + 6;
      final p = Path()..moveTo(edge, -30);
      for (var i = 0; i <= 17; i++) {
        p.lineTo(edge + s * (reach + math.sin(i * 0.9 + u * 6) * 3 * (1 - u)), -30 + i * 23.4);
      }
      p
        ..lineTo(edge, 368)
        ..close();
      canvas.drawPath(p, Paint()..color = const Color(0xFFF7D3DB));
      c.drawPath(p, fillP(const Color(0xFFF3BFCB)));
      for (var i = 1; i < 6; i++) {
        final x = edge + s * reach * i / 6;
        c.drawLine(Offset(x, -28), Offset(x + math.sin(i + u * 6) * 2, 364), strokeP(const Color(0xFFD98AA0), 1.6));
      }
    }
  }

  @override
  bool shouldRepaint(CurtainsPainter old) => false;
}

/// Five people's clothes on a line, swaying; the coach is in [worn].
class ClothesLinePainter extends CustomPainter {
  final int page, worn;
  final bool her;
  const ClothesLinePainter({required this.page, required this.worn, required this.her});

  /// How high it all is, for a screen this wide.
  static double unit(double width) => (width / 390).clamp(0.8, 1.5);
  static const high = 152.0;

  static const _men = [(Color(0xFFF7F8FA), Color(0xFFC94F55)), (Color(0xFFD8CBB8), Color(0xFFF8F6F1)), (Color(0xFFD9A862), Color(0xFF8E2136)), (Color(0xFF28607F), Color(0xFF4A4A50)), (Color(0xFFF7F8FA), Color(0xFFFAFAFA))];
  static const _women = [(Color(0xFF2F3035), Color(0xFF6C6B71)), (Color(0xFFA23E40), Color(0xFFF7E9D2)), (Color(0xFF1F7553), Color(0xFFF3EADC)), (Color(0xFFABBF98), Color(0xFFF9EBC6)), (Color(0xFFF3E2C5), Color(0xFF34509A))];

  @override
  void paint(Canvas canvas, Size size) {
    final k = unit(size.width), w = size.width / k, c = _crayon(canvas, page ~/ 3 % 3);
    canvas.scale(k);
    double sag(double x) => 18 + 14 * math.sin(x / w * math.pi);
    final rope = Path()..moveTo(-6, sag(-6));
    for (var x = 4.0; x <= w + 10; x += 10) {
      rope.lineTo(x, sag(x));
    }
    c.drawPath(rope, strokeP(_dark, 2.2));
    final robe = _poly(const [Offset(-9, 2), Offset(9, 2), Offset(27, 22), Offset(20, 33), Offset(14, 27), Offset(21, 100), Offset(-21, 100), Offset(-14, 27), Offset(-20, 33), Offset(-27, 22)]);
    final folded = Path()
      ..moveTo(-12, -5)
      ..quadraticBezierTo(0, -13, 12, -5)
      ..lineTo(11, 11)
      ..quadraticBezierTo(0, 16, -11, 11)
      ..close();
    for (var i = 0; i < 5; i++) {
      final (cloth, head) = (her ? _women : _men)[i];
      final x = w * (i + 0.5) / 5;
      canvas
        ..save()
        ..translate(x, sag(x))
        ..rotate(math.sin(page * 0.14 + i * 1.1) * 0.05);
      if (i == worn) glow(canvas, const Offset(0, 50), 56, const Color(0xFFFFF0A0), 1.6);
      canvas.drawPath(robe, Paint()..color = Color.lerp(cloth, Colors.white, 0.1)!);
      c
        ..drawPath(robe, fillP(cloth))
        ..drawPath(robe, strokeP(Color.lerp(cloth, _ink, 0.6)!, 1.4))
        ..drawLine(const Offset(0, 6), const Offset(0, 30), strokeP(Color.lerp(cloth, _ink, 0.45)!, 1.5))
        // what goes on the head, folded over the rope
        ..drawPath(folded, fillP(head))
        ..drawPath(folded, strokeP(Color.lerp(head, _ink, 0.6)!, 1.3));
      for (final x in const [-16.0, 16.0]) {
        c.drawRect(Rect.fromCenter(center: Offset(x, 2), width: 4, height: 12), fillP(_wood));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(ClothesLinePainter old) => old.page != page || old.worn != worn || old.her != her;
}

/// A tray by the window with a glass for each time the coach will talk.
/// Painted in the window seat's own places; [glasses] may be on its way to
/// another number.
class TrayPainter extends CustomPainter {
  final Animation<double> come;
  final double glasses;
  final int page;
  TrayPainter(this.come, {required this.glasses, required this.page}) : super(repaint: come);

  static const _at = [Offset(-24, 8), Offset(0, 11), Offset(24, 8), Offset(-46, 1), Offset(46, 1), Offset(-16, -5), Offset(16, -5)];

  @override
  void paint(Canvas canvas, Size size) {
    if (come.value <= 0) return;
    final c = _crayon(canvas);
    canvas.translate(262, 372 + 160 * (1 - Curves.easeOutBack.transform(come.value)));
    c
      ..drawOval(Rect.fromCenter(center: const Offset(0, 10), width: 136, height: 44), fillP(const Color(0xFFC98F3A)))
      ..drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 132, height: 40), fillP(const Color(0xFFF2CE76)));
    Path glass(double top) => Path()
      ..moveTo(-9 * (top / 26), -top)
      ..quadraticBezierTo(-5, -12, -7, 0)
      ..lineTo(7, 0)
      ..quadraticBezierTo(5, -12, 9 * (top / 26), -top)
      ..close();
    // the ones at the back first
    for (final i in const [5, 6, 3, 4, 0, 2, 1]) {
      final k = (glasses - i).clamp(0.0, 1.0);
      if (k <= 0) continue;
      canvas
        ..save()
        ..translate(_at[i].dx, _at[i].dy - 26 * (1 - k))
        ..scale(k);
      canvas
        ..drawPath(glass(28), Paint()..color = const Color(0xCCFFFDF6))
        ..drawPath(glass(22), Paint()..color = const Color(0xFFB4502A));
      c
        ..drawPath(glass(28), strokeP(_dark, 1.5))
        ..drawLine(const Offset(-5, -20), const Offset(5, -20), strokeP(const Color(0xFFE08A4A), 1.6))
        // a leaf of mint and its steam
        ..drawOval(const Rect.fromLTRB(-3, -26, 5, -20), fillP(const Color(0xFF6E9A5E)));
      final steam = Path();
      for (var j = 0; j <= 8; j++) {
        final o = Offset(math.sin(j * 0.8 + page * 0.24 + i) * 2.4, -32 - j * 2.6);
        j == 0 ? steam.moveTo(o.dx, o.dy) : steam.lineTo(o.dx, o.dy);
      }
      canvas
        ..drawPath(steam, strokeP(const Color(0x99FFFFFF), 2))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(TrayPainter old) => old.glasses != glasses || old.page != page;
}

// --------------------------------------------------------------- the paper

/// The torn leaf the coach writes on.
class TornLeafPainter extends CustomPainter {
  final bool dark;
  const TornLeafPainter(this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()..moveTo(-4, 8);
    for (var x = 0.0; x <= size.width + 10; x += 10) {
      p.lineTo(x, 6 + 4 * math.sin(x * 0.045) + 1.8 * math.sin(x * 0.9));
    }
    p
      ..lineTo(size.width + 4, size.height + 40)
      ..lineTo(-4, size.height + 40)
      ..close();
    canvas
      ..drawPath(
          p.shift(const Offset(0, -4)),
          Paint()
            ..color = const Color(0x55352A40)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8))
      ..drawPath(p, fillP(dark ? const Color(0xFF2E2A24) : const Color(0xFFFFF8E6)))
      ..drawPath(p, strokeP(dark ? const Color(0xFF5A5040) : const Color(0xFFD9BE94), 1.3));
    for (var y = 62.0; y < size.height; y += 36) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y + 1), strokeP(const Color(0x2A7E9CC0), 1));
    }
  }

  @override
  bool shouldRepaint(TornLeafPainter old) => old.dark != dark;
}

/// Footsteps, for how far in the user is.
class StepsPainter extends CustomPainter {
  final int at, all;
  final Color color;
  final bool rtl;
  const StepsPainter(this.at, this.all, this.color, {required this.rtl});

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < all; i++) {
      final along = 8.0 + i * 15, on = Paint()..color = i <= at ? color : color.withValues(alpha: 0.22);
      canvas
        ..save()
        ..translate(rtl ? size.width - along : along, size.height / 2 + (i.isEven ? 2.5 : -2.5))
        ..rotate(rtl ? -math.pi / 2 : math.pi / 2)
        ..drawOval(const Rect.fromLTRB(-2.8, -4.5, 2.8, 2.5), on)
        ..drawOval(const Rect.fromLTRB(-2.1, 3.2, 2.1, 6.2), on)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(StepsPainter old) => old.at != at || old.all != all || old.color != color;
}
