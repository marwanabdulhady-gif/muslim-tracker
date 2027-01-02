part of 'room.dart';

/// The colours of the library's books, softened for the room, in their order.
const _bindings = [Color(0xFF5C82C9), Color(0xFF4D9088), Color(0xFF9A78BE), Color(0xFFCF7793), Color(0xFFE2AC48), Color(0xFF6BA36F), Color(0xFF7C80C4), Color(0xFFA97C52)];

/// Where the drawings hang, over the counter: beside it at the top, and the
/// newest in the big place unless the season needs it. Two corners each, as
/// (x, z) steps along the wall.
const _bigPlace = (Offset(4.95, 6.35), Offset(7.45, 4.3));
const _smallPlaces = [(Offset(4.85, 7.75), Offset(6.1, 6.7)), (Offset(6.35, 7.75), Offset(7.6, 6.7)), (Offset(8.2, 7.75), Offset(9.55, 6.65))];

/// Where the wall of drawings is touched, and where its name is written.
final roomWall = Rect.fromPoints(roomAt(4.85, 0, 8.4), roomAt(7.6, 0, 5.1));

/// Hangs a drawing on any wall: [tl], [tr] and [bl] are the corners of its
/// sheet, the third of them below the first.
void hangInk(Canvas plain, List<InkStroke> strokes, Offset tl, Offset tr, Offset bl) {
  final across = (tr - tl), down = (bl - tl) / Drawing.shape;
  final sheet = Path()..addPolygon([tl, tr, tr + bl - tl, bl], true);
  plain
    ..save()
    ..clipPath(sheet)
    ..drawPath(sheet, Paint()..color = const Color(0xFFFFFDF6))
    ..transform(Float64List.fromList([across.dx, across.dy, 0, 0, down.dx, down.dy, 0, 0, 0, 0, 1, 0, tl.dx, tl.dy, 0, 1]));
  paintInk(plain, strokes, 1);
  plain.restore();
}

/// What the user brings into the room.
extension _Things on RoomPainter {
  bool get _seasonOnWall => around.feast.ramadan || const {SeasonalEvent.eidFitr, SeasonalEvent.dhulHijjah, SeasonalEvent.eidAdha, SeasonalEvent.israMiraj, SeasonalEvent.muharram}.contains(around.season);

  void _drawings(Canvas c, Canvas plain) {
    final left = own?.doodles ?? const <Drawing>[];
    if (own != null && left.isEmpty) {
      // an empty frame, for the first one
      final (a, b) = _smallPlaces[2];
      c.drawPath(_alongX(0, a.dx, b.dy, b.dx, a.dy), strokeP(const Color(0x99A9793F), 1.5));
    }
    final places = [if (!_seasonOnWall) _bigPlace, ..._smallPlaces];
    for (final (i, d) in left.take(places.length).indexed) {
      final (a, b) = places[i];
      final wood = const [_wood, _gold, _green, _red][i % 4];
      c.drawPath(_alongX(0, a.dx, b.dy, b.dx, a.dy), fillP(wood));
      const rim = 0.13;
      hangInk(plain, d.strokes, roomAt(a.dx + rim, 0, a.dy - rim), roomAt(b.dx - rim, 0, a.dy - rim), roomAt(a.dx + rim, 0, b.dy + rim));
      c.drawPath(_alongX(0, a.dx + rim, b.dy + rim, b.dx - rim, a.dy - rim), strokeP(_shade(wood), 1));
    }
  }

  /// Whether a drawing has taken the place of the shelf of cups.
  bool get _wallTaken => (own?.doodles.isNotEmpty ?? false) && !_seasonOnWall;

  /// The user's books. Those being read stand facing the room, with a ribbon
  /// as far down as they've come; the finished ones fill the shelves below.
  void _books(Canvas c, double x, double y0, double y1) {
    final reading = [for (final b in own!.books) if (!b.done) b], done = [for (final b in own!.books) if (b.done) b];
    double floor(int row) => 0.3 + row * 1.52;
    var y = y0 + 0.34;
    for (final b in reading.take(3)) {
      final z = floor(2), cover = _bindings[b.color % _bindings.length];
      c
        ..drawPath(_alongY(x, y, z, y + 0.7, z + 1.12), fillP(cover))
        ..drawPath(_alongY(x + 0.02, y + 0.13, z + 0.62, y + 0.57, z + 0.95), fillP(_cream))
        ..drawLine(roomAt(x + 0.03, y + 0.2, z + 0.78), roomAt(x + 0.03, y + 0.5, z + 0.78), strokeP(_dark, 1.1))
        ..drawPath(_alongY(x + 0.03, y + 0.07, z + 1.12 - 1.05 * b.read, y + 0.17, z + 1.12), fillP(_gold));
      y += 0.8;
    }
    // a place that waits for the next one
    if (reading.length < 3) c.drawPath(_alongY(x, y, floor(2), y + 0.62, floor(2) + 1.0), strokeP(const Color(0x99FFF6E3), 1.1));
    var row = 1;
    y = y0 + 0.3;
    for (final (i, b) in done.indexed) {
      final wide = 0.2 + b.thick * 0.06, high = 0.88 + (i * 5 % 4) * 0.11;
      if (y + wide > y1 - 0.26) {
        if (row == 0) break;
        row = 0;
        y = y0 + 0.3;
      }
      final z = floor(row), cover = _bindings[b.color % _bindings.length];
      c
        ..drawPath(_alongY(x, y, z, y + wide, z + high), fillP(cover))
        ..drawLine(roomAt(x + 0.02, y + 0.03, z + high - 0.22), roomAt(x + 0.02, y + wide - 0.03, z + high - 0.22), strokeP(_gold, 1.2));
      y += wide + 0.03;
    }
    // baskets and a little pot keep the rest company
    void pot(double y, int row) {
      final at = roomAt(x, y, floor(row));
      c
        ..drawPath(_poly([at + const Offset(-5, -8), at + const Offset(5, -8), at + const Offset(4, 0), at + const Offset(-4, 0)]), fillP(_clay))
        ..drawCircle(at + const Offset(0, -12), 5.4, fillP(_leaf));
    }

    void basket(double y, int row) {
      final z = floor(row);
      c.drawPath(_alongY(x, y, z, y + 0.95, z + 0.72), fillP(const Color(0xFFD9B27A)));
      for (final up in const [0.24, 0.48]) {
        c.drawLine(roomAt(x + 0.01, y + 0.06, z + up), roomAt(x + 0.01, y + 0.89, z + up), strokeP(_dark, 0.9));
      }
    }

    if (row == 1 && y < y1 - 1.0) pot(y1 - 0.72, 1);
    if (row == 1) {
      basket(y0 + 0.35, 0);
      basket(y0 + 1.6, 0);
    } else if (y < y1 - 1.4) {
      basket(y1 - 1.25, 0);
    }
  }

  /// The surah of the day's portion, on a card by the mushaf.
  void _surah(Canvas c, Canvas plain) {
    final text = own?.wird ?? '';
    if (text.isEmpty) return;
    final at = roomAt(1.75, 5.95), ar = RegExp('[\u0600-\u06FF]').hasMatch(text);
    final word = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontFamily: ar ? 'Aref Ruqaa' : 'Caveat', fontWeight: FontWeight.w700, fontSize: 8.6, height: 1.25, color: const Color(0xFF23473C))),
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      maxLines: 1,
    )..layout(maxWidth: 74);
    final card = Rect.fromCenter(center: at + const Offset(0, -1), width: word.width + 9, height: 13);
    c
      ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(card, const Radius.circular(3))), fillP(_cream))
      ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(card, const Radius.circular(3))), strokeP(_gold, 1.3));
    word.paint(plain, card.center - Offset(word.width / 2, word.height / 2));
    word.dispose();
  }

  /// The family, in small frames over the seat.
  void _faces(Canvas c) {
    final faces = own?.faces ?? const <RoomFace>[];
    for (final (i, f) in faces.indexed) {
      final x = 7.85 + i * 0.7, ink = Color(f.ink), at = roomAt(x + 0.3, 0, 3.45);
      c
        ..drawPath(_alongX(0, x, 2.95, x + 0.6, 3.98), fillP(_gold))
        ..drawPath(_alongX(0, x + 0.09, 3.05, x + 0.51, 3.88), fillP(_cream));
      const skin = Color(0xFFE8B98F);
      final body = Path()
        ..moveTo(at.dx - 3.6, at.dy + 4.2)
        ..quadraticBezierTo(at.dx - 3, at.dy + 0.4, at.dx, at.dy + 0.6)
        ..quadraticBezierTo(at.dx + 3, at.dy + 2, at.dx + 3.6, at.dy + 7.6)
        ..close();
      c.drawPath(body, fillP(ink));
      if (f.her) {
        c
          ..drawOval(Rect.fromCenter(center: at + const Offset(0, -2), width: 6.8, height: 7.6), fillP(ink))
          ..drawOval(Rect.fromCenter(center: at + const Offset(0, -2), width: 3.8, height: 4.6), fillP(skin));
      } else {
        c
          ..drawOval(Rect.fromCenter(center: at + const Offset(0, -1.8), width: 5, height: 5.8), fillP(skin))
          ..drawPath(Path()..addArc(Rect.fromCenter(center: at + const Offset(0, -2.6), width: 5.8, height: 5.6), math.pi, math.pi), fillP(const Color(0xFF4A3528)));
      }
    }
  }

  /// The journal, closed, with its pen on it.
  void _journal(Canvas c) {
    const z = 2.55;
    _box(c, 3.55, 1.02, z, 4.15, 1.62, z + 0.16, const Color(0xFF7D5BA6));
    c
      ..drawLine(roomAt(3.66, 1.02, z + 0.17), roomAt(3.66, 1.62, z + 0.17), strokeP(_gold, 1.3))
      ..drawLine(roomAt(3.8, 1.5, z + 0.24), roomAt(4.1, 1.12, z + 0.24), strokeP(_red, 1.8));
  }

  /// The mat lies open in a week with sport in it, and rolled up otherwise;
  /// what was played in the last month is left beside it.
  void _sport(Canvas c) {
    final own = this.own;
    final blue = _reef ? const Color(0xFFE3C98E) : const Color(0xFF7E8FC4);
    if (own != null && own.trained == 0) {
      _box(c, 6.0, 8.0, 0, 8.7, 8.6, 0.55, blue);
      final end = roomAt(8.7, 8.3, 0.28);
      c
        ..drawOval(Rect.fromCenter(center: end, width: 9, height: 13), fillP(_shade(blue)))
        ..drawOval(Rect.fromCenter(center: end, width: 4, height: 6), strokeP(const Color(0xFFDCE2F5), 1.2));
    } else {
      c
        ..drawPath(_flat(5.7, 6.5, 9.2, 8.5), fillP(blue))
        ..drawPath(_flat(5.95, 6.75, 8.95, 8.25), strokeP(_reef ? _kilim : const Color(0xFFDCE2F5), 1.3));
      if (_reef) {
        for (final x in const [6.35, 8.4]) {
          c.drawPath(_flat(x, 6.5, x + 0.16, 8.5), fillP(_leaf));
        }
      }
      _box(c, 9.2, 6.5, 0, 9.5, 8.5, 0.3, _reef ? const Color(0xFFCBA862) : const Color(0xFF6474AE));
    }
    // the more days this week, the more there is on the bar
    final plates = own == null ? 1 : (own.trained / 2).ceil().clamp(1, 3);
    for (final (x, y) in const [(6.3, 9.15), (7.7, 9.3)]) {
      final a = roomAt(x, y, 0.3), b = roomAt(x + 0.9, y, 0.3), out = (b - a) / (b - a).distance;
      c.drawLine(a, b, strokeP(const Color(0xFF8D8A96), 3));
      for (var i = 0; i < plates; i++) {
        for (final at in [a - out * (i * 3.4), b + out * (i * 3.4)]) {
          c.drawOval(Rect.fromCenter(center: at, width: 8 - i * 1.0, height: 12 - i * 2.0), fillP(const [Color(0xFF3F4457), _red, _gold][i]));
        }
      }
    }
    final played = own?.sports ?? const <String>{};
    if (played.contains('football')) {
      final at = roomAt(9.55, 9.0, 0.35);
      c
        ..drawCircle(at, 6.4, fillP(Colors.white))
        ..drawPath(_poly([for (var i = 0; i < 5; i++) at + Offset(math.sin(i * math.pi * 0.4), -math.cos(i * math.pi * 0.4)) * 2.7]), fillP(const Color(0xFF3F4457)));
      for (var i = 0; i < 5; i++) {
        final o = Offset(math.sin(i * math.pi * 0.4), -math.cos(i * math.pi * 0.4));
        c.drawLine(at + o * 2.7, at + o * 6, strokeP(const Color(0xFF3F4457), 1));
      }
    }
    if (played.contains('running') || played.contains('walking')) {
      for (final (i, x) in const [5.0, 5.45].indexed) {
        final at = roomAt(x, 9.35 - i * 0.12);
        c
          ..drawPath(
              Path()
                ..moveTo(at.dx - 5, at.dy - 5)
                ..lineTo(at.dx - 1, at.dy - 5.5)
                ..quadraticBezierTo(at.dx + 1, at.dy - 2, at.dx + 6, at.dy - 0.5)
                ..lineTo(at.dx + 6, at.dy + 2)
                ..lineTo(at.dx - 5, at.dy + 1)
                ..close(),
              fillP(_red))
          ..drawLine(at + const Offset(-5, 1.6), at + const Offset(6, 2.6), strokeP(_cream, 1.8));
      }
    }
  }
}
