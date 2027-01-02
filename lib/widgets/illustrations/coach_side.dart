part of 'coach_figure.dart';

// The coach from its side, praying on its rug: standing, bowing, prostrating
// and sitting are the same joints in other places ([SideStance]).

Path _capsule(Offset from, Offset to, double r1, double r2, {bool open = false}) {
  final n = Offset.fromDirection((to - from).direction + math.pi / 2);
  final limb = Path()
    ..addPolygon([from + n * r1, to + n * r2, to - n * r2, from - n * r1], true);
  final path = Path.combine(PathOperation.union, limb, _Arm._round(from, r1));
  return open ? path : Path.combine(PathOperation.union, path, _Arm._round(to, r2));
}

Path _join(List<Path> parts) => parts.reduce((a, b) => Path.combine(PathOperation.union, a, b));

/// A woven prayer rug on the floor, its arch towards the left.
void _prayerRug(Canvas canvas) {
  Path slab(double by) => Path()..addPolygon([Offset(9 + by * 1.6, 90 + by), Offset(97 - by * 1.6, 90 + by), Offset(91 - by * 1.6, 99.5 - by), Offset(3 + by * 1.6, 99.5 - by)], true);
  const wool = Color(0xFF2F7568), gold = Color(0xFFE2C07A);
  for (var i = 0; i < 6; i++) {
    final y = 90.6 + i * 1.7, x = i * 1.08;
    canvas.drawLine(Offset(9 - x, y), Offset(6.8 - x, y + 0.2), _pen(gold, 0.6));
    canvas.drawLine(Offset(97 - x, y), Offset(99.2 - x, y + 0.2), _pen(gold, 0.6));
  }
  _shape(canvas, slab(0), wool, shade: 0.8, line: 0.45);
  canvas.drawPath(slab(1.5), _pen(gold, 0.6));
  canvas.drawPath(_curve([88, 92.7, 34, 92.4, 24, 93.2, 17, 93.6, 14, 95, 17, 96.4, 24, 96.8, 34, 97.4, 85, 97]), _pen(gold, 0.6));
}

void _paintSide(Canvas canvas, CoachPose p, SideStance stance, _Style s) {
  final at = stance.on(p.slope);
  double floorAt(double x) => _floor + (x - 56) * p.slope;
  final her = s.her, wide = s.look.build * 1.6 + (her ? 0.6 : 0.0), up = p.breath * 0.6;
  final shoulder = at.shoulder - Offset(0, up), head = at.head - Offset(0, up);
  if (p.slope == 0) _prayerRug(canvas);
  canvas.save();
  final mid = (at.hip.dx + at.knee.dx + shoulder.dx) / 3 * 0.59 + 50 * 0.41;
  canvas.save();
  canvas.translate(mid, 95 + (mid - 53) * p.slope);
  canvas.skew(0, p.slope);
  canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 30 + (at.hip.dx - shoulder.dx).abs() * 0.5, height: 4.4), _fill(const Color(0xFF1C2B2A).withValues(alpha: 0.24)));
  canvas.restore();
  canvas.translate(50, 95);
  canvas.scale(0.59 * s.tall);
  canvas.translate(-50, -_floor);

  final trousers = s.trousers, cloth = s.cloth;
  // bare feet, or her socks
  final sole = her ? _shade(s.headCloth) : s.skin;
  canvas.save();
  canvas.clipPath(Path()..addPolygon([const Offset(-60, -90), const Offset(160, -90), Offset(160, floorAt(160) + 0.8), Offset(-60, floorAt(-60) + 0.8)], true));
  for (final by in const [2.6, 0.0]) {
    canvas.save();
    canvas.translate(at.ankle.dx + by, at.ankle.dy);
    canvas.rotate(at.foot);
    _shape(
        canvas,
        Path()
          ..moveTo(-3.6, 3.6)
          ..lineTo(3, 4.2)
          ..cubicTo(8, 3.4, 13, 0.4, 13.4, -2.2)
          ..quadraticBezierTo(13.4, -4.6, 10, -4.6)
          ..lineTo(-3.4, -4.4)
          ..quadraticBezierTo(-6, 0, -3.6, 3.6)
          ..close(),
        sole,
        shade: 0.6,
        line: 0.5);
    canvas.restore();
  }

  void arm(Offset by) {
    final a = _Arm(shoulder + by, at.elbow + by, at.wrist + by, (her ? 6.4 : 7) + wide * 0.4, s.wide ? 6.2 : 5.6, s.wide ? 5.4 : 4);
    _hand(canvas, a.w, at.hand, Hand.rest, s.skin, 1);
    _shape(canvas, a.whole, cloth, shade: 1.2);
    canvas.save();
    canvas.clipPath(a.whole);
    canvas.drawLine(a.w - a.along * 2.6 + a.across * (a.k + 1), a.w - a.along * 2.6 - a.across * (a.k + 1), _pen(s.wide ? s.trim : _line(cloth), s.wide ? 1.4 : 0.45));
    canvas.restore();
  }

  arm(const Offset(-3.4, -1));

  // the legs under the robe, then the back
  final hem = Offset.lerp(at.knee, at.ankle, trousers ? 0.86 : 0.94)!;
  final legs = _join([
    _capsule(at.hip, at.knee, 13 + wide, trousers ? 9.0 : 11.5 + wide * 0.6),
    _capsule(at.knee, hem, trousers ? 9.0 : 11.5 + wide * 0.6, trousers ? 6.4 : (her ? 13.5 : 12.4), open: true),
  ]);
  final chest = Offset.lerp(at.hip, shoulder, 0.55)!;
  final back = _join([_capsule(at.hip, chest, 13.4 + wide, 13 + wide), _capsule(chest, shoulder, 13 + wide, 10.6)]);
  if (trousers) {
    _shape(canvas, legs, s.legColor, shade: 1.8);
    _shape(canvas, back, s.cut == _Cut.hanbok ? cloth : s.second, shade: 1.8);
  } else {
    final robe = Path.combine(PathOperation.union, legs, back);
    _shape(canvas, robe, cloth, shade: 2);
    canvas.save();
    canvas.clipPath(robe);
    final down = (at.knee - at.hip) / (at.knee - at.hip).distance, over = Offset(-down.dy, down.dx);
    _fold(canvas, cloth, at.hip + over * 5, at.knee + over * 4 - down * 3, 1.2);
    _fold(canvas, cloth, at.hip - over * 4, at.knee - over * 5 - down * 5, 1.1);
    _fold(canvas, cloth, at.knee + (hem - at.knee) * 0.2 + over * 2, hem + over * 3, 0.8);
    _fold(canvas, cloth, chest + over * 6, at.hip + over * 9, 0.9);
    if (s.wide) {
      final l = (hem - at.knee) / math.max(1, (hem - at.knee).distance), w = Offset(-l.dy, l.dx) * 15;
      canvas.drawLine(hem - l * 2 + w, hem - l * 2 - w, _pen(s.trim, 1.3));
    }
    canvas.restore();
  }

  final draped = s.head == _Wear.shemagh || s.head == _Wear.ghutra;
  if (!her) {
    final neck = _capsule(shoulder + const Offset(0, -2), head, 5.6, 5.6);
    canvas.drawPath(neck, _fill(_shade(s.skin)));
    canvas.drawPath(neck, _pen(_line(s.skin), 0.5));
    // the collar closes the robe around it
    final dir = (head - shoulder) / (head - shoulder).distance;
    _shape(canvas, _capsule(shoulder - dir * 2, shoulder + dir * 8.4, 9.6, 6.6, open: true), s.cut == _Cut.waistcoat ? s.second : cloth, shade: 0.8, line: 0.45);
  }

  final big = s.headSize * 1.12;
  void inHead(void Function() draw) {
    canvas.save();
    canvas.translate(head.dx, head.dy);
    canvas.rotate(-at.face);
    canvas.scale(big);
    canvas.translate(-_c.dx, -_c.dy);
    draw();
    canvas.restore();
  }

  if (her || draped) {
    // what hangs from the head over the shoulders and the back
    final from = head + (shoulder - head) * 0.25, long = her && s.head == _Wear.khimar;
    final fall = _join([
      _capsule(from, shoulder, 11.4 * big * 0.8, her ? 13.4 + wide : 10.5),
      if (her) _capsule(shoulder, Offset.lerp(shoulder, at.hip, long ? 0.62 : 0.36)!, 13.4 + wide, long ? 16.5 + wide : 13.8 + wide, open: true),
    ]);
    if (her) {
      _shape(canvas, fall, s.headCloth, shade: 1.8);
      canvas.save();
      canvas.clipPath(fall);
      final d = shoulder - head, n = Offset(-d.dy, d.dx) / d.distance;
      _fold(canvas, s.headCloth, head + d * 0.5 + n * 6, shoulder + d * 0.5 + n * 5, 1);
      _fold(canvas, s.headCloth, head + d * 0.5 - n * 5, shoulder + d * 0.45 - n * 6, 1);
      canvas.restore();
    } else {
      _checked(canvas, fall, s);
    }
  }
  inHead(() => her ? _womanSideHead(canvas, s) : _manSideHead(canvas, s));
  arm(Offset.zero);
  canvas.restore();
  canvas.restore();
}

/// The face from its side, without features: a cheek and a jaw.
Path _profile() => Path()
  ..moveTo(_c.dx - 9.4, _c.dy - 6)
  ..cubicTo(_c.dx - 11, _c.dy + 1, _c.dx - 10.6, _c.dy + 6, _c.dx - 8.6, _c.dy + 10)
  ..quadraticBezierTo(_c.dx - 6.4, _c.dy + 13, _c.dx - 1.6, _c.dy + 11.6)
  ..cubicTo(_c.dx + 4, _c.dy + 10, _c.dx + 8, _c.dy + 7, _c.dx + 10, _c.dy)
  ..cubicTo(_c.dx + 11, _c.dy - 13, _c.dx - 6, _c.dy - 18, _c.dx - 9.4, _c.dy - 6)
  ..close();

void _blushSide(Canvas canvas) {
  final blush = _pen(const Color(0xFFEE5F58).withValues(alpha: 0.5), 0.95);
  for (var i = -1; i <= 1; i++) {
    canvas.drawLine(_c + Offset(-5.4 + i * 1.45 - 0.7, 3.6), _c + Offset(-5.4 + i * 1.45 + 0.7, 1), blush);
  }
}

void _manSideHead(Canvas canvas, _Style s) {
  final face = _profile(), cloth = s.headCloth, hair = s.hair;
  _shape(canvas, face, _lit(s.skin, 0.1), shade: 0, line: 0.5);
  _blushSide(canvas);
  canvas.save();
  canvas.clipPath(face);
  if (s.beard != CoachBeard.none) {
    canvas.drawPath(
        Path()
          ..moveTo(_c.dx + 2.4, _c.dy - 2)
          ..cubicTo(_c.dx + 1.4, _c.dy + 4, _c.dx - 4, _c.dy + 5.6, _c.dx - 13, _c.dy + 5)
          ..lineTo(_c.dx - 13, _c.dy + 16)
          ..lineTo(_c.dx + 5, _c.dy + 16)
          ..lineTo(_c.dx + 5, _c.dy - 2)
          ..close(),
        _fill(s.beard == CoachBeard.light ? hair.withValues(alpha: 0.75) : hair));
  }
  // short hair at the back
  canvas.drawPath(Path()..addRect(Rect.fromLTRB(_c.dx + 3.6, _c.dy - 12, _c.dx + 14, _c.dy + 6)), _fill(hair));
  canvas.restore();
  if (s.beard == CoachBeard.full || s.beard == CoachBeard.long) {
    final deep = s.beard == CoachBeard.long ? 21.0 : 14.6;
    _shape(
        canvas,
        Path()
          ..moveTo(_c.dx - 9.8, _c.dy + 5)
          ..quadraticBezierTo(_c.dx - 12.4, _c.dy + deep - 3, _c.dx - 7.6, _c.dy + deep)
          ..quadraticBezierTo(_c.dx - 0.6, _c.dy + deep - 2.4, _c.dx + 3.4, _c.dy + 4)
          ..quadraticBezierTo(_c.dx - 3, _c.dy + 7, _c.dx - 9.8, _c.dy + 5)
          ..close(),
        hair,
        shade: 0.6,
        line: 0.45);
  }
  _shape(canvas, Path()..addOval(Rect.fromCenter(center: _c + const Offset(3, 0.6), width: 4.2, height: 6)), s.skin, shade: 0.5, line: 0.5);
  if (s.look.glasses) {
    final g = _pen(const Color(0xFF3B3431), 0.75);
    canvas.drawOval(Rect.fromCenter(center: _c + const Offset(-7.8, -1.6), width: 4, height: 6), g);
    canvas.drawLine(_c + const Offset(-5.8, -2), _c + const Offset(2.6, -1.8), g);
  }
  final top = Path()
    ..moveTo(_c.dx - 10.6, _c.dy - 5)
    ..cubicTo(_c.dx - 11, _c.dy - 18, _c.dx + 11, _c.dy - 19.6, _c.dx + 11.6, _c.dy - 3)
    ..quadraticBezierTo(_c.dx, _c.dy - 7.6, _c.dx - 10.6, _c.dy - 5)
    ..close();
  switch (s.head) {
    case _Wear.fez:
      _shape(canvas, Path()..addPolygon([_c + const Offset(-9.8, -6.4), _c + const Offset(-7.4, -20), _c + const Offset(9.4, -20), _c + const Offset(11, -5.4)], true), cloth, shade: 1.4);
      _fold(canvas, const Color(0xFF2C2023), _c + const Offset(1, -20), _c + const Offset(12, -9), 0.9);
    case _Wear.turban:
      final wrap = Path()
        ..moveTo(_c.dx - 12, _c.dy - 6)
        ..cubicTo(_c.dx - 14, _c.dy - 20, _c.dx + 13, _c.dy - 23, _c.dx + 13.4, _c.dy - 3)
        ..quadraticBezierTo(_c.dx, _c.dy - 7, _c.dx - 12, _c.dy - 6)
        ..close();
      _shape(canvas, wrap, cloth, shade: 1.3);
      canvas.save();
      canvas.clipPath(wrap);
      final ink = _pen(_line(cloth).withValues(alpha: 0.85), 0.5);
      canvas.drawPath(_curve([_c.dx - 13, _c.dy - 9, _c.dx, _c.dy - 12, _c.dx + 14, _c.dy - 6]), ink);
      canvas.drawPath(_curve([_c.dx - 12, _c.dy - 13, _c.dx, _c.dy - 16, _c.dx + 13, _c.dy - 10]), ink);
      canvas.drawPath(_curve([_c.dx - 8, _c.dy - 17, _c.dx + 2, _c.dy - 19, _c.dx + 11, _c.dy - 14]), ink);
      canvas.restore();
    case _Wear.shemagh || _Wear.ghutra:
      _checked(
          canvas,
          Path()
            ..moveTo(_c.dx - 9.4, _c.dy - 6)
            ..cubicTo(_c.dx - 11, _c.dy - 19, _c.dx + 13, _c.dy - 20, _c.dx + 13.6, _c.dy - 2)
            ..lineTo(_c.dx + 12, _c.dy + 14)
            ..lineTo(_c.dx - 1, _c.dy + 14)
            ..quadraticBezierTo(_c.dx + 1.6, _c.dy, _c.dx - 9.4, _c.dy - 6)
            ..close(),
          s);
      for (final y in const [-10.4, -8.0]) {
        canvas.drawPath(_curve([_c.dx - 9.8, _c.dy + y, _c.dx + 2, _c.dy + y - 2.4, _c.dx + 12.6, _c.dy + y + 2]), _pen(const Color(0xFF1E1D20), 2.1));
      }
    case _Wear.cap:
      _shape(canvas, top, cloth, shade: 1.3);
      canvas.drawPath(_curve([_c.dx - 10.4, _c.dy - 7.6, _c.dx, _c.dy - 10.2, _c.dx + 11.2, _c.dy - 5.6]), _pen(cloth.computeLuminance() > 0.5 ? _shade(cloth) : _lit(cloth, 0.3), 0.5));
    case _:
      _shape(canvas, top, hair, shade: 0.8);
  }
}

void _womanSideHead(Canvas canvas, _Style s) {
  final c = s.headCloth, face = _profile();
  _shape(canvas, face, _lit(s.skin, 0.1), shade: 0, line: 0.5);
  _blushSide(canvas);
  if (s.look.glasses) {
    canvas.drawOval(Rect.fromCenter(center: _c + const Offset(-7.6, -1.6), width: 4, height: 6), _pen(const Color(0xFF3B3431), 0.75));
  }
  final scarf = Path()
    ..moveTo(_c.dx - 9.6, _c.dy - 7)
    ..cubicTo(_c.dx - 10, _c.dy - 20, _c.dx + 13.6, _c.dy - 21, _c.dx + 13.6, _c.dy - 1)
    ..cubicTo(_c.dx + 13.6, _c.dy + 8, _c.dx + 9, _c.dy + 14, _c.dx, _c.dy + 16)
    ..quadraticBezierTo(_c.dx - 8, _c.dy + 17, _c.dx - 9.4, _c.dy + 11)
    ..cubicTo(_c.dx - 1, _c.dy + 11, _c.dx + 0.6, _c.dy - 5, _c.dx - 9.6, _c.dy - 7)
    ..close();
  _shape(canvas, scarf, c, shade: 1.8);
  final ink = _pen(_line(c).withValues(alpha: 0.7), 0.45);
  canvas.drawPath(_curve([_c.dx - 6, _c.dy - 11, _c.dx + 6, _c.dy - 7, _c.dx + 3, _c.dy + 11]), ink);
  canvas.drawPath(_curve([_c.dx - 2, _c.dy - 14.6, _c.dx + 11, _c.dy - 9, _c.dx + 7, _c.dy + 10]), ink);
}
