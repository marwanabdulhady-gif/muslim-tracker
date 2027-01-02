part of 'room.dart';

/// Where the house's jar of ideas stands: at the end of the shelf of cups, or
/// on the counter while the season or a drawing has the shelf's place.
Offset roomJar(Ambience around, RoomOwn own) => around.look == RoomLook.reef
    ? roomAt(7.14, 1.4, 2.75) // the country house has its picture where the shelf would be
    : shelfIsUp(around, own) ? roomAt(7.0, 0.32, 5.3) + const Offset(-0.5, 0) : roomAt(7.08, 0.72, 2.75);

/// Whether the shelf of cups hangs over the counter now.
bool shelfIsUp(Ambience around, RoomOwn? own) =>
    !(around.look == RoomLook.reef || around.feast.ramadan || const {SeasonalEvent.eidFitr, SeasonalEvent.dhulHijjah, SeasonalEvent.eidAdha, SeasonalEvent.israMiraj, SeasonalEvent.muharram}.contains(around.season) || (own?.doodles.isNotEmpty ?? false));

/// The house's jar of good ideas, standing at [at]: folded papers inside, and a
/// cloth tied over its mouth. [k] is its size, 1 on the shelf.
void ideasJar(Canvas c, Offset at, double k, {int papers = 4}) {
  Offset p(double x, double y) => at + Offset(x * k, y * k);
  final glass = Path()
    ..moveTo(p(-5.2, -14).dx, p(-5.2, -14).dy)
    ..quadraticBezierTo(p(-8.6, -12).dx, p(-8.6, -12).dy, p(-8.4, -8.5).dx, p(-8.4, -8.5).dy)
    ..lineTo(p(-7.8, -1.6).dx, p(-7.8, -1.6).dy)
    ..quadraticBezierTo(p(-7.4, 0).dx, p(-7.4, 0).dy, p(-5.4, 0).dx, p(-5.4, 0).dy)
    ..lineTo(p(5.4, 0).dx, p(5.4, 0).dy)
    ..quadraticBezierTo(p(7.4, 0).dx, p(7.4, 0).dy, p(7.8, -1.6).dx, p(7.8, -1.6).dy)
    ..lineTo(p(8.4, -8.5).dx, p(8.4, -8.5).dy)
    ..quadraticBezierTo(p(8.6, -12).dx, p(8.6, -12).dy, p(5.2, -14).dx, p(5.2, -14).dy)
    ..close();
  c.drawPath(glass, fillP(const Color(0xFFE6F1EC)));
  const sheets = [(-4.2, -3.2, -0.35, _gold), (2.6, -3.0, 0.3, Color(0xFFCF7793)), (-0.9, -6.2, 0.12, Color(0xFF6F93B0)), (4.4, -7.0, -0.5, _leaf), (-4.9, -8.0, 0.5, _clay)];
  for (final (x, y, a, col) in sheets.take(papers)) {
    final o = p(x, y), u = Offset(math.cos(a), math.sin(a)) * 3.3 * k, v = Offset(-math.sin(a), math.cos(a)) * 2.1 * k;
    c
      ..drawPath(_poly([o - u - v, o + u - v, o + u + v, o - u + v]), fillP(_tint(col, 0.15)))
      ..drawLine(o - v, o + v, strokeP(_shade(col, 0.25), 0.8 * k.clamp(0.9, 2)));
  }
  c
    ..drawPath(glass, strokeP(const Color(0xFF5D7F78), 1.4 * k.clamp(0.9, 1.6)))
    ..drawLine(p(-6.3, -9.5), p(-6, -4), strokeP(const Color(0xCCFFFFFF), 1.5 * k.clamp(0.9, 1.8)));
  // the cloth over its mouth, and the string
  final cloth = Path()
    ..moveTo(p(-7.6, -12.6).dx, p(-7.6, -12.6).dy)
    ..lineTo(p(-5.4, -15.4).dx, p(-5.4, -15.4).dy)
    ..quadraticBezierTo(p(-5.6, -19).dx, p(-5.6, -19).dy, p(0, -19.3).dx, p(0, -19.3).dy)
    ..quadraticBezierTo(p(5.6, -19).dx, p(5.6, -19).dy, p(5.4, -15.4).dx, p(5.4, -15.4).dy)
    ..lineTo(p(7.6, -12.6).dx, p(7.6, -12.6).dy)
    ..lineTo(p(3.8, -13.4).dx, p(3.8, -13.4).dy)
    ..lineTo(p(0, -12.4).dx, p(0, -12.4).dy)
    ..lineTo(p(-3.8, -13.4).dx, p(-3.8, -13.4).dy)
    ..close();
  c
    ..drawPath(cloth, fillP(const Color(0xFFCF6F63)))
    ..drawLine(p(-5.4, -15.3), p(5.4, -15.3), strokeP(_gold, 1.5 * k.clamp(0.9, 1.6)));
}

/// The jar on its own, large, for its page: in a box of 100 by 100.
IlloPainterFn jarPainter(int papers) => (canvas, size, t, done, c) => ideasJar(canvas, const Offset(50, 92), 4.2, papers: papers);
