part of 'doodle_icons.dart';

// More of the hand-drawn set: people, sports, home, money and small marks.

const _wSkin = Color(0xFFEBC09A), _wHair = Color(0xFF8A6A55), _wRed = Color(0xFFE8837A), _wBrown = Color(0xFFC79A6B);

Path _poly(List<Offset> pts, {bool close = true}) => Path()..addPolygon(pts, close);

void _ink(_Pen p, Paint w, Path shape) {
  _wash(p, shape, w);
  p.path(shape);
}

/// A small portrait. [hair] draws what is around the face.
void _portrait(_Pen p, {required void Function() hair, bool smile = true, bool glasses = false, double cy = 12.5, double r = 6.2}) {
  final face = _ov(12, cy, r, r);
  p.colour(face, _wSkin);
  p.circle(Offset(12, cy), r);
  p.dot(Offset(9.7, cy - 0.4), 0.8);
  p.dot(Offset(14.3, cy - 0.4), 0.8);
  if (glasses) {
    p.circle(Offset(9.6, cy - 0.4), 2);
    p.circle(Offset(14.4, cy - 0.4), 2);
  }
  if (smile) {
    p.path(Path()
      ..moveTo(9.9, cy + 2.4)
      ..quadraticBezierTo(12, cy + 4.2, 14.1, cy + 2.4));
  }
  hair();
}

Path _shoulders() => Path()
  ..moveTo(3.5, 22)
  ..quadraticBezierTo(5, 18.4, 9, 18.2)
  ..moveTo(15, 18.2)
  ..quadraticBezierTo(19, 18.4, 20.5, 22);

/// Short hair, sitting on top of the head.
Path _shortHair() => Path()
  ..moveTo(5.8, 11.5)
  ..quadraticBezierTo(5.5, 4.6, 12, 4.8)
  ..quadraticBezierTo(18.5, 4.6, 18.2, 11.5)
  ..quadraticBezierTo(16.5, 8.4, 12.5, 9)
  ..quadraticBezierTo(8, 9.6, 5.8, 11.5)
  ..close();

Path _racket(double cx, double cy) => _ov(cx, cy, 3.4, 4.2);

/// A player: standing figure with an arm up, plus [extra].
void _player(_Pen p, Paint w, void Function() extra) {
  _stickFigure(
      p,
      w,
      const [
        Offset(9, 8), Offset(9, 14.5), //
        Offset(9, 10), Offset(14, 8), Offset(9, 10), Offset(5.5, 13), //
        Offset(9, 14.5), Offset(12.5, 21), Offset(9, 14.5), Offset(5.5, 21),
      ],
      head: const Offset(9, 5));
  extra();
}

void _wheels(_Pen p, Paint w) {
  for (final x in const [6.0, 18.0]) {
    _wash(p, _ov(x, 17, 3.6, 3.6), w);
    p.circle(Offset(x, 17), 3.7);
  }
}

final Map<String, _Glyph> _things = {
  // ------------------------------------------------------------- people
  '👨': _Glyph(
      _wHair,
      (p, w) => _portrait(p, hair: () {
            _ink(p, w, _shortHair());
            p.path(_shoulders());
          })),
  '🧔': _Glyph(
      _wHair,
      (p, w) => _portrait(p, smile: false, hair: () {
            _ink(p, w, _shortHair());
            _ink(
                p,
                w,
                Path()
                  ..moveTo(5.9, 12.5)
                  ..quadraticBezierTo(6, 21.5, 12, 21.5)
                  ..quadraticBezierTo(18, 21.5, 18.1, 12.5)
                  ..quadraticBezierTo(16.5, 15.6, 12, 14.8)
                  ..quadraticBezierTo(7.5, 15.6, 5.9, 12.5)
                  ..close());
          })),
  '👩': _Glyph(
      _wHair,
      (p, w) => _portrait(p, hair: () {
            _ink(
                p,
                w,
                Path()
                  ..moveTo(5, 19)
                  ..quadraticBezierTo(3, 4.2, 12, 4.2)
                  ..quadraticBezierTo(21, 4.2, 19, 19)
                  ..quadraticBezierTo(17.5, 15, 17.6, 11)
                  ..quadraticBezierTo(14, 10.4, 12, 7.8)
                  ..quadraticBezierTo(10, 10.4, 6.4, 11)
                  ..quadraticBezierTo(6.5, 15, 5, 19)
                  ..close());
          })),
  '🧕': _Glyph(_wPurple, (p, w) {
    final veil = Path()
      ..moveTo(3.5, 21.5)
      ..quadraticBezierTo(5.5, 17, 5, 11.5)
      ..quadraticBezierTo(5.5, 3, 12, 3)
      ..quadraticBezierTo(18.5, 3, 19, 11.5)
      ..quadraticBezierTo(18.5, 17, 20.5, 21.5)
      ..close();
    _ink(p, w, veil);
    p.cover(_ov(12, 11.6, 4.6, 5), const Color(0xFFFFFBF2));
    p.colour(_ov(12, 11.6, 4.6, 5), _wSkin);
    p.circle(const Offset(12, 11.6), 4.8);
    p.dot(const Offset(10.2, 11.2), 0.8);
    p.dot(const Offset(13.8, 11.2), 0.8);
    p.path(Path()
      ..moveTo(10.4, 13.6)
      ..quadraticBezierTo(12, 15, 13.6, 13.6));
    p.line(const [Offset(8, 17.6), Offset(14.5, 20)]);
  }),
  '👴': _Glyph(
      _wGrey,
      (p, w) => _portrait(p, glasses: true, smile: false, hair: () {
            p.line(const [Offset(5.8, 11), Offset(4.6, 9), Offset(6.4, 7.6)]);
            p.line(const [Offset(18.2, 11), Offset(19.4, 9), Offset(17.6, 7.6)]);
            _ink(
                p,
                w,
                Path()
                  ..moveTo(8.4, 16)
                  ..quadraticBezierTo(12, 13.6, 15.6, 16)
                  ..quadraticBezierTo(15, 21.6, 12, 21.6)
                  ..quadraticBezierTo(9, 21.6, 8.4, 16)
                  ..close());
          })),
  '👵': _Glyph(
      _wGrey,
      (p, w) => _portrait(p, glasses: true, hair: () {
            _ink(p, w, _ov(12, 3.9, 2.4, 1.9));
            _ink(p, w, _shortHair());
            p.path(_shoulders());
          })),
  '👦': _Glyph(
      _wHair,
      (p, w) => _portrait(p, hair: () {
            _ink(
                p,
                w,
                _poly(const [
                  Offset(6, 11),
                  Offset(6, 6.5),
                  Offset(8.3, 7.2),
                  Offset(9.6, 4.2),
                  Offset(11.8, 6.4),
                  Offset(14.2, 4),
                  Offset(15.4, 6.8),
                  Offset(18, 6.2),
                  Offset(18, 11),
                  Offset(12, 8.8),
                ]));
            p.path(_shoulders());
          })),
  '👧': _Glyph(
      _wHair,
      (p, w) => _portrait(p, hair: () {
            _ink(p, w, _shortHair());
            for (final s in const [-1.0, 1.0]) {
              _ink(
                  p,
                  w,
                  Path()
                    ..moveTo(12 + 6.2 * s, 10)
                    ..quadraticBezierTo(12 + 11 * s, 9.5, 12 + 9.4 * s, 16.5)
                    ..quadraticBezierTo(12 + 6.6 * s, 15, 12 + 6.2 * s, 10)
                    ..close());
            }
          })),
  '🧒': _Glyph(
      _wHair,
      (p, w) => _portrait(p, hair: () {
            _ink(p, w, _shortHair());
            p.line(const [Offset(12, 4.8), Offset(13.2, 2.4), Offset(14.6, 3.4)]);
            p.path(_shoulders());
          })),
  '👶': _Glyph(
      _wSkin,
      (p, w) => _portrait(p, cy: 12.5, r: 7.4, hair: () {
            p.path(Path()
              ..moveTo(11, 5.4)
              ..quadraticBezierTo(11.4, 2.4, 13.6, 3)
              ..quadraticBezierTo(14.6, 4.8, 12.4, 4.8));
            p.colour(_ov(7.4, 14.6, 1.4, 1), _wPink);
            p.colour(_ov(16.6, 14.6, 1.4, 1), _wPink);
          })),
  '🫶': _Glyph(_wPink, (p, w) {
    _ink(p, w, _heart(0.6, const Offset(4.8, 1)));
    p.path(Path()
      ..moveTo(3, 21.5)
      ..quadraticBezierTo(2.5, 15, 6, 11.5)
      ..moveTo(21, 21.5)
      ..quadraticBezierTo(21.5, 15, 18, 11.5));
    p.line(const [Offset(8, 21.5), Offset(9.5, 17), Offset(12, 15.4), Offset(14.5, 17), Offset(16, 21.5)]);
  }),
  '👆': _Glyph(_wSkin, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(10, 12)
          ..lineTo(10, 4)
          ..quadraticBezierTo(11.7, 1.8, 13.4, 4)
          ..lineTo(13.4, 10.5)
          ..quadraticBezierTo(19.5, 10.6, 19.5, 14)
          ..quadraticBezierTo(19.5, 20.5, 14.5, 21.4)
          ..quadraticBezierTo(8.5, 21.8, 5, 14.4)
          ..quadraticBezierTo(7, 12.2, 10, 15.4)
          ..close());
  }),
  '🥺': _Glyph(_wGold, (p, w) {
    _face(p, w, mouth: -1.6);
    p.circle(const Offset(9, 10.8), 2);
    p.circle(const Offset(15, 10.8), 2);
  }),
  '🤫': _Glyph(_wGold, (p, w) {
    _face(p, w, mouth: 0, flat: true);
    p.line(const [Offset(12, 13), Offset(12, 20.5)]);
  }),

  // ------------------------------------------------------------- sports
  '⚽': _Glyph(_wGrey, (p, w) {
    _wash(p, _ov(12, 12, 9, 9), w);
    p.circle(const Offset(12, 12), 9);
    final penta = _poly([for (var i = 0; i < 5; i++) Offset(12 + 3.4 * math.sin(i * 1.2566), 12 - 3.4 * math.cos(i * 1.2566))]);
    p.path(penta, fill: true);
    for (var i = 0; i < 5; i++) {
      final v = Offset(math.sin(i * 1.2566), -math.cos(i * 1.2566));
      p.line([const Offset(12, 12) + v * 3.4, const Offset(12, 12) + v * 8.6]);
    }
  }),
  '🏐': _Glyph(_wGold, (p, w) {
    _wash(p, _ov(12, 12, 9, 9), w);
    p.circle(const Offset(12, 12), 9);
    p.path(Path()
      ..moveTo(12, 12)
      ..quadraticBezierTo(8, 7, 12.5, 3.2)
      ..moveTo(12, 12)
      ..quadraticBezierTo(18, 10.5, 20, 15.5)
      ..moveTo(12, 12)
      ..quadraticBezierTo(10.5, 18, 4.5, 17));
  }),
  '🏋': _Glyph(_wRed, (p, w) {
    p.line(const [Offset(1.6, 12), Offset(22.4, 12)]);
    _ink(p, w, _rr(4.4, 5.6, 7.6, 18.4, 1));
    _ink(p, w, _rr(16.4, 5.6, 19.6, 18.4, 1));
    _ink(p, w, _rr(2.4, 8.4, 4.4, 15.6, 0.8));
    _ink(p, w, _rr(19.6, 8.4, 21.6, 15.6, 0.8));
  }),
  '🚴': _Glyph(_wBlue, (p, w) {
    _wheels(p, w);
    p.line(const [Offset(6, 17), Offset(10, 11), Offset(16, 11), Offset(18, 17)]);
    p.line(const [Offset(10, 11), Offset(12.5, 17), Offset(16, 11)]);
    p.line(const [Offset(10.5, 11), Offset(12.5, 6.8), Offset(16, 9)]);
    p.circle(const Offset(14, 4), 2);
  }),
  '🚵': _Glyph(_wGreen, (p, w) {
    _wheels(p, w);
    p.line(const [Offset(6, 17), Offset(10, 11), Offset(16, 11), Offset(18, 17)]);
    p.line(const [Offset(10.5, 11), Offset(12.5, 6.8), Offset(16, 9)]);
    p.circle(const Offset(14, 4), 2);
    p.line(const [Offset(1.5, 8), Offset(4.5, 3.5), Offset(7.5, 8)]);
  }),
  '🏓': _Glyph(_wRed, (p, w) {
    _ink(p, w, _ov(10, 9.5, 6.4, 6.4));
    p.line(const [Offset(14.2, 14.6), Offset(18.6, 20.4)]);
    p.line(const [Offset(12.6, 15.8), Offset(16.8, 21.4), Offset(18.6, 20.4)]);
    p.circle(const Offset(19.4, 6), 1.8);
  }),
  '🎾': _Glyph(_wGreen, (p, w) {
    _wash(p, _ov(12, 12, 9, 9), w);
    p.circle(const Offset(12, 12), 9);
    p.path(Path()
      ..moveTo(5, 6.2)
      ..quadraticBezierTo(10, 12, 5, 17.8)
      ..moveTo(19, 6.2)
      ..quadraticBezierTo(14, 12, 19, 17.8));
  }),
  '🏸': _Glyph(_wBlue, (p, w) {
    _ink(p, w, _racket(8, 8));
    p.line(const [Offset(5, 7), Offset(11, 7)]);
    p.line(const [Offset(5, 9.5), Offset(11, 9.5)]);
    p.line(const [Offset(8, 4), Offset(8, 12)]);
    p.line(const [Offset(8.8, 12.4), Offset(12, 21)]);
    p.line(const [Offset(17, 18), Offset(15, 12.5), Offset(20.5, 12.5), Offset(18.6, 18)]);
    p.circle(const Offset(17.8, 19), 1.5);
  }),
  '🥊': _Glyph(_wRed, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(7, 16)
          ..quadraticBezierTo(3.4, 11, 5.4, 6.6)
          ..quadraticBezierTo(8, 2.8, 14, 3.6)
          ..quadraticBezierTo(20.4, 4.6, 19, 10.4)
          ..quadraticBezierTo(18.4, 13.6, 16.4, 16)
          ..close());
    p.path(_rr(7, 16, 16.4, 21, 1));
    p.line(const [Offset(5.6, 11), Offset(10.5, 11), Offset(11.5, 8.6)]);
  }),
  '🥋': _Glyph(_wGrey, (p, w) {
    _ink(
        p,
        w,
        _poly(const [
          Offset(8, 3.5),
          Offset(2.5, 8),
          Offset(5, 12),
          Offset(7, 10.6),
          Offset(7, 21),
          Offset(17, 21),
          Offset(17, 10.6),
          Offset(19, 12),
          Offset(21.5, 8),
          Offset(16, 3.5),
        ]));
    p.line(const [Offset(8, 3.5), Offset(13.5, 14)]);
    p.line(const [Offset(16, 3.5), Offset(10.5, 14)]);
    p.line(const [Offset(7, 14.6), Offset(17, 14.6)]);
    p.line(const [Offset(12, 14.8), Offset(10.6, 19)]);
    p.line(const [Offset(12, 14.8), Offset(14, 18.6)]);
  }),
  '🧗': _Glyph(_wBrown, (p, w) {
    _ink(p, w, _poly(const [Offset(22, 2), Offset(16.5, 2), Offset(18, 8), Offset(15.6, 13), Offset(17, 22), Offset(22, 22)]));
    _stickFigure(
        p,
        Paint()..color = _wGreen,
        const [
          Offset(9.5, 9), Offset(8.6, 14.5), Offset(9.5, 10), Offset(16.5, 6), Offset(9.5, 10), Offset(15, 11.5), //
          Offset(8.6, 14.5), Offset(15.5, 15.5), Offset(8.6, 14.5), Offset(11, 21),
        ],
        head: const Offset(9.4, 6));
  }),
  '🤾': _Glyph(_wOrange, (p, w) => _player(p, w, () => _ink(p, w, _ov(17, 6, 2.6, 2.6)))),
  '🛹': _Glyph(_wTeal, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(2, 9)
          ..quadraticBezierTo(4, 13, 7, 13)
          ..lineTo(17, 13)
          ..quadraticBezierTo(20, 13, 22, 9)
          ..quadraticBezierTo(21, 15.4, 17, 15.4)
          ..lineTo(7, 15.4)
          ..quadraticBezierTo(3, 15.4, 2, 9)
          ..close());
    p.circle(const Offset(7.5, 18), 1.8);
    p.circle(const Offset(16.5, 18), 1.8);
  }),
  '⛷': _Glyph(_wBlue, (p, w) {
    _stickFigure(
        p,
        w,
        const [
          Offset(12, 7.6), Offset(9, 12.5), Offset(11.4, 9), Offset(16, 11.6), Offset(9, 12.5), Offset(13.4, 15), Offset(13.4, 15),
          Offset(11.4, 18.6), //
        ],
        head: const Offset(13, 5));
    p.line(const [Offset(2.5, 15.4), Offset(20, 21.6), Offset(21.8, 20.8)]);
    p.line(const [Offset(16, 11.6), Offset(18.4, 19)]);
  }),
  '🏇': _Glyph(_wBrown, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(3, 13)
          ..quadraticBezierTo(8, 10.5, 14, 12)
          ..lineTo(18, 6.4)
          ..lineTo(19, 4.6)
          ..lineTo(20, 6.6)
          ..lineTo(22, 9.6)
          ..lineTo(20.4, 11)
          ..lineTo(18.6, 10.4)
          ..quadraticBezierTo(18, 15.4, 14.6, 16.4)
          ..lineTo(6, 16.4)
          ..close());
    p.line(const [Offset(6, 16.4), Offset(3, 21)]);
    p.line(const [Offset(8, 16.4), Offset(9, 21)]);
    p.line(const [Offset(14.6, 16.4), Offset(13, 21)]);
    p.line(const [Offset(16.6, 15.4), Offset(20, 19.6)]);
    p.line(const [Offset(10, 11.4), Offset(11, 6.6), Offset(15, 9.4)]);
    p.circle(const Offset(11.6, 4.2), 1.9);
  }),
  '🚣': _Glyph(_wBlue, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(2, 14)
          ..lineTo(22, 14)
          ..quadraticBezierTo(19.5, 19, 16, 19)
          ..lineTo(8, 19)
          ..quadraticBezierTo(4.5, 19, 2, 14)
          ..close());
    p.circle(const Offset(11, 5), 2.2);
    p.line(const [Offset(11, 7.6), Offset(11, 14)]);
    p.line(const [Offset(11, 9.4), Offset(15.6, 11)]);
    p.line(const [Offset(13, 7.6), Offset(20, 21.5)]);
  }),
  '🏌': _Glyph(_wGreen, (p, w) {
    _player(p, w, () => p.line(const [Offset(14, 8), Offset(19, 20), Offset(21.5, 20)]));
    p.dot(const Offset(16, 20.6), 1);
  }),
  '🪂': _Glyph(_wOrange, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(2.5, 10)
          ..quadraticBezierTo(3.5, 2.6, 12, 2.6)
          ..quadraticBezierTo(20.5, 2.6, 21.5, 10)
          ..quadraticBezierTo(18.4, 7.8, 15.4, 10)
          ..quadraticBezierTo(12, 7.8, 8.6, 10)
          ..quadraticBezierTo(5.6, 7.8, 2.5, 10)
          ..close());
    p.line(const [Offset(2.8, 10), Offset(11.4, 17)]);
    p.line(const [Offset(21.2, 10), Offset(12.6, 17)]);
    p.circle(const Offset(12, 17), 1.6);
    p.line(const [Offset(12, 18.6), Offset(12, 21.8)]);
  }),
  '🤺': _Glyph(_wPurple, (p, w) => _player(p, w, () => p.line(const [Offset(14, 8), Offset(22, 5)]))),
  '🏒': _Glyph(_wBrown, (p, w) {
    _ink(p, w, _poly(const [Offset(16, 2.5), Offset(18, 3), Offset(12.6, 19), Offset(4, 21), Offset(3.4, 18.4), Offset(10.6, 17)]));
    _ink(p, w, _ov(18.4, 19.4, 3, 1.6));
  }),

  // -------------------------------------------------------- home & money
  '💸': _Glyph(_wGreen, (p, w) {
    _ink(p, w, _rr(2.5, 8, 18.5, 18, 1));
    p.circle(const Offset(10.5, 13), 2.6);
    p.path(Path()
      ..moveTo(18.5, 9.6)
      ..quadraticBezierTo(21, 4, 23, 5.6)
      ..moveTo(18.5, 13)
      ..quadraticBezierTo(21.4, 9, 23, 10));
    p.line(const [Offset(5, 10.4), Offset(6.2, 10.4)]);
    p.line(const [Offset(14.8, 15.6), Offset(16, 15.6)]);
  }),
  '🏦': _Glyph(_wSand, (p, w) {
    _ink(p, w, _poly(const [Offset(2.5, 9), Offset(12, 3), Offset(21.5, 9)]));
    for (final x in const [5.5, 10.0, 14.0, 18.5]) {
      p.line([Offset(x, 10.4), Offset(x, 18)]);
    }
    p.line(const [Offset(2.5, 20.4), Offset(21.5, 20.4)]);
    p.dot(const Offset(12, 6.8), 0.9);
  }),
  '🛒': _Glyph(_wOrange, (p, w) {
    _ink(p, w, _poly(const [Offset(6, 7), Offset(21, 7), Offset(18.6, 14.6), Offset(8, 14.6)]));
    p.line(const [Offset(2.4, 3.6), Offset(5, 3.6), Offset(8.4, 17.4), Offset(18.6, 17.4)]);
    p.circle(const Offset(10, 20.2), 1.4);
    p.circle(const Offset(17, 20.2), 1.4);
  }),
  '🛍': _Glyph(_wPink, (p, w) {
    _ink(p, w, _poly(const [Offset(4.5, 8), Offset(19.5, 8), Offset(20.6, 21), Offset(3.4, 21)]));
    p.path(Path()
      ..moveTo(8.4, 11)
      ..quadraticBezierTo(8.4, 3, 12, 3)
      ..quadraticBezierTo(15.6, 3, 15.6, 11));
  }),
  '🚗': _Glyph(_wRed, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(2.4, 16.6)
          ..lineTo(2.8, 12)
          ..lineTo(6, 11)
          ..lineTo(8.4, 6.4)
          ..lineTo(15.6, 6.4)
          ..lineTo(18.4, 11)
          ..lineTo(21.4, 12)
          ..lineTo(21.6, 16.6)
          ..close());
    p.line(const [Offset(6.4, 11), Offset(18, 11)]);
    p.line(const [Offset(12, 6.6), Offset(12, 11)]);
    for (final x in const [7.0, 17.0]) {
      p.cover(_ov(x, 17, 2.2, 2.2), const Color(0xFFFFFBF2));
      p.circle(Offset(x, 17), 2.3);
    }
  }),
  '📦': _Glyph(_wBrown, (p, w) {
    _ink(p, w, _poly(const [Offset(3, 8), Offset(12, 4), Offset(21, 8), Offset(21, 17.4), Offset(12, 21.6), Offset(3, 17.4)]));
    p.line(const [Offset(3, 8), Offset(12, 12), Offset(21, 8)]);
    p.line(const [Offset(12, 12), Offset(12, 21.4)]);
    p.line(const [Offset(7.4, 6), Offset(16.4, 10)]);
  }),
  '🗺': _Glyph(_wSand, (p, w) {
    _ink(p, w,
        _poly(const [Offset(2.5, 6), Offset(9, 3.6), Offset(15, 6), Offset(21.5, 3.6), Offset(21.5, 18), Offset(15, 20.4), Offset(9, 18), Offset(2.5, 20.4)]));
    p.line(const [Offset(9, 3.6), Offset(9, 18)]);
    p.line(const [Offset(15, 6), Offset(15, 20.4)]);
  }),
  '🧾': _Glyph(_wSand, (p, w) {
    _ink(
        p,
        w,
        _poly(const [
          Offset(5.5, 3),
          Offset(18.5, 3),
          Offset(18.5, 21),
          Offset(16.3, 19),
          Offset(14.2, 21),
          Offset(12, 19),
          Offset(9.8, 21),
          Offset(7.7, 19),
          Offset(5.5, 21),
        ]));
    p.line(const [Offset(8, 7.4), Offset(16, 7.4)]);
    p.line(const [Offset(8, 11), Offset(13, 11)]);
    p.line(const [Offset(8, 14.6), Offset(16, 14.6)]);
  }),
  '💊': _Glyph(_wRed, (p, w) {
    final pill = Path()
      ..moveTo(5, 13)
      ..lineTo(13, 5)
      ..quadraticBezierTo(17, 3, 19.4, 5.6)
      ..quadraticBezierTo(21, 8.4, 19, 11)
      ..lineTo(11, 19)
      ..quadraticBezierTo(7, 21, 4.6, 18.4)
      ..quadraticBezierTo(3, 15.6, 5, 13)
      ..close();
    _wash(p, _poly(const [Offset(5, 13), Offset(9, 9), Offset(15, 15), Offset(11, 19), Offset(7, 20), Offset(4.4, 17)]), w);
    p.path(pill);
    p.line(const [Offset(9, 9), Offset(15, 15)]);
  }),
  '🧹': _Glyph(_wGold, (p, w) {
    p.line(const [Offset(20, 3), Offset(12, 12.4)]);
    _ink(p, w, _poly(const [Offset(9.4, 10.6), Offset(14, 14.6), Offset(10, 21), Offset(3, 16)]));
    p.line(const [Offset(9.8, 13.6), Offset(5.4, 17.4)]);
    p.line(const [Offset(11.6, 15), Offset(8, 19.4)]);
  }),
  '🛋': _Glyph(_wTeal, (p, w) {
    _ink(p, w, _rr(5, 6, 19, 14));
    _ink(
        p,
        w,
        Path()
          ..moveTo(2.5, 11)
          ..lineTo(5.4, 11)
          ..lineTo(5.8, 14.4)
          ..lineTo(18.2, 14.4)
          ..lineTo(18.6, 11)
          ..lineTo(21.5, 11)
          ..lineTo(21, 18.6)
          ..lineTo(3, 18.6)
          ..close());
    p.line(const [Offset(5, 18.6), Offset(5, 21)]);
    p.line(const [Offset(19, 18.6), Offset(19, 21)]);
  }),
  '🍳': _Glyph(_wGrey, (p, w) {
    _ink(p, w, _ov(9.6, 12, 7.2, 7.2));
    p.line(const [Offset(16.6, 11), Offset(22.4, 9.6)]);
    p.line(const [Offset(16.8, 13), Offset(22.6, 11.6)]);
    p.colour(_ov(9.6, 12, 2.4, 2.4), _wGold);
    p.circle(const Offset(9.6, 12), 2.5);
  }),
  '👗': _Glyph(_wPink, (p, w) {
    _ink(
        p,
        w,
        _poly(const [
          Offset(8, 3),
          Offset(9.4, 5.4),
          Offset(14.6, 5.4),
          Offset(16, 3),
          Offset(17.4, 8),
          Offset(14.8, 11),
          Offset(19.6, 21),
          Offset(4.4, 21),
          Offset(9.2, 11),
          Offset(6.6, 8),
        ]));
    p.line(const [Offset(9.2, 11), Offset(14.8, 11)]);
  }),
  '🔤': _Glyph(_wBlue, (p, w) {
    _ink(p, w, _rr(2.6, 3.4, 21.4, 20.6, 2.4));
    p.line(const [Offset(5.4, 16.6), Offset(9, 7), Offset(12.6, 16.6)]);
    p.line(const [Offset(6.6, 13.4), Offset(11.4, 13.4)]);
    p.circle(const Offset(16, 14.4), 2.2);
    p.line(const [Offset(18.4, 11.8), Offset(18.4, 16.8)]);
  }),
  '🧭': _Glyph(_wOrange, (p, w) {
    _ink(p, w, _ov(12, 12, 9, 9));
    final needle = _poly(const [Offset(16.6, 7), Offset(13.6, 13.4), Offset(7.4, 17), Offset(10.4, 10.6)]);
    p.cover(needle, const Color(0xFFFFFFFF));
    p.colour(_poly(const [Offset(16.6, 7), Offset(13.6, 13.4), Offset(10.4, 10.6)]), const Color(0xFFD9604C));
    p.path(needle);
    p.dot(const Offset(12, 12), 0.9);
  }),
  '📌': _Glyph(_wRed, (p, w) {
    p.line(const [Offset(12, 14.6), Offset(12, 21.6)]);
    _ink(p, w, _poly(const [Offset(9, 3.4), Offset(15, 3.4), Offset(14.4, 9), Offset(17.6, 14.6), Offset(6.4, 14.6), Offset(9.6, 9)]));
    p.line(const [Offset(7.8, 3.4), Offset(16.2, 3.4)]);
  }),
  '🎒': _Glyph(_wOrange, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(5, 21)
          ..lineTo(5, 11)
          ..quadraticBezierTo(5, 5.6, 12, 5.6)
          ..quadraticBezierTo(19, 5.6, 19, 11)
          ..lineTo(19, 21)
          ..close());
    p.path(Path()
      ..moveTo(9.4, 5.6)
      ..quadraticBezierTo(9.4, 2.4, 12, 2.4)
      ..quadraticBezierTo(14.6, 2.4, 14.6, 5.6));
    p.path(_rr(8, 14, 16, 21, 1.4));
    p.line(const [Offset(8.4, 10.4), Offset(15.6, 10.4)]);
  }),
  '🍎': _Glyph(_wRed, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(12, 8)
          ..quadraticBezierTo(5, 4.6, 3.8, 11.6)
          ..quadraticBezierTo(4, 19, 9, 21)
          ..quadraticBezierTo(12, 19.8, 15, 21)
          ..quadraticBezierTo(20, 19, 20.2, 11.6)
          ..quadraticBezierTo(19, 4.6, 12, 8)
          ..close());
    p.line(const [Offset(12, 8), Offset(12.6, 3.6)]);
    _ink(
        p,
        Paint()..color = _wGreen,
        Path()
          ..moveTo(12.8, 5.4)
          ..quadraticBezierTo(14.6, 1.8, 18.4, 2.8)
          ..quadraticBezierTo(17, 6.2, 12.8, 5.4)
          ..close());
  }),
  '🥤': _Glyph(_wRed, (p, w) {
    _ink(p, w, _poly(const [Offset(6, 8.4), Offset(18, 8.4), Offset(16.4, 21.4), Offset(7.6, 21.4)]));
    p.line(const [Offset(4.8, 8.4), Offset(19.2, 8.4)]);
    p.line(const [Offset(12, 8.2), Offset(13.4, 3), Offset(17, 2.4)]);
  }),
  '☕': _Glyph(_wRed, (p, w) {
    // a small glass of tea on its saucer
    _ink(p, w, Path()..moveTo(7.4, 7.4)..quadraticBezierTo(9.6, 12, 8.2, 17.6)..lineTo(15.8, 17.6)..quadraticBezierTo(14.4, 12, 16.6, 7.4)..close());
    _ink(p, w, _rr(4.4, 18.6, 19.6, 20.6, 1));
  }),
  '🎁': _Glyph(_wPink, (p, w) {
    _ink(p, w, _rr(4.4, 11, 19.6, 21, 0.8));
    _ink(p, w, _rr(3, 7.4, 21, 11, 0.8));
    p.line(const [Offset(12, 7.4), Offset(12, 21)]);
    p.path(Path()
      ..moveTo(12, 7.2)
      ..quadraticBezierTo(6, 6.6, 7.4, 3.6)
      ..quadraticBezierTo(10, 2, 12, 7.2)
      ..quadraticBezierTo(14, 2, 16.6, 3.6)
      ..quadraticBezierTo(18, 6.6, 12, 7.2));
  }),
  '🎉': _Glyph(_wGold, (p, w) {
    _ink(p, w, _poly(const [Offset(3, 21.4), Offset(8, 9), Offset(15.4, 16.6)]));
    p.path(Path()
      ..moveTo(12, 9.4)
      ..quadraticBezierTo(15.4, 7, 13, 3.4)
      ..moveTo(15.4, 12)
      ..quadraticBezierTo(18, 9, 21.4, 11));
    for (final o in const [Offset(17.4, 5), Offset(21, 6.6), Offset(9, 4.6), Offset(20, 16), Offset(17.6, 18.6)]) {
      p.dot(o, 0.9);
    }
  }),
  '📱': _Glyph(_wBlue, (p, w) {
    final b = _rr(6.5, 2.5, 17.5, 21.5, 2.4);
    _wash(p, _rr(8, 5.4, 16, 17.6, 0.6), w);
    p.path(b);
    p.line(const [Offset(6.6, 18), Offset(17.4, 18)]);
    p.dot(const Offset(12, 19.8), 0.8);
  }),
  '🎙': _Glyph(_wGrey, (p, w) {
    _ink(p, w, _rr(8.6, 2.6, 15.4, 14, 3.4));
    p.path(Path()
      ..moveTo(5, 11)
      ..quadraticBezierTo(5.4, 17.6, 12, 17.6)
      ..quadraticBezierTo(18.6, 17.6, 19, 11));
    p.line(const [Offset(12, 17.6), Offset(12, 21.4)]);
    p.line(const [Offset(8.4, 21.4), Offset(15.6, 21.4)]);
  }),
  '🔒': _Glyph(_wGold, (p, w) {
    _ink(p, w, _rr(4.5, 10.4, 19.5, 21));
    p.path(Path()
      ..moveTo(7.6, 10.4)
      ..quadraticBezierTo(7, 3, 12, 3)
      ..quadraticBezierTo(17, 3, 16.4, 10.4));
    p.dot(const Offset(12, 14.8), 1.3);
    p.line(const [Offset(12, 15), Offset(12, 18)]);
  }),
  '✉': _Glyph(_wSand, (p, w) {
    _ink(p, w, _rr(3, 5.6, 21, 18.6));
    p.line(const [Offset(3, 6), Offset(12, 13), Offset(21, 6)]);
  }),
  '💬': _Glyph(_wBlue, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(12, 4)
          ..quadraticBezierTo(21.4, 4, 21.4, 10.8)
          ..quadraticBezierTo(21.4, 17.4, 12, 17.4)
          ..lineTo(9.6, 17.4)
          ..lineTo(5.4, 21)
          ..lineTo(6, 16.4)
          ..quadraticBezierTo(2.6, 14.6, 2.6, 10.8)
          ..quadraticBezierTo(2.6, 4, 12, 4)
          ..close());
    p.line(const [Offset(7.4, 9), Offset(16.6, 9)]);
    p.line(const [Offset(7.4, 12.6), Offset(13, 12.6)]);
  }),
  '🗑': _Glyph(_wGrey, (p, w) {
    _ink(p, w, _poly(const [Offset(6, 6.5), Offset(18, 6.5), Offset(16.7, 21), Offset(7.3, 21)]));
    p.line(const [Offset(4, 6.5), Offset(20, 6.5)]);
    p.line(const [Offset(9.5, 6.5), Offset(10, 3.8), Offset(14, 3.8), Offset(14.5, 6.5)]);
    p.line(const [Offset(10.2, 10), Offset(10.5, 17)]);
    p.line(const [Offset(13.8, 10), Offset(13.5, 17)]);
  }),
  '⏰': _Glyph(_wRed, (p, w) {
    _wash(p, _ov(12, 13, 7.4, 7.4), w);
    p.circle(const Offset(12, 13), 7.4);
    p.line(const [Offset(12, 8.8), Offset(12, 13), Offset(15, 15)]);
    p.line(const [Offset(3, 7), Offset(6.6, 3.6)]);
    p.line(const [Offset(21, 7), Offset(17.4, 3.6)]);
    p.line(const [Offset(7, 19), Offset(5, 21.6)]);
    p.line(const [Offset(17, 19), Offset(19, 21.6)]);
  }),
  '🧩': _Glyph(_wPurple, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(4, 8)
          ..lineTo(9, 8)
          ..quadraticBezierTo(7.4, 3, 11, 3)
          ..quadraticBezierTo(14.6, 3, 13, 8)
          ..lineTo(18, 8)
          ..lineTo(18, 12)
          ..quadraticBezierTo(22, 10.6, 22, 14)
          ..quadraticBezierTo(22, 17.4, 18, 16)
          ..lineTo(18, 21)
          ..lineTo(4, 21)
          ..close());
  }),

  // ------------------------------------------------------------- nature
  '🌇': _Glyph(_wOrange, (p, w) {
    final sun = Path()..addArc(Rect.fromCircle(center: const Offset(12, 14), radius: 5.4), math.pi, math.pi);
    _ink(p, w, sun);
    p.line(const [Offset(2.5, 14.4), Offset(21.5, 14.4)]);
    p.line(const [Offset(5, 17.6), Offset(19, 17.6)]);
    p.line(const [Offset(8.6, 20.8), Offset(15.4, 20.8)]);
    p.line(const [Offset(12, 2.6), Offset(12, 6.4), Offset(10.4, 4.8)]);
    p.line(const [Offset(12, 6.4), Offset(13.6, 4.8)]);
  }),
  '☁': _Glyph(_wBlue, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(7, 18.6)
          ..quadraticBezierTo(2, 18.4, 2.6, 14.4)
          ..quadraticBezierTo(3.4, 11, 7, 11.4)
          ..quadraticBezierTo(8.4, 6, 13, 6.6)
          ..quadraticBezierTo(17, 7, 17.4, 11)
          ..quadraticBezierTo(21.6, 11, 21.6, 14.8)
          ..quadraticBezierTo(21.4, 18.6, 17.6, 18.6)
          ..close());
  }),
  '🌓': _Glyph(_wGold, (p, w) {
    _wash(p, Path()..addArc(Rect.fromCircle(center: const Offset(12, 12), radius: 8.6), -math.pi / 2, math.pi), w);
    p.circle(const Offset(12, 12), 8.6);
    p.line(const [Offset(12, 3.4), Offset(12, 20.6)]);
  }),
  '🌿': _Glyph(_wGreen, (p, w) {
    p.line(const [Offset(5, 21.4), Offset(10, 13), Offset(18, 4)]);
    for (final (x, y, s) in const [(9.0, 14.6, 1.0), (12.6, 10.2, 1.0), (9.0, 14.6, -1.0), (12.6, 10.2, -1.0)]) {
      _ink(
          p,
          w,
          Path()
            ..moveTo(x, y)
            ..quadraticBezierTo(x + 4 * s, y + (s > 0 ? 2.6 : -5), x + (s > 0 ? 7 : -3.6), y + (s > 0 ? -1.4 : -6))
            ..quadraticBezierTo(x + (s > 0 ? 3 : 1), y + (s > 0 ? -3 : -4), x, y)
            ..close());
    }
  }),
  '🌳': _Glyph(_wGreen, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(8, 14.6)
          ..quadraticBezierTo(2.4, 14, 4, 9.6)
          ..quadraticBezierTo(5, 3, 12, 3)
          ..quadraticBezierTo(19, 3, 20, 9.6)
          ..quadraticBezierTo(21.6, 14, 16, 14.6)
          ..close());
    p.line(const [Offset(10.6, 21.4), Offset(11, 11)]);
    p.line(const [Offset(13.6, 21.4), Offset(13.2, 11)]);
    p.line(const [Offset(7.6, 21.4), Offset(16.6, 21.4)]);
  }),
  '🌵': _Glyph(_wGreen, (p, w) {
    _ink(p, w, _rr(9.6, 3, 14.4, 21, 2.4));
    p.path(Path()
      ..moveTo(9.6, 14)
      ..quadraticBezierTo(4.6, 14, 4.8, 8)
      ..moveTo(14.4, 12)
      ..quadraticBezierTo(19.4, 12, 19.2, 6));
    p.line(const [Offset(6, 21.4), Offset(18, 21.4)]);
  }),
  '🐪': _Glyph(_wBrown, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(3, 14)
          ..quadraticBezierTo(5, 10, 8, 10)
          ..quadraticBezierTo(11, 4, 14, 10.6)
          ..quadraticBezierTo(17, 13, 17.6, 6)
          ..lineTo(21.6, 6)
          ..lineTo(21.4, 8)
          ..lineTo(19.6, 8.2)
          ..quadraticBezierTo(19.4, 16, 14.6, 16)
          ..lineTo(5, 16)
          ..close());
    for (final x in const [5.4, 7.8, 13.0, 15.4]) {
      p.line([Offset(x, 16), Offset(x, 21.4)]);
    }
  }),
  '🫧': _Glyph(_wBlue, (p, w) {
    for (final (x, y, r) in const [(9.0, 14.0, 6.0), (17.6, 8.0, 3.8), (17.0, 18.4, 2.2)]) {
      _wash(p, _ov(x, y, r, r), w);
      p.circle(Offset(x, y), r);
      p.path(Path()
        ..moveTo(x - r * 0.55, y - r * 0.1)
        ..quadraticBezierTo(x - r * 0.5, y - r * 0.6, x, y - r * 0.6));
    }
  }),

  // -------------------------------------------------------------- marks
  '📍': _Glyph(_wRed, (p, w) {
    _ink(
        p,
        w,
        Path()
          ..moveTo(12, 21.6)
          ..quadraticBezierTo(4.6, 13.6, 5, 9)
          ..quadraticBezierTo(5.8, 2.6, 12, 2.6)
          ..quadraticBezierTo(18.2, 2.6, 19, 9)
          ..quadraticBezierTo(19.4, 13.6, 12, 21.6)
          ..close());
    p.circle(const Offset(12, 9.4), 2.5);
  }),
  '⚠': _Glyph(_wGold, (p, w) {
    _ink(p, w, _poly(const [Offset(12, 3), Offset(22, 20.4), Offset(2, 20.4)]));
    p.line(const [Offset(12, 9), Offset(12, 14.6)]);
    p.dot(const Offset(12, 17.4), 1);
  }),
  '✏': _Glyph(_wGold, (p, w) {
    _ink(p, w, _poly(const [Offset(3, 21), Offset(4.6, 15), Offset(16, 3.6), Offset(20.4, 8), Offset(9, 19.4)]));
    p.line(const [Offset(4.6, 15), Offset(9, 19.4)]);
    p.line(const [Offset(13.6, 6), Offset(18, 10.4)]);
  }),
  '✓': _Glyph(_wGreen, (p, w) => p.line(const [Offset(3.6, 12.6), Offset(9.4, 19), Offset(20.6, 4.4)])),
  '✖': _Glyph(_wGrey, (p, w) {
    p.line(const [Offset(5.4, 5), Offset(18.8, 19)]);
    p.line(const [Offset(18.6, 5), Offset(5, 19)]);
  }),
  '☆': _Glyph(_wGold, (p, w) => p.path(_starPath())),
  '☾': _Glyph(
      _wGold,
      (p, w) => p.path(Path()
        ..moveTo(14, 3.5)
        ..arcToPoint(const Offset(14, 20.5), radius: const Radius.circular(8.5), clockwise: false)
        ..arcToPoint(const Offset(14, 3.5), radius: const Radius.circular(10.5)))),
  '↪': _Glyph(_wBlue, (p, w) {
    p.path(Path()
      ..moveTo(20, 9.5)
      ..lineTo(9, 9.5)
      ..quadraticBezierTo(4, 9.5, 4, 14)
      ..quadraticBezierTo(4, 18.6, 9, 18.6)
      ..lineTo(13, 18.6));
    p.line(const [Offset(15.4, 4.8), Offset(20.4, 9.5), Offset(15.4, 14)]);
  }),
  '⬇': _Glyph(_wBlue, (p, w) {
    p.line(const [Offset(12, 3.6), Offset(12, 16)]);
    p.line(const [Offset(6.4, 11), Offset(12, 16.6), Offset(17.6, 11)]);
    p.line(const [Offset(4, 20.6), Offset(20, 20.6)]);
  }),
  '☐': _Glyph(_wGrey, (p, w) => p.path(_rr(4, 4, 20, 20, 1.4))),
};
