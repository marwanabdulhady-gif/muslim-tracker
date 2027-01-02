part of 'room.dart';

/// A loaf shared out: a whole share, a half or a quarter.
void drawShare(Canvas c, Offset at, double r, double share) {
  Path part() {
    if (share >= 1) return Path()..addOval(Rect.fromCircle(center: at, radius: r));
    final p = Path()..moveTo(at.dx, at.dy);
    p.arcTo(Rect.fromCircle(center: at, radius: r), -math.pi / 2, share * 2 * math.pi, false);
    return p..close();
  }

  if (share < 1) c.drawPath(Path()..addOval(Rect.fromCircle(center: at, radius: r)), strokeP(const Color(0x88A98A5A), 1));
  c
    ..drawPath(part(), fillP(const Color(0xFFDFA55A)))
    ..drawPath(part(), strokeP(const Color(0xFF8A5B2A), 1.5));
  if (share >= 1) {
    c
      ..drawCircle(at + Offset(-r * 0.3, -r * 0.2), 0.9, fillP(const Color(0xFFFFF1D2)))
      ..drawCircle(at + Offset(r * 0.35, r * 0.1), 0.9, fillP(const Color(0xFFFFF1D2)))
      ..drawCircle(at + Offset(-r * 0.05, r * 0.45), 0.9, fillP(const Color(0xFFFFF1D2)));
  }
}

/// A loaf cut for sharing, for the page's own picture: in a box of 100 by 100.
void gamiyaPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  drawShare(canvas, const Offset(47, 53), 34, 0.75);
  drawShare(canvas, const Offset(51, 49), 34, 1);
  canvas
    ..drawLine(const Offset(51, 15), const Offset(51, 83), strokeP(const Color(0xFF8A5B2A), 3))
    ..drawLine(const Offset(17, 49), const Offset(85, 49), strokeP(const Color(0xFF8A5B2A), 3));
}

/// Where the low table of the family's sitting stands, and how high it is.
const _tableR = 1.95, _tableZ = 1.15;
final _tableTop = roomAt(halaqaMid.x, halaqaMid.y, _tableZ);

/// What is on the table: the ledger shut, the ledger open, or the bowl of the draw.
enum OnTable { shut, open, bowl }

/// The round rug with the family's low wooden table on it, and the ledger on
/// the table beside the tea. In the room's own crayon.
class TableRugPainter extends CustomPainter {
  final RoomLook look;
  final OnTable on;
  final TableJar? jar; // in the ledger's place
  const TableRugPainter(this.look, this.on, {this.jar});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / roomSize.width);
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    final mid = roomAt(halaqaMid.x, halaqaMid.y);
    // legs, then the top with its edge
    final foot = Path()
      ..moveTo(mid.dx - 26, mid.dy - 8)
      ..lineTo(mid.dx + 26, mid.dy - 8)
      ..lineTo(mid.dx + 19, mid.dy + 7)
      ..lineTo(mid.dx - 19, mid.dy + 7)
      ..close();
    canvas.drawOval(_disc(mid + const Offset(0, 5), 1.75), Paint()
      ..color = const Color(0x40301E12)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
    c
      ..drawPath(foot, fillP(_dark))
      ..drawLine(mid + const Offset(-27, 0), mid + const Offset(-24, 17), strokeP(_dark, 5.2))
      ..drawLine(mid + const Offset(27, 0), mid + const Offset(24, 17), strokeP(_dark, 5.2))
      ..drawLine(mid + const Offset(0, 4), mid + const Offset(0, 22), strokeP(_dark, 5.2))
      ..drawOval(_disc(_tableTop + const Offset(0, 3.6), _tableR), fillP(_shade(_wood, 0.2)))
      ..drawOval(_disc(_tableTop, _tableR), fillP(_wood))
      ..drawOval(_disc(_tableTop, _tableR * 0.86), strokeP(_gold, 1.2));
    // the tea
    void glass(Offset at) => c
      ..drawOval(Rect.fromCenter(center: at, width: 10, height: 5), fillP(_cream))
      ..drawPath(_poly([at + const Offset(-3, -9), at + const Offset(3, -9), at + const Offset(2.2, 0), at + const Offset(-2.2, 0)]), fillP(const Color(0xFFB4552D)))
      ..drawLine(at + const Offset(-3, -9), at + const Offset(3, -9), strokeP(_cream, 1.2));
    glass(_tableTop + const Offset(-33, 3));
    glass(_tableTop + const Offset(31, -7));
    if (jar case final j?) {
      _jarOnTable(c, canvas, _tableTop, j);
    } else if (on == OnTable.bowl) {
      _bowl(c, _tableTop + const Offset(0, 4));
    } else {
      _ledger(c, canvas, _tableTop + const Offset(-1, 1), on == OnTable.open);
    }
    canvas.restore();
  }

  /// The family's account book, lying a little askew: a cloth cover with a red
  /// spine; open, its two pages with their lines and the month's ribbon.
  void _ledger(Canvas c, Canvas plain, Offset o, bool open) {
    Offset p(double x, double y) => o + Offset(x * 1.0 + y * 0.35, y * 0.56 - x * 0.1);
    const cover = Color(0xFF3F6F63), paper = Color(0xFFFFF4D8);
    if (!open) {
      final up = const Offset(0, -4.5);
      c
        ..drawPath(_poly([p(-17, 13), p(17, 13), p(17, 13) + up, p(-17, 13) + up]), fillP(paper))
        ..drawPath(_poly([p(17, -13), p(17, 13), p(17, 13) + up, p(17, -13) + up]), fillP(_shade(paper, 0.2)))
        ..drawPath(_poly([p(-17, -13) + up, p(17, -13) + up, p(17, 13) + up, p(-17, 13) + up]), fillP(cover))
        ..drawPath(_poly([p(12, -13) + up, p(17, -13) + up, p(17, 13) + up, p(12, 13) + up]), fillP(_red))
        ..drawPath(_poly([p(-11, -6) + up, p(6, -6) + up, p(6, 3) + up, p(-11, 3) + up]), fillP(_cream))
        ..drawLine(p(-7, -1.5) + up, p(2, -1.5) + up, strokeP(_dark, 1));
      return;
    }
    c.drawPath(_poly([p(-27, -16), p(27, -16), p(27, 17), p(-27, 17)]), fillP(cover));
    for (final s in const [-1.0, 1.0]) {
      final leaf = Path()
        ..moveTo(p(0, -14).dx, p(0, -14).dy)
        ..quadraticBezierTo(p(s * 11, -18).dx, p(s * 11, -18).dy - 2, p(s * 25, -14.5).dx, p(s * 25, -14.5).dy)
        ..lineTo(p(s * 25, 14.5).dx, p(s * 25, 14.5).dy)
        ..quadraticBezierTo(p(s * 11, 12).dx, p(s * 11, 12).dy - 2, p(0, 15.5).dx, p(0, 15.5).dy)
        ..close();
      c.drawPath(leaf, fillP(paper));
      c.drawLine(p(s > 0 ? 18 : -8, -12.5), p(s > 0 ? 18 : -8, 12), strokeP(const Color(0xAAC0574B), 0.9));
      for (var i = 0; i < 5; i++) {
        final y = -9.5 + i * 5.0;
        c.drawLine(p(s > 0 ? 4 : -22, y), p(s > 0 ? 16.0 - (i % 2) * 3 : -11, y), strokeP(i == 2 ? _green : const Color(0xFF8C8272), i == 2 ? 1.7 : 1));
      }
    }
    c
      ..drawLine(p(0, -14), p(0, 15.5), strokeP(_dark, 1.1))
      ..drawLine(p(2, -14), p(3.5, 20), strokeP(_red, 2));
    // the pencil across it
    c
      ..drawLine(p(20, 21), p(39, 9), strokeP(_gold, 2.6))
      ..drawLine(p(18.4, 22), p(20, 21), strokeP(_dark, 1.6));
  }

  /// The bowl the turns are drawn from, with its folded papers.
  void _bowl(Canvas c, Offset o) {
    final body = Path()
      ..moveTo(o.dx - 20, o.dy - 15)
      ..quadraticBezierTo(o.dx - 15, o.dy + 2, o.dx - 7, o.dy + 3)
      ..lineTo(o.dx + 7, o.dy + 3)
      ..quadraticBezierTo(o.dx + 15, o.dy + 2, o.dx + 20, o.dy - 15)
      ..close();
    c
      ..drawPath(body, fillP(const Color(0xFF6F93B0)))
      ..drawOval(Rect.fromCenter(center: o + const Offset(0, -15), width: 40, height: 14), fillP(const Color(0xFF4C6E8C)));
    for (final (x, y, a, col) in const [(-10.0, -17.0, -0.3, _cream), (-1.0, -19.5, 0.25, _gold), (8.0, -17.5, -0.1, _cream), (2.5, -15.0, 0.5, Color(0xFFCF7793)), (-6.0, -14.5, 0.1, _leaf)]) {
      final m = o + Offset(x, y), u = Offset(math.cos(a), math.sin(a)) * 4.6, v = Offset(-math.sin(a), math.cos(a)) * 2.6;
      c
        ..drawPath(_poly([m - u - v, m + u - v, m + u + v, m - u + v]), fillP(_tint(col, 0.15)))
        ..drawLine(m - v, m + v, strokeP(_shade(col, 0.3), 0.8));
    }
    c
      ..drawPath(body, strokeP(const Color(0xFF34506A), 1.6))
      ..drawLine(o + const Offset(-14, -5), o + const Offset(14, -5), strokeP(_cream, 1.6));
  }

  @override
  bool shouldRepaint(TableRugPainter old) => old.on != on || old.look != look || old.jar != jar;
}
