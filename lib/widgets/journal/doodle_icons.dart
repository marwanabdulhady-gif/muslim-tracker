import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';

/// Last-resort ink for a hand-drawn icon when neither the caller, the ambient
/// [IconTheme] nor the palette offers one. This is a *generic* pen colour for
/// any surface, deliberately not [NoteInk.onPaper] — an icon drawn on the page
/// and an icon written on a paper note are not the same thing, and borrowing
/// the note's ink for both is how the app ended up with eight different darks.
const _fallbackInk = Color(0xFF2B2B2B);

/// Hand-drawn icons: a drop-in for [Icon] that draws the app's icons in the
/// same pen as the journal (wobbly strokes, round ends, a little overshoot).
/// Unknown icons fall back to the regular [Icon].
class Doodle extends StatelessWidget {
  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  const Doodle(this.icon, {super.key, this.size, this.color, this.semanticLabel});

  @override
  Widget build(BuildContext context) {
    final theme = IconTheme.of(context);
    final s = size ?? theme.size ?? 24;
    final c = color ?? theme.color ?? _fallbackInk;
    final icon = this.icon;
    if (icon == null) return SizedBox.square(dimension: s);
    final draw = _glyphs[icon];
    if (draw == null) return Icon(icon, size: s, color: c, semanticLabel: semanticLabel);
    final rtl = Directionality.maybeOf(context) == TextDirection.rtl;
    final mirror = rtl && _mirrored.contains(icon);
    Widget paint = CustomPaint(size: Size.square(s), painter: _DoodlePainter(draw, c, icon.codePoint));
    if (mirror) paint = Transform.flip(flipX: true, child: paint);
    return Semantics(
      label: semanticLabel,
      excludeSemantics: semanticLabel == null,
      child: SizedBox.square(dimension: s, child: paint),
    );
  }
}

typedef _Draw = void Function(_Pen pen);

/// Draws in a 24×24 box, like Material icons.
class _Pen {
  final Canvas canvas;
  final Color color;
  final math.Random rnd;
  final double stroke;
  _Pen(this.canvas, this.color, this.rnd, this.stroke);

  Paint get _line => Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  Paint get _fill => Paint()..color = color;

  double _j([double a = 0.35]) => (rnd.nextDouble() - 0.5) * 2 * a;

  /// A slightly wobbly polyline through [pts].
  void line(List<Offset> pts, {bool close = false}) {
    final p = Path()..moveTo(pts.first.dx + _j(), pts.first.dy + _j());
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1], b = pts[i];
      final mid = Offset.lerp(a, b, 0.5)! + Offset(_j(0.45), _j(0.45));
      p.quadraticBezierTo(mid.dx, mid.dy, b.dx + _j(), b.dy + _j());
    }
    if (close) p.close();
    canvas.drawPath(p, _line);
  }

  /// A hand-drawn loop that overshoots a little.
  void circle(Offset c, double r, {bool fill = false, double from = -1.4, double sweep = 6.6}) {
    final p = Path();
    const steps = 28;
    for (var i = 0; i <= steps; i++) {
      final a = from + sweep * i / steps;
      final rr = r * (1 + 0.04 * math.sin(a * 3)) + _j(0.15);
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    if (fill) canvas.drawPath(p, _fill);
    canvas.drawPath(p, _line);
  }

  void path(Path p, {bool fill = false}) {
    if (fill) canvas.drawPath(p, _fill);
    canvas.drawPath(p, _line);
  }

  /// Pencil shading lines inside a shape (for "filled" icons).
  void hatch(Path clip, {double gap = 2.6}) {
    canvas.save();
    canvas.clipPath(clip);
    final p = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = stroke * 0.7
      ..strokeCap = StrokeCap.round;
    for (double x = -24; x < 48; x += gap) {
      canvas.drawLine(Offset(x, 26), Offset(x + 24, 2), p);
    }
    canvas.restore();
  }

  void dot(Offset c, double r) => canvas.drawCircle(c, r, _fill);
}

class _DoodlePainter extends CustomPainter {
  final _Draw draw;
  final Color color;
  final int seed;
  _DoodlePainter(this.draw, this.color, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    draw(_Pen(canvas, color, math.Random(seed), size.width < 18 ? 2.3 : 1.9));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DoodlePainter old) => old.color != color || old.draw != draw;
}

// ------------------------------------------------------------------ glyphs

Path _heartPath() => Path()
  ..moveTo(12, 20.5)
  ..cubicTo(5, 15.5, 2.5, 12, 3.6, 8.3)
  ..cubicTo(4.6, 4.8, 9.6, 4.2, 12, 7.8)
  ..cubicTo(14.4, 4.2, 19.4, 4.8, 20.4, 8.3)
  ..cubicTo(21.5, 12, 19, 15.5, 12, 20.5)
  ..close();

Path _dropPath() => Path()
  ..moveTo(12, 3)
  ..cubicTo(15.5, 8, 18.5, 11.5, 18.5, 15)
  ..cubicTo(18.5, 18.8, 15.5, 21, 12, 21)
  ..cubicTo(8.5, 21, 5.5, 18.8, 5.5, 15)
  ..cubicTo(5.5, 11.5, 8.5, 8, 12, 3)
  ..close();

Path _starPath() {
  final p = Path();
  for (var i = 0; i < 10; i++) {
    final a = -math.pi / 2 + i * math.pi / 5;
    final r = i.isEven ? 9.5 : 4.2;
    final pt = Offset(12 + math.cos(a) * r, 12.6 + math.sin(a) * r);
    i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
  }
  return p..close();
}

/// A leaf lying on its side — the shape of resting, drawn in one stroke.
Path _leafPath() => Path()
  ..moveTo(4, 15.5)
  ..cubicTo(4, 8.5, 9, 4.5, 18.5, 5)
  ..cubicTo(19, 14.5, 15, 19.5, 8, 19.5)
  ..cubicTo(6, 19.5, 4, 18, 4, 15.5)
  ..close();

Path _box(double l, double t, double r, double b) => Path()..addRRect(RRect.fromLTRBR(l, t, r, b, const Radius.circular(2)));

void _lockFill(_Pen p) {
  p.path(_box(4.5, 10.5, 19.5, 21), fill: true);
  p.path(Path()
    ..moveTo(8, 10.5)
    ..lineTo(8, 7.5)
    ..quadraticBezierTo(8, 3.2, 12, 3.2)
    ..quadraticBezierTo(16, 3.2, 16, 7.5)
    ..lineTo(16, 10.5));
}

void _chevron(_Pen p, bool left) =>
    left ? p.line(const [Offset(15, 5), Offset(8.5, 12), Offset(15, 19)]) : p.line(const [Offset(9, 5), Offset(15.5, 12), Offset(9, 19)]);

final Map<IconData, _Draw> _glyphs = {
  Icons.add_rounded: (p) {
    p.line(const [Offset(12, 4.5), Offset(12, 19.5)]);
    p.line(const [Offset(4.5, 12), Offset(19.5, 12)]);
  },
  Icons.remove_rounded: (p) => p.line(const [Offset(4.5, 12.3), Offset(19.5, 11.7)]),
  Icons.search: (p) {
    p.circle(const Offset(10.5, 10.5), 6.5);
    p.line(const [Offset(15.5, 15.5), Offset(20.5, 20.5)]);
  },
  Icons.close_rounded: (p) {
    p.line(const [Offset(6, 6), Offset(18, 18)]);
    p.line(const [Offset(18, 6), Offset(6, 18)]);
  },
  Icons.chevron_left_rounded: (p) => _chevron(p, true),
  Icons.chevron_right_rounded: (p) => _chevron(p, false),
  Icons.expand_more_rounded: (p) => p.line(const [Offset(5, 9), Offset(12, 15.5), Offset(19, 9)]),
  Icons.send_rounded: (p) {
    p.line(const [Offset(3.5, 4.5), Offset(20.5, 12), Offset(3.5, 19.5), Offset(6.5, 12)], close: true);
    p.line(const [Offset(6.5, 12), Offset(13, 12)]);
  },
  Icons.print_outlined: (p) {
    p.line(const [Offset(7, 9), Offset(7, 3.5), Offset(17, 3.5), Offset(17, 9)]);
    p.path(_box(3, 9, 21, 17));
    p.line(const [Offset(7, 14), Offset(7, 20.5), Offset(17, 20.5), Offset(17, 14)], close: true);
    p.dot(const Offset(18, 11.5), 0.9);
  },
  Icons.print_rounded: (p) {
    p.line(const [Offset(7, 9), Offset(7, 3.5), Offset(17, 3.5), Offset(17, 9)]);
    final body = _box(3, 9, 21, 17);
    p.hatch(body);
    p.path(body);
    p.line(const [Offset(7, 14), Offset(7, 20.5), Offset(17, 20.5), Offset(17, 14)], close: true);
  },
  Icons.schedule_rounded: (p) {
    p.circle(const Offset(12, 12), 8.5);
    p.line(const [Offset(12, 7), Offset(12, 12), Offset(15.5, 14)]);
  },
  Icons.copy_rounded: (p) {
    p.path(_box(8, 8, 20, 20.5));
    p.line(const [Offset(5, 16), Offset(4, 16), Offset(4, 4), Offset(16, 4), Offset(16, 5)]);
  },
  Icons.refresh_rounded: (p) {
    p.circle(const Offset(12, 12), 7.5, from: -1.2, sweep: 5.2);
    p.line(const [Offset(18.5, 3.5), Offset(18.8, 8.2), Offset(14.2, 8)]);
  },
  Icons.grid_view_rounded: (p) {
    for (final o in const [Offset(4, 4), Offset(13.5, 4), Offset(4, 13.5), Offset(13.5, 13.5)]) {
      p.path(_box(o.dx, o.dy, o.dx + 6.5, o.dy + 6.5));
    }
  },
  Icons.view_agenda_outlined: (p) {
    p.path(_box(3.5, 4, 20.5, 11));
    p.path(_box(3.5, 13.5, 20.5, 20.5));
  },
  Icons.water_drop_outlined: (p) => p.path(_dropPath()),
  Icons.water_drop: (p) {
    p.hatch(_dropPath(), gap: 2.2);
    p.path(_dropPath());
  },
  Icons.favorite_border: (p) => p.path(_heartPath()),
  Icons.favorite: (p) => p.path(_heartPath(), fill: true),
  Icons.favorite_rounded: (p) => p.path(_heartPath(), fill: true),
  Icons.star_outline_rounded: (p) => p.path(_starPath()),
  Icons.star_rounded: (p) => p.path(_starPath(), fill: true),
  Icons.delete_outline_rounded: (p) {
    p.line(const [Offset(4, 6.5), Offset(20, 6.5)]);
    p.line(const [Offset(9.5, 6.5), Offset(10, 3.8), Offset(14, 3.8), Offset(14.5, 6.5)]);
    p.line(const [Offset(6, 6.5), Offset(7.3, 20.5), Offset(16.7, 20.5), Offset(18, 6.5)]);
    p.line(const [Offset(10.2, 10), Offset(10.5, 17)]);
    p.line(const [Offset(13.8, 10), Offset(13.5, 17)]);
  },
  Icons.delete_sweep_outlined: (p) {
    p.line(const [Offset(3, 7), Offset(13, 7)]);
    p.line(const [Offset(4.5, 7), Offset(5.5, 19.5), Offset(11.5, 19.5), Offset(12.5, 7)]);
    p.line(const [Offset(15, 9), Offset(21, 9)]);
    p.line(const [Offset(15, 13), Offset(20, 13)]);
    p.line(const [Offset(15, 17), Offset(19, 17)]);
  },
  Icons.edit_note_rounded: (p) {
    p.line(const [Offset(3.5, 6), Offset(13, 6)]);
    p.line(const [Offset(3.5, 10.5), Offset(13, 10.5)]);
    p.line(const [Offset(3.5, 15), Offset(9, 15)]);
    p.line(const [Offset(12, 20), Offset(12.6, 17), Offset(19.5, 10), Offset(21.5, 12), Offset(14.6, 19), Offset(12, 20)]);
  },
  Icons.edit_calendar_rounded: (p) {
    p.path(_box(3.5, 5, 18, 20));
    p.line(const [Offset(3.5, 9.5), Offset(18, 9.5)]);
    p.line(const [Offset(7.5, 3), Offset(7.5, 6.5)]);
    p.line(const [Offset(14, 3), Offset(14, 6.5)]);
    p.line(const [Offset(13, 21), Offset(13.5, 18.5), Offset(19.5, 12.5), Offset(21.5, 14.5), Offset(15.5, 20.5), Offset(13, 21)]);
  },
  Icons.undo_rounded: (p) {
    p.line(const [Offset(8, 5), Offset(4, 9.5), Offset(8.5, 13.5)]);
    p.path(Path()
      ..moveTo(4.5, 9.5)
      ..lineTo(14, 9.5)
      ..quadraticBezierTo(20.5, 9.5, 20.5, 15)
      ..quadraticBezierTo(20.5, 19.5, 15, 19.5)
      ..lineTo(9, 19.5));
  },
  Icons.redo_rounded: (p) {
    p.line(const [Offset(16, 5), Offset(20, 9.5), Offset(15.5, 13.5)]);
    p.path(Path()
      ..moveTo(19.5, 9.5)
      ..lineTo(10, 9.5)
      ..quadraticBezierTo(3.5, 9.5, 3.5, 15)
      ..quadraticBezierTo(3.5, 19.5, 9, 19.5)
      ..lineTo(15, 19.5));
  },
  Icons.visibility_outlined: (p) {
    p.path(Path()
      ..moveTo(2.5, 12)
      ..quadraticBezierTo(12, 2.5, 21.5, 12)
      ..quadraticBezierTo(12, 21.5, 2.5, 12));
    p.circle(const Offset(12, 12), 3.2);
  },
  Icons.visibility_off_outlined: (p) {
    p.path(Path()
      ..moveTo(2.5, 12)
      ..quadraticBezierTo(12, 2.5, 21.5, 12)
      ..quadraticBezierTo(12, 21.5, 2.5, 12));
    p.line(const [Offset(4, 20), Offset(20, 4)]);
  },
  Icons.more_vert_rounded: (p) {
    p.dot(const Offset(12, 5.5), 1.8);
    p.dot(const Offset(12, 12), 1.8);
    p.dot(const Offset(12, 18.5), 1.8);
  },
  Icons.menu_book_rounded: (p) {
    p.line(const [Offset(12, 6.5), Offset(12, 20)]);
    p.line(const [Offset(12, 6.5), Offset(7, 5), Offset(2.5, 6), Offset(2.5, 19), Offset(7, 18), Offset(12, 20)]);
    p.line(const [Offset(12, 6.5), Offset(17, 5), Offset(21.5, 6), Offset(21.5, 19), Offset(17, 18), Offset(12, 20)]);
  },
  Icons.bookmark_border_rounded: (p) => p.line(const [Offset(6, 3.5), Offset(18, 3.5), Offset(18, 21), Offset(12, 16.5), Offset(6, 21)], close: true),
  Icons.swap_horiz_rounded: (p) {
    p.line(const [Offset(4, 8), Offset(19, 8)]);
    p.line(const [Offset(15.5, 4.5), Offset(19.5, 8), Offset(15.5, 11.5)]);
    p.line(const [Offset(20, 16), Offset(5, 16)]);
    p.line(const [Offset(8.5, 12.5), Offset(4.5, 16), Offset(8.5, 19.5)]);
  },
  Icons.vpn_key_rounded: (p) {
    p.circle(const Offset(7, 12), 4);
    p.line(const [Offset(11, 12), Offset(21, 12)]);
    p.line(const [Offset(17, 12), Offset(17, 15.5)]);
    p.line(const [Offset(20, 12), Offset(20, 14.5)]);
  },
  // ---------------------------------------------------------------------
  // Seven icons the app was already drawing in plain Material style.
  //
  // `Doodle` falls back to a regular `Icon` when it has no hand-drawn glyph
  // for something, and it does so silently — no warning, no failing test, no
  // visible seam in the code. So the app asked for twenty-six different icons
  // and got twenty-two in the journal's own wobbly pen and four in crisp
  // geometric Material, sitting next to each other on the same screen. Two of
  // those four were the *same icon* as one that already had a glyph, asked for
  // under a different Material name: `Icons.close` instead of
  // `Icons.close_rounded`, `Icons.delete_outline` instead of
  // `Icons.delete_outline_rounded`. Two close buttons in one app, drawn by two
  // different hands, for no reason anybody chose.
  //
  // Drawn here in the same pen as the rest. ----------------------------------

  /// A map pin — the marker on the city picker.
  Icons.place: (p) {
    p.circle(const Offset(12, 9.5), 5);
    p.line(const [Offset(7.6, 12.6), Offset(12, 21), Offset(16.4, 12.6)]);
    p.dot(const Offset(12, 9.5), 1.7);
  },

  /// "Use my location" — a sight with a dot in the middle.
  Icons.my_location: (p) {
    p.circle(const Offset(12, 12), 6.5);
    p.dot(const Offset(12, 12), 1.9);
    p.line(const [Offset(12, 2.2), Offset(12, 5.2)]);
    p.line(const [Offset(12, 18.8), Offset(12, 21.8)]);
    p.line(const [Offset(2.2, 12), Offset(5.2, 12)]);
    p.line(const [Offset(18.8, 12), Offset(21.8, 12)]);
  },

  /// A padlock — "this stays on your phone".
  Icons.lock_outline_rounded: (p) {
    p.path(_box(4.5, 10.5, 19.5, 21));
    p.path(Path()
      ..moveTo(8, 10.5)
      ..lineTo(8, 7.5)
      ..quadraticBezierTo(8, 3.2, 12, 3.2)
      ..quadraticBezierTo(16, 3.2, 16, 7.5)
      ..lineTo(16, 10.5));
    p.dot(const Offset(12, 14.5), 1.4);
    p.line(const [Offset(12, 15.5), Offset(12, 18)]);
  },
  Icons.lock_outline: (p) => _lockFill(p),

  /// «خدي راحتك» — a leaf at rest, for the excuse button on the home screen.
  ///
  /// Drawn rather than borrowed. `Icons.spa_outlined` had no glyph here and
  /// would have fallen back to a crisp Material line next to pen-drawn ones —
  /// which is precisely the defect the icon audit already had to fix once.
  Icons.spa_outlined: (p) {
    p.path(_leafPath());
    p.line(const [Offset(12, 19), Offset(12, 12.5)]);
  },

  /// A switch, drawn by hand — on and off.
  ///
  /// Added because `Doodle` had no glyph for either of these and would have
  /// fallen back to a crisp Material switch, silently, next to pen-drawn lines.
  /// That exact thing is what the icon audit already had to fix once.
  Icons.toggle_off_rounded: (p) {
    p.path(_box(2.5, 7, 15.5, 17));
    p.circle(const Offset(7.6, 12), 3.1);
  },
  Icons.toggle_on_rounded: (p) {
    p.path(_box(2.5, 7, 21.5, 17));
    p.circle(const Offset(16.4, 12), 3.1, fill: true);
  },

  /// One choice out of a small set — the Asr school, in Settings.
  ///
  /// Drawn by hand for the same reason every other icon in this app is: a
  /// crisp Material radio button sitting beside a wobbly pen-drawn line is two
  /// different hands on the same screen.
  Icons.radio_button_unchecked: (p) => p.circle(const Offset(12, 12), 7.4),
  Icons.radio_button_checked: (p) {
    p.circle(const Offset(12, 12), 7.4);
    p.circle(const Offset(12, 12), 3.4, fill: true);
  },

  /// Sliders — "tune this".
  Icons.tune: (p) {
    p.line(const [Offset(3.5, 7), Offset(20.5, 7)]);
    p.circle(const Offset(9, 7), 2.4, fill: true);
    p.line(const [Offset(3.5, 12.5), Offset(20.5, 12.5)]);
    p.circle(const Offset(15.5, 12.5), 2.4, fill: true);
    p.line(const [Offset(3.5, 18), Offset(20.5, 18)]);
    p.circle(const Offset(7.5, 18), 2.4, fill: true);
  },

  /// Plus and minus inside a circle, for the steppers in settings.
  Icons.add_circle_outline: (p) {
    p.circle(const Offset(12, 12), 8.5);
    p.line(const [Offset(12, 7.8), Offset(12, 16.2)]);
    p.line(const [Offset(7.8, 12), Offset(16.2, 12)]);
  },
  Icons.remove_circle_outline: (p) {
    p.circle(const Offset(12, 12), 8.5);
    p.line(const [Offset(7.8, 12.2), Offset(16.2, 11.8)]);
  },

  /// A plain small dot, used as a bullet.
  Icons.circle: (p) => p.dot(const Offset(12, 12), 6.5),

  Icons.add_home_rounded: (p) {
    p.line(const [Offset(3, 11), Offset(12, 3.5), Offset(21, 11)]);
    p.line(const [Offset(5.5, 9), Offset(5.5, 20.5), Offset(18.5, 20.5), Offset(18.5, 9)]);
    p.line(const [Offset(12, 11), Offset(12, 18)]);
    p.line(const [Offset(8.5, 14.5), Offset(15.5, 14.5)]);
  },
};

/// Icons that point "forward" and flip in right-to-left layouts.
final _mirrored = {Icons.send_rounded, Icons.undo_rounded, Icons.redo_rounded};

/// For tests: every icon this set draws by hand.
Iterable<IconData> get doodledIcons => _glyphs.keys;

// ======================================================================
// Emoji drawn by hand: pen outline + a light marker wash, so the journal
// never shows a phone emoji where it means an icon.
// ======================================================================

/// Draws [emoji] in the journal's pen when we have a drawing for it,
/// otherwise shows the emoji as text.
class EmojiGlyph extends StatelessWidget {
  final String emoji;
  final double size;
  final Color? color;
  const EmojiGlyph(this.emoji, {super.key, this.size = 24, this.color});

  static String _key(String e) {
    final k = e.replaceAll('\uFE0F', '').trim();
    return _emojiAliases[k] ?? k;
  }
  static bool has(String emoji) => _emojiGlyphs.containsKey(_key(emoji));

  @override
  Widget build(BuildContext context) {
    final g = _emojiGlyphs[_key(emoji)];
    if (g == null) return Text(emoji, style: TextStyle(fontSize: size * 0.92, height: 1));
    final ink = color ?? Theme.of(context).extension<AppPalette>()?.ink ?? DefaultTextStyle.of(context).style.color ?? _fallbackInk;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GlyphPainter(g, ink, emoji.hashCode)),
    );
  }
}

class _Glyph {
  final Color wash; // marker colour inside the shapes
  final void Function(_Pen pen, Paint wash) draw;
  const _Glyph(this.wash, this.draw);
}

class _GlyphPainter extends CustomPainter {
  final _Glyph g;
  final Color ink;
  final int seed;
  _GlyphPainter(this.g, this.ink, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    final pen = _Pen(canvas, ink.withValues(alpha: 0.9), math.Random(seed), size.width < 20 ? 1.9 : 1.5);
    g.draw(pen, Paint()..color = g.wash.withValues(alpha: 0.42));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlyphPainter o) => o.ink != ink || o.g != g;
}

// washes
const _wBlue = Color(0xFF7FB7D8), _wGreen = Color(0xFF8DBF9A), _wGold = Color(0xFFF0C65A), _wOrange = Color(0xFFF2A35E),
    _wPink = Color(0xFFF1A3B5), _wPurple = Color(0xFFB7A6E8), _wSand = Color(0xFFE8D2A8), _wTeal = Color(0xFF7CC4B5), _wGrey = Color(0xFFC9C4BA);

void _wash(_Pen p, Path path, Paint w) {
  // slightly offset, like a marker that missed the line
  p.canvas.save();
  p.canvas.translate(0.6, 0.7);
  p.canvas.drawPath(path, w);
  p.canvas.restore();
}

Path _rr(double l, double t, double r, double b, [double rad = 2]) => Path()..addRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(rad)));
Path _ov(double cx, double cy, double rx, double ry) => Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2));

void _face(_Pen p, Paint w, {required double mouth, bool sleepy = false, bool tear = false, bool flat = false}) {
  final head = _ov(12, 12.5, 9, 9);
  _wash(p, head, w);
  p.circle(const Offset(12, 12.5), 9);
  if (sleepy) {
    p.line(const [Offset(7.5, 10.5), Offset(10, 11)]);
    p.line(const [Offset(14, 11), Offset(16.5, 10.5)]);
  } else {
    p.dot(const Offset(9, 10.5), 1.1);
    p.dot(const Offset(15, 10.5), 1.1);
  }
  if (flat) {
    p.line(const [Offset(8.8, 16.2), Offset(15.2, 16.2)]);
  } else {
    p.path(Path()
      ..moveTo(8.2, 15.2)
      ..quadraticBezierTo(12, 15.2 + mouth, 15.8, 15.2));
  }
  if (tear) p.path(_ov(16.5, 14, 0.9, 1.4), fill: true);
}

Path _heart([double s = 1, Offset o = Offset.zero]) {
  Offset q(double x, double y) => Offset(o.dx + x * s, o.dy + y * s);
  final a = q(12, 20), b = q(3.6, 8.3), c = q(12, 7.8), d = q(20.4, 8.3);
  return Path()
    ..moveTo(a.dx, a.dy)
    ..cubicTo(q(5, 15.5).dx, q(5, 15.5).dy, q(2.5, 12).dx, q(2.5, 12).dy, b.dx, b.dy)
    ..cubicTo(q(4.6, 4.8).dx, q(4.6, 4.8).dy, q(9.6, 4.2).dx, q(9.6, 4.2).dy, c.dx, c.dy)
    ..cubicTo(q(14.4, 4.2).dx, q(14.4, 4.2).dy, q(19.4, 4.8).dx, q(19.4, 4.8).dy, d.dx, d.dy)
    ..cubicTo(q(21.5, 12).dx, q(21.5, 12).dy, q(19, 15.5).dx, q(19, 15.5).dy, a.dx, a.dy)
    ..close();
}

void _stickFigure(_Pen p, Paint w, List<Offset> limbs, {Offset head = const Offset(13, 5)}) {
  p.canvas.drawCircle(head, 2.6, w);
  p.circle(head, 2.4);
  for (var i = 0; i + 1 < limbs.length; i += 2) {
    p.line([limbs[i], limbs[i + 1]]);
  }
}

final Map<String, _Glyph> _emojiGlyphs = {
  '🕌': _Glyph(_wTeal, (p, w) {
    final dome = Path()
      ..moveTo(6, 13)
      ..quadraticBezierTo(6, 6.5, 12, 5)
      ..quadraticBezierTo(18, 6.5, 18, 13)
      ..close();
    _wash(p, dome, w);
    p.path(dome);
    p.line(const [Offset(12, 5), Offset(12, 2.8)]);
    p.path(_rr(5, 13, 19, 21, 0.5));
    p.path(Path()
      ..moveTo(10, 21)
      ..lineTo(10, 17)
      ..quadraticBezierTo(12, 14.5, 14, 17)
      ..lineTo(14, 21));
    p.line(const [Offset(21.5, 21), Offset(21.5, 8)]);
    p.line(const [Offset(20.5, 8), Offset(21.5, 6), Offset(22.5, 8)]);
  }),
  '📖': _Glyph(_wGreen, (p, w) {
    final l = Path()..moveTo(12, 7)..lineTo(3, 5.5)..lineTo(3, 18.5)..lineTo(12, 20)..close();
    final r = Path()..moveTo(12, 7)..lineTo(21, 5.5)..lineTo(21, 18.5)..lineTo(12, 20)..close();
    _wash(p, l, w);
    _wash(p, r, w);
    p.path(l);
    p.path(r);
    p.line(const [Offset(5.5, 10), Offset(10, 10.8)]);
    p.line(const [Offset(5.5, 13), Offset(10, 13.8)]);
    p.line(const [Offset(14, 10.8), Offset(18.5, 10)]);
  }),
  '📗': _Glyph(_wGreen, (p, w) {
    final b = _rr(5, 3, 19, 21);
    _wash(p, b, w);
    p.path(b);
    p.line(const [Offset(8, 3), Offset(8, 21)]);
    p.line(const [Offset(11, 8), Offset(16, 8)]);
  }),
  '📚': _Glyph(_wOrange, (p, w) {
    for (final (i, y) in [(0, 16.0), (1, 11.0), (2, 6.0)].map((e) => e)) {
      final b = _rr(4 + i * 1.0, y, 20 - i * 0.5, y + 4.5, 1);
      _wash(p, b, w);
      p.path(b);
    }
    p.line(const [Offset(7, 18.2), Offset(12, 18.2)]);
  }),
  '🌅': _Glyph(_wGold, (p, w) {
    final sun = Path()..addArc(Rect.fromCircle(center: const Offset(12, 16), radius: 5.5), math.pi, math.pi);
    _wash(p, sun, w);
    p.path(sun);
    p.line(const [Offset(2.5, 16.5), Offset(21.5, 16.5)]);
    p.line(const [Offset(6, 19.5), Offset(18, 19.5)]);
    for (final a in [-2.6, -2.0, -1.57, -1.1, -0.55]) {
      p.line([Offset(12 + math.cos(a) * 7.5, 16 + math.sin(a) * 7.5), Offset(12 + math.cos(a) * 9.8, 16 + math.sin(a) * 9.8)]);
    }
  }),
  '🌙': _Glyph(_wGold, (p, w) {
    final m = Path()
      ..moveTo(14, 3.5)
      ..arcToPoint(const Offset(14, 20.5), radius: const Radius.circular(8.5), clockwise: false)
      ..arcToPoint(const Offset(14, 3.5), radius: const Radius.circular(10.5));
    _wash(p, m, w);
    p.path(m);
  }),
  '☀': _Glyph(_wGold, (p, w) {
    _wash(p, _ov(12, 12, 4.8, 4.8), w);
    p.circle(const Offset(12, 12), 4.8);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      p.line([Offset(12 + math.cos(a) * 7.3, 12 + math.sin(a) * 7.3), Offset(12 + math.cos(a) * 10, 12 + math.sin(a) * 10)]);
    }
  }),
  '🌤': _Glyph(_wGold, (p, w) {
    _wash(p, _ov(9, 9, 4.5, 4.5), w);
    p.circle(const Offset(9, 9), 4.5);
    final cloud = Path()
      ..moveTo(9, 19.5)
      ..quadraticBezierTo(5.5, 19.5, 6.5, 16.2)
      ..quadraticBezierTo(8, 12.8, 11.5, 14)
      ..quadraticBezierTo(14, 10.5, 17.5, 13)
      ..quadraticBezierTo(21.5, 13.5, 20.5, 17)
      ..quadraticBezierTo(20, 19.5, 17, 19.5)
      ..close();
    p.canvas.drawPath(cloud, Paint()..color = const Color(0xFFFFFFFF));
    p.path(cloud);
  }),
  '🎯': _Glyph(_wPink, (p, w) {
    _wash(p, _ov(12, 12, 9, 9), w);
    p.circle(const Offset(12, 12), 9);
    p.circle(const Offset(12, 12), 5.5);
    p.dot(const Offset(12, 12), 1.8);
    p.line(const [Offset(12, 12), Offset(20, 4)]);
    p.line(const [Offset(17.5, 3.5), Offset(20, 4), Offset(20.5, 6.5)]);
  }),
  '🏡': _Glyph(_wOrange, (p, w) {
    final h = Path()..moveTo(4, 11)..lineTo(12, 4)..lineTo(20, 11)..lineTo(20, 20.5)..lineTo(4, 20.5)..close();
    _wash(p, h, w);
    p.path(h);
    p.path(_rr(10, 14, 14, 20.5, 0.5));
  }),
  '🤝': _Glyph(_wSand, (p, w) {
    final a = Path()..moveTo(2, 9)..lineTo(7, 8)..lineTo(12, 11)..lineTo(16, 14.5)..quadraticBezierTo(16.5, 16.5, 14.5, 16)..lineTo(10, 13);
    final b = Path()..moveTo(22, 9)..lineTo(17, 8)..lineTo(11.5, 9.5)..lineTo(9.5, 12)..quadraticBezierTo(11, 13, 13, 11.5);
    p.path(a);
    p.path(b);
    p.line(const [Offset(4, 13), Offset(8.5, 17.5), Offset(10.5, 18)]);
    p.line(const [Offset(20, 13), Offset(16, 16.5)]);
  }),
  '💧': _Glyph(_wBlue, (p, w) {
    _wash(p, _dropPath(), w);
    p.path(_dropPath());
    p.path(Path()
      ..moveTo(9, 15)
      ..quadraticBezierTo(9, 17.6, 11.4, 18.2));
  }),
  '🔥': _Glyph(_wOrange, (p, w) {
    final f = Path()
      ..moveTo(12, 21)
      ..quadraticBezierTo(4.5, 20, 6, 13)
      ..quadraticBezierTo(7.5, 9, 9.5, 11)
      ..quadraticBezierTo(9.5, 6, 13, 3)
      ..quadraticBezierTo(13.5, 8, 16.5, 10)
      ..quadraticBezierTo(20, 13, 18, 17.5)
      ..quadraticBezierTo(16, 21, 12, 21)
      ..close();
    _wash(p, f, w);
    p.path(f);
    p.path(Path()
      ..moveTo(12, 20)
      ..quadraticBezierTo(9.5, 18.5, 11, 15)
      ..quadraticBezierTo(13.5, 16, 14, 18.5));
  }),
  '⭐': _Glyph(_wGold, (p, w) {
    _wash(p, _starPath(), w);
    p.path(_starPath());
  }),
  '🌟': _Glyph(_wGold, (p, w) {
    _wash(p, _starPath(), w);
    p.path(_starPath());
    p.line(const [Offset(2.5, 5), Offset(4.5, 6)]);
    p.line(const [Offset(21.5, 5), Offset(19.5, 6)]);
  }),
  '✨': _Glyph(_wGold, (p, w) {
    Path spark(double cx, double cy, double r) => Path()
      ..moveTo(cx, cy - r)
      ..quadraticBezierTo(cx, cy, cx + r, cy)
      ..quadraticBezierTo(cx, cy, cx, cy + r)
      ..quadraticBezierTo(cx, cy, cx - r, cy)
      ..quadraticBezierTo(cx, cy, cx, cy - r)
      ..close();
    for (final s in [spark(10, 13, 7.5), spark(19, 5.5, 3.2), spark(19.5, 18.5, 2.5)]) {
      _wash(p, s, w);
      p.path(s);
    }
  }),
  '📅': _Glyph(_wPink, (p, w) {
    final b = _rr(3.5, 5, 20.5, 20.5);
    _wash(p, _rr(3.5, 5, 20.5, 9.5, 1), w);
    p.path(b);
    p.line(const [Offset(3.5, 9.5), Offset(20.5, 9.5)]);
    p.line(const [Offset(8, 3), Offset(8, 7)]);
    p.line(const [Offset(16, 3), Offset(16, 7)]);
    for (final o in const [Offset(7.5, 13), Offset(12, 13), Offset(16.5, 13), Offset(7.5, 17), Offset(12, 17)]) {
      p.dot(o, 0.9);
    }
  }),
  '📄': _Glyph(_wSand, (p, w) {
    final pg = Path()..moveTo(5.5, 3)..lineTo(14.5, 3)..lineTo(18.5, 7)..lineTo(18.5, 21)..lineTo(5.5, 21)..close();
    _wash(p, pg, w);
    p.path(pg);
    p.line(const [Offset(14.5, 3), Offset(14.5, 7), Offset(18.5, 7)]);
    p.line(const [Offset(8, 11), Offset(16, 11)]);
    p.line(const [Offset(8, 14.5), Offset(16, 14.5)]);
    p.line(const [Offset(8, 18), Offset(13, 18)]);
  }),
  '📝': _Glyph(_wSand, (p, w) {
    final pg = _rr(4, 3.5, 16.5, 20.5);
    _wash(p, pg, w);
    p.path(pg);
    p.line(const [Offset(6.5, 8), Offset(13.5, 8)]);
    p.line(const [Offset(6.5, 11.5), Offset(11, 11.5)]);
    p.line(const [Offset(11.5, 20), Offset(12, 17), Offset(19.5, 9.5), Offset(21.5, 11.5), Offset(14, 19), Offset(11.5, 20)]);
  }),
  '📔': _Glyph(_wTeal, (p, w) {
    final b = _rr(5, 3, 19.5, 21);
    _wash(p, b, w);
    p.path(b);
    p.line(const [Offset(8.5, 3), Offset(8.5, 21)]);
    p.path(_rr(11, 7, 17, 11, 0.5));
    p.line(const [Offset(3.5, 7), Offset(5, 7)]);
    p.line(const [Offset(3.5, 12), Offset(5, 12)]);
    p.line(const [Offset(3.5, 17), Offset(5, 17)]);
  }),
  '📊': _Glyph(_wBlue, (p, w) {
    for (final (x, top) in const [(5.0, 13.0), (10.5, 7.0), (16.0, 10.0)]) {
      final bar = _rr(x, top, x + 3.8, 19.5, 0.8);
      _wash(p, bar, w);
      p.path(bar);
    }
    p.line(const [Offset(3, 19.5), Offset(21.5, 19.5)]);
  }),
  '📈': _Glyph(_wGreen, (p, w) {
    p.line(const [Offset(3.5, 3.5), Offset(3.5, 20), Offset(21, 20)]);
    p.line(const [Offset(6, 16), Offset(10, 11.5), Offset(13.5, 14), Offset(19.5, 6.5)]);
    p.line(const [Offset(16.5, 6.2), Offset(19.5, 6.5), Offset(19.6, 9.5)]);
  }),
  '⚙': _Glyph(_wGrey, (p, w) {
    _wash(p, _ov(12, 12, 6.5, 6.5), w);
    p.circle(const Offset(12, 12), 6.3);
    p.circle(const Offset(12, 12), 2.4);
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      p.line([Offset(12 + math.cos(a) * 6.3, 12 + math.sin(a) * 6.3), Offset(12 + math.cos(a) * 9.2, 12 + math.sin(a) * 9.2)]);
    }
  }),
  '🖋': _Glyph(_wPurple, (p, w) {
    final nib = Path()..moveTo(4, 20)..lineTo(6, 14)..lineTo(15.5, 4.5)..lineTo(19.5, 8.5)..lineTo(10, 18)..close();
    _wash(p, nib, w);
    p.path(nib);
    p.line(const [Offset(4, 20), Offset(8, 16)]);
    p.line(const [Offset(13.5, 6.5), Offset(17.5, 10.5)]);
  }),
  '✍': _Glyph(_wPurple, (p, w) {
    final nib = Path()..moveTo(4, 20)..lineTo(6, 14)..lineTo(15.5, 4.5)..lineTo(19.5, 8.5)..lineTo(10, 18)..close();
    _wash(p, nib, w);
    p.path(nib);
    p.line(const [Offset(13, 21), Offset(20.5, 21)]);
  }),
  '🔔': _Glyph(_wGold, (p, w) {
    final b = Path()
      ..moveTo(5, 17.5)
      ..quadraticBezierTo(7, 15.5, 7, 11)
      ..quadraticBezierTo(7, 5, 12, 5)
      ..quadraticBezierTo(17, 5, 17, 11)
      ..quadraticBezierTo(17, 15.5, 19, 17.5)
      ..close();
    _wash(p, b, w);
    p.path(b);
    p.circle(const Offset(12, 19.6), 1.8);
    p.line(const [Offset(12, 5), Offset(12, 3)]);
  }),
  '📞': _Glyph(_wGreen, (p, w) {
    final ph = Path()
      ..moveTo(6, 3.5)
      ..lineTo(9.5, 3.5)
      ..lineTo(10.5, 8)
      ..lineTo(8.3, 9.6)
      ..quadraticBezierTo(10, 14, 14.4, 15.7)
      ..lineTo(16, 13.5)
      ..lineTo(20.5, 14.5)
      ..lineTo(20.5, 18)
      ..quadraticBezierTo(20, 20.5, 17, 20.5)
      ..quadraticBezierTo(4, 19, 3.5, 6.5)
      ..quadraticBezierTo(3.5, 3.8, 6, 3.5)
      ..close();
    _wash(p, ph, w);
    p.path(ph);
  }),
  '🤍': _Glyph(_wPink, (p, w) {
    _wash(p, _heart(), w);
    p.path(_heart());
  }),
  '❤': _Glyph(_wPink, (p, w) {
    p.canvas.drawPath(_heart(), Paint()..color = const Color(0xFFE47A8F).withValues(alpha: 0.75));
    p.path(_heart());
  }),
  '💞': _Glyph(_wPink, (p, w) {
    final a = _heart(0.62, const Offset(0.5, 1)), b = _heart(0.55, const Offset(9.5, 8.5));
    _wash(p, a, w);
    _wash(p, b, w);
    p.path(a);
    p.path(b);
  }),
  '💌': _Glyph(_wPink, (p, w) {
    final env = _rr(3, 6, 21, 19);
    _wash(p, env, w);
    p.path(env);
    p.line(const [Offset(3, 6.5), Offset(12, 13), Offset(21, 6.5)]);
    p.path(_heart(0.32, const Offset(8.2, 10.5)), fill: true);
  }),
  '👀': _Glyph(_wGrey, (p, w) {
    for (final cx in [7.5, 16.5]) {
      final e = _ov(cx, 12, 4, 5.5);
      p.canvas.drawPath(e, Paint()..color = const Color(0xFFFFFFFF));
      p.path(e);
      p.dot(Offset(cx - 1, 13), 1.8);
    }
  }),
  '🖨': _Glyph(_wGrey, (p, w) {
    final body = _rr(3, 9, 21, 17);
    _wash(p, body, w);
    p.line(const [Offset(7, 9), Offset(7, 3.5), Offset(17, 3.5), Offset(17, 9)]);
    p.path(body);
    p.line(const [Offset(7, 14), Offset(7, 20.5), Offset(17, 20.5), Offset(17, 14)], close: true);
  }),
  '🔗': _Glyph(_wGrey, (p, w) {
    p.path(_rr(3, 9, 13, 15, 3));
    p.path(_rr(11, 9, 21, 15, 3));
  }),
  '✅': _Glyph(_wGreen, (p, w) {
    final b = _rr(4, 4, 20, 20);
    _wash(p, b, w);
    p.path(b);
    p.line(const [Offset(7.5, 12.5), Offset(10.8, 16), Offset(17, 7.5)]);
  }),
  '🤲': _Glyph(_wSand, (p, w) {
    final l = Path()..moveTo(11.5, 20)..quadraticBezierTo(4, 19, 3.5, 11)..lineTo(3.5, 6)..quadraticBezierTo(5, 5, 6, 6.5)..lineTo(7, 11)..quadraticBezierTo(9, 13, 11.5, 13.5)..close();
    final r = Path()..moveTo(12.5, 20)..quadraticBezierTo(20, 19, 20.5, 11)..lineTo(20.5, 6)..quadraticBezierTo(19, 5, 18, 6.5)..lineTo(17, 11)..quadraticBezierTo(15, 13, 12.5, 13.5)..close();
    _wash(p, l, w);
    _wash(p, r, w);
    p.path(l);
    p.path(r);
  }),
  '⏱': _Glyph(_wBlue, (p, w) {
    _wash(p, _ov(12, 13.5, 7.5, 7.5), w);
    p.circle(const Offset(12, 13.5), 7.5);
    p.line(const [Offset(12, 13.5), Offset(12, 9)]);
    p.line(const [Offset(10, 3.5), Offset(14, 3.5)]);
    p.line(const [Offset(12, 3.5), Offset(12, 6)]);
  }),
  '💡': _Glyph(_wGold, (p, w) {
    final bulb = Path()
      ..moveTo(9, 16)
      ..quadraticBezierTo(5, 12.5, 6.5, 8)
      ..quadraticBezierTo(8.5, 3.5, 12, 3.5)
      ..quadraticBezierTo(15.5, 3.5, 17.5, 8)
      ..quadraticBezierTo(19, 12.5, 15, 16)
      ..close();
    _wash(p, bulb, w);
    p.path(bulb);
    p.line(const [Offset(9.5, 18.5), Offset(14.5, 18.5)]);
    p.line(const [Offset(10.5, 21), Offset(13.5, 21)]);
  }),
  '🏃': _Glyph(_wGreen, (p, w) => _stickFigure(p, w, const [
        Offset(12, 8), Offset(10, 14), // body
        Offset(11.5, 9.5), Offset(16, 11), Offset(11.5, 9.5), Offset(7, 9), // arms
        Offset(10, 14), Offset(14.5, 17), Offset(14.5, 17), Offset(13, 21), // front leg
        Offset(10, 14), Offset(7.5, 18), Offset(7.5, 18), Offset(4, 18.5), // back leg
      ])),
  '🚶': _Glyph(_wGreen, (p, w) => _stickFigure(p, w, const [
        Offset(12.5, 8), Offset(12, 14.5),
        Offset(12.3, 10), Offset(15, 13.5), Offset(12.3, 10), Offset(9.5, 13),
        Offset(12, 14.5), Offset(14.5, 21), Offset(12, 14.5), Offset(9.5, 21),
      ], head: const Offset(12.8, 5))),
  '🧘': _Glyph(_wPurple, (p, w) => _stickFigure(p, w, const [
        Offset(12, 8), Offset(12, 14.5),
        Offset(12, 10), Offset(7, 14), Offset(12, 10), Offset(17, 14),
        Offset(12, 14.5), Offset(5, 18), Offset(12, 14.5), Offset(19, 18), Offset(5, 18), Offset(19, 18),
      ], head: const Offset(12, 5))),
  '🤸': _Glyph(_wPurple, (p, w) => _stickFigure(p, w, const [
        Offset(12, 8), Offset(12, 14),
        Offset(12, 9.5), Offset(5, 5), Offset(12, 9.5), Offset(19, 5),
        Offset(12, 14), Offset(6.5, 20.5), Offset(12, 14), Offset(17.5, 20.5),
      ], head: const Offset(12, 5))),
  '🏊': _Glyph(_wBlue, (p, w) {
    p.canvas.drawCircle(const Offset(7, 9), 2.4, w);
    p.circle(const Offset(7, 9), 2.3);
    p.line(const [Offset(9.5, 10.5), Offset(17, 9.5), Offset(20, 6.5)]);
    p.path(Path()
      ..moveTo(2.5, 15)
      ..quadraticBezierTo(5, 13, 7.5, 15)
      ..quadraticBezierTo(10, 17, 12.5, 15)
      ..quadraticBezierTo(15, 13, 17.5, 15)
      ..quadraticBezierTo(20, 17, 21.5, 15));
    p.path(Path()
      ..moveTo(2.5, 19)
      ..quadraticBezierTo(5, 17, 7.5, 19)
      ..quadraticBezierTo(10, 21, 12.5, 19)
      ..quadraticBezierTo(15, 17, 17.5, 19));
  }),
  '💪': _Glyph(_wSand, (p, w) {
    final arm = Path()
      ..moveTo(4, 20)
      ..lineTo(4, 15)
      ..quadraticBezierTo(6, 9, 10, 8)
      ..lineTo(10, 4.5)
      ..quadraticBezierTo(13.5, 3.5, 14, 6)
      ..lineTo(12.5, 9.5)
      ..quadraticBezierTo(18, 9, 20, 13.5)
      ..quadraticBezierTo(21, 19, 15, 20)
      ..close();
    _wash(p, arm, w);
    p.path(arm);
  }),
  '🏅': _Glyph(_wGold, (p, w) {
    p.line(const [Offset(7, 3), Offset(11, 11)]);
    p.line(const [Offset(17, 3), Offset(13, 11)]);
    _wash(p, _ov(12, 15.5, 5.5, 5.5), w);
    p.circle(const Offset(12, 15.5), 5.5);
    p.path(_starPath().transform((Matrix4.identity()
          ..translateByDouble(12 - 12 * 0.35, 15.5 - 12.6 * 0.35, 0, 1)
          ..scaleByDouble(0.35, 0.35, 1, 1))
        .storage));
  }),
  '🎨': _Glyph(_wPink, (p, w) {
    final pal = Path()
      ..moveTo(12, 3.5)
      ..quadraticBezierTo(21, 3.5, 21, 11.5)
      ..quadraticBezierTo(21, 16, 16.5, 15)
      ..quadraticBezierTo(13.5, 15, 14.5, 18)
      ..quadraticBezierTo(15, 20.5, 12, 20.5)
      ..quadraticBezierTo(3, 20.5, 3, 12)
      ..quadraticBezierTo(3, 3.5, 12, 3.5)
      ..close();
    _wash(p, pal, w);
    p.path(pal);
    for (final o in const [Offset(8, 9), Offset(12.5, 7.5), Offset(16.5, 9.5), Offset(7.5, 14)]) {
      p.circle(o, 1.3);
    }
  }),
  '🌐': _Glyph(_wBlue, (p, w) {
    _wash(p, _ov(12, 12, 9, 9), w);
    p.circle(const Offset(12, 12), 9);
    p.path(_ov(12, 12, 4, 9));
    p.line(const [Offset(3, 12), Offset(21, 12)]);
  }),
  '👤': _Glyph(_wGrey, (p, w) {
    _wash(p, _ov(12, 8, 4, 4), w);
    p.circle(const Offset(12, 8), 4);
    final b = Path()..moveTo(4, 21)..quadraticBezierTo(4, 13.5, 12, 13.5)..quadraticBezierTo(20, 13.5, 20, 21);
    p.path(b);
  }),
  '👨‍👩‍👧‍👦': _Glyph(_wOrange, (p, w) {
    for (final (x, r, y) in const [(6.0, 2.8, 7.0), (12.0, 2.3, 9.5), (18.0, 2.8, 7.0)]) {
      _wash(p, _ov(x, y, r, r), w);
      p.circle(Offset(x, y), r);
      p.path(Path()
        ..moveTo(x - r - 1.5, 21)
        ..quadraticBezierTo(x - r - 1, y + r + 2, x, y + r + 1.5)
        ..quadraticBezierTo(x + r + 1, y + r + 2, x + r + 1.5, 21));
    }
  }),
  '🍽': _Glyph(_wGrey, (p, w) {
    _wash(p, _ov(12, 12.5, 6, 6), w);
    p.circle(const Offset(12, 12.5), 6);
    p.line(const [Offset(3, 4), Offset(3, 21)]);
    p.line(const [Offset(21, 4), Offset(21, 21)]);
    p.line(const [Offset(1.8, 4), Offset(1.8, 8.5), Offset(4.2, 8.5), Offset(4.2, 4)]);
  }),
  '💼': _Glyph(_wSand, (p, w) {
    final b = _rr(3, 8, 21, 20);
    _wash(p, b, w);
    p.path(b);
    p.line(const [Offset(9, 8), Offset(9, 5), Offset(15, 5), Offset(15, 8)]);
    p.line(const [Offset(3, 13), Offset(21, 13)]);
  }),
  '📋': _Glyph(_wSand, (p, w) {
    final b = _rr(5, 4.5, 19, 21);
    _wash(p, b, w);
    p.path(b);
    p.path(_rr(9, 3, 15, 6.5, 1));
    p.line(const [Offset(8, 11), Offset(16, 11)]);
    p.line(const [Offset(8, 15), Offset(14, 15)]);
  }),
  '🔑': _Glyph(_wGold, (p, w) {
    _wash(p, _ov(7, 12, 4, 4), w);
    p.circle(const Offset(7, 12), 4);
    p.line(const [Offset(11, 12), Offset(21, 12)]);
    p.line(const [Offset(17, 12), Offset(17, 15.5)]);
    p.line(const [Offset(20, 12), Offset(20, 14.5)]);
  }),
  '🌱': _Glyph(_wGreen, (p, w) {
    p.line(const [Offset(12, 21), Offset(12, 11)]);
    final l = Path()..moveTo(12, 13)..quadraticBezierTo(5, 13, 4.5, 7)..quadraticBezierTo(11, 6.5, 12, 13);
    final r = Path()..moveTo(12, 11)..quadraticBezierTo(13, 4, 20, 4)..quadraticBezierTo(19.5, 10.5, 12, 11);
    _wash(p, l, w);
    _wash(p, r, w);
    p.path(l);
    p.path(r);
  }),
  '👏': _Glyph(_wSand, (p, w) {
    final h = Path()..moveTo(8, 21)..lineTo(4.5, 13)..quadraticBezierTo(4, 10, 7, 10.5)..lineTo(8, 4.5)..quadraticBezierTo(10.5, 3.5, 11, 6)..lineTo(12.5, 3)..quadraticBezierTo(15, 3, 15, 5.5)..lineTo(17.5, 6.5)..quadraticBezierTo(19.5, 8, 18.5, 11)..lineTo(16, 21)..close();
    _wash(p, h, w);
    p.path(h);
    p.line(const [Offset(20.5, 3.5), Offset(21.5, 2)]);
    p.line(const [Offset(21, 6.5), Offset(23, 6)]);
  }),
  '🙂': _Glyph(_wGold, (p, w) => _face(p, w, mouth: 2.4)),
  '😄': _Glyph(_wGold, (p, w) {
    _face(p, w, mouth: 4.5);
    p.line(const [Offset(8.2, 15.2), Offset(15.8, 15.2)]);
  }),
  '😊': _Glyph(_wPink, (p, w) => _face(p, w, mouth: 3.4)),
  '😐': _Glyph(_wGrey, (p, w) => _face(p, w, mouth: 0, flat: true)),
  '😔': _Glyph(_wBlue, (p, w) => _face(p, w, mouth: -2.6)),
  '😢': _Glyph(_wBlue, (p, w) => _face(p, w, mouth: -2.6, tear: true)),
  '😴': _Glyph(_wPurple, (p, w) {
    _face(p, w, mouth: 0, sleepy: true, flat: true);
    p.line(const [Offset(17, 3), Offset(21, 3), Offset(17, 7), Offset(21, 7)]);
  }),
};

/// Same drawing, other spellings of the emoji.
final Map<String, String> _emojiAliases = {'🗓': '📅', '🏠': '🏡', '🧕': '👤', '🧔': '👤', '👩': '👤', '👨': '👤', '💚': '🤍', '🫶': '🤍', '📗': '📗', '📘': '📗', '📕': '📗'};

/// For tests: every emoji drawn by hand.
Iterable<String> get doodledEmojis => _emojiGlyphs.keys;
