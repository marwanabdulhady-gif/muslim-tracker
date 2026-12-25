import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'doodle_pen.dart';

export 'emoji_glyph.dart' show EmojiGlyph;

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
    final c = color ?? theme.color ?? doodleFallbackInk;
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

typedef _Draw = void Function(DoodlePen pen);

class _DoodlePainter extends CustomPainter {
  final _Draw draw;
  final Color color;
  final int seed;
  _DoodlePainter(this.draw, this.color, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    draw(DoodlePen(canvas, color, math.Random(seed), size.width < 18 ? 2.3 : 1.9));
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


/// A leaf lying on its side — the shape of resting, drawn in one stroke.
Path _leafPath() => Path()
  ..moveTo(4, 15.5)
  ..cubicTo(4, 8.5, 9, 4.5, 18.5, 5)
  ..cubicTo(19, 14.5, 15, 19.5, 8, 19.5)
  ..cubicTo(6, 19.5, 4, 18, 4, 15.5)
  ..close();

Path _box(double l, double t, double r, double b) => Path()..addRRect(RRect.fromLTRBR(l, t, r, b, const Radius.circular(2)));

void _lockFill(DoodlePen p) {
  p.path(_box(4.5, 10.5, 19.5, 21), fill: true);
  p.path(Path()
    ..moveTo(8, 10.5)
    ..lineTo(8, 7.5)
    ..quadraticBezierTo(8, 3.2, 12, 3.2)
    ..quadraticBezierTo(16, 3.2, 16, 7.5)
    ..lineTo(16, 10.5));
}

void _chevron(DoodlePen p, bool left) =>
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
  Icons.water_drop_outlined: (p) => p.path(doodleDropPath()),
  Icons.water_drop: (p) {
    p.hatch(doodleDropPath(), gap: 2.2);
    p.path(doodleDropPath());
  },
  Icons.favorite_border: (p) => p.path(_heartPath()),
  Icons.favorite: (p) => p.path(_heartPath(), fill: true),
  Icons.favorite_rounded: (p) => p.path(_heartPath(), fill: true),
  Icons.star_outline_rounded: (p) => p.path(doodleStarPath()),
  Icons.star_rounded: (p) => p.path(doodleStarPath(), fill: true),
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
