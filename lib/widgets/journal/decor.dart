import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import 'paper.dart';
import 'sketch.dart';

/// A strip of washi tape with torn ends and a printed pattern.
class WashiTape extends StatelessWidget {
  final Color color;
  final double width;
  final double height;
  final double angle;
  final int pattern; // 0 stripes, 1 dots, 2 plain

  const WashiTape({
    super.key,
    required this.color,
    this.width = 86,
    this.height = 24,
    this.angle = -0.06,
    this.pattern = 0,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: angle,
      child: CustomPaint(size: Size(width, height), painter: _TapePainter(color, pattern)),
    );
  }
}

class _TapePainter extends CustomPainter {
  final Color color;
  final int pattern;
  _TapePainter(this.color, this.pattern);

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(color.toARGB32());
    final path = Path()..moveTo(0, 0);
    // top edge
    path.lineTo(size.width, 0);
    // right torn edge
    for (double y = 0; y <= size.height; y += 3) {
      path.lineTo(size.width - rnd.nextDouble() * 3, y);
    }
    path.lineTo(0, size.height);
    // left torn edge
    for (double y = size.height; y >= 0; y -= 3) {
      path.lineTo(rnd.nextDouble() * 3, y);
    }
    path.close();

    canvas.drawShadow(path, Colors.black26, 1.5, false);
    canvas.drawPath(path, Paint()..color = color);
    canvas.save();
    canvas.clipPath(path);
    final ink = Paint()..color = Colors.white.withValues(alpha: 0.35);
    if (pattern == 0) {
      ink.strokeWidth = 4;
      for (double x = -size.height; x < size.width; x += 10) {
        canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), ink);
      }
    } else if (pattern == 1) {
      for (double y = 5; y < size.height; y += 8) {
        for (double x = 5 + (y % 16 == 5 ? 0 : 4); x < size.width; x += 9) {
          canvas.drawCircle(Offset(x, y), 1.6, ink);
        }
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TapePainter old) => old.color != color;
}

/// A round ink stamp (gold or red) with text around and a big center label.
class InkStamp extends StatelessWidget {
  final String center;
  final String? ring;
  final Color color;
  final double size;
  final double angle;

  const InkStamp({
    super.key,
    required this.center,
    required this.color,
    this.ring,
    this.size = 70,
    this.angle = -0.18,
  });

  /// Compiled once, not per build (the getter used to build a fresh
  /// RegExp on each of its two reads per build).
  static final _asciiOnly = RegExp(r'^[\x00-\x7F]*$');

  bool get _curvable => ring == null || _asciiOnly.hasMatch(ring!);

  @override
  Widget build(BuildContext context) {
    final curvable = _curvable;
    return Transform.rotate(
      angle: angle,
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          // Arabic letters must stay joined, so Arabic ring text is written
          // straight inside the stamp instead of around the edge.
          painter: _StampPainter(color, curvable ? (ring ?? '') : '', context.text.labelSmall!),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(size * 0.2),
              child: FittedBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!curvable && ring != null)
                      Text(ring!, style: context.text.labelMedium?.copyWith(color: color, height: 1)),
                    Text(
                      center,
                      textAlign: TextAlign.center,
                      style: context.text.titleLarge?.copyWith(color: color, fontWeight: FontWeight.w900, height: 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StampPainter extends CustomPainter {
  final Color color;
  final String ring;
  final TextStyle style;
  _StampPainter(this.color, this.ring, this.style);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final pen = Sketch.pen(color.withValues(alpha: 0.85), width: 2.2);
    canvas.drawPath(Sketch.circle(c, r - 2, 21, overshoot: 0), pen);
    canvas.drawPath(Sketch.circle(c, r - 7, 22, overshoot: 0), pen..strokeWidth = 1.2);

    if (ring.isEmpty) return;
    // text along the ring
    final chars = ring.split('');
    final sweep = math.pi * 1.1;
    final start = -math.pi / 2 - sweep / 2;
    for (var i = 0; i < chars.length; i++) {
      final a = start + sweep * (chars.length == 1 ? 0.5 : i / (chars.length - 1));
      final tp = TextPainter(
        text: TextSpan(text: chars[i], style: style.copyWith(color: color, fontSize: size.width * 0.11)),
        textDirection: TextDirection.ltr,
      )..layout();
      canvas.save();
      canvas.translate(c.dx + math.cos(a) * (r - 13), c.dy + math.sin(a) * (r - 13));
      canvas.rotate(a + math.pi / 2);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_StampPainter old) => old.color != color || old.ring != ring;
}

/// Yellow (or tinted) sticky note with a curled corner shadow.
/// How the note's edge was cut.
enum NoteEdge { straight, zigzag, torn, spiral }

const _noteInk = Color(0xFF3B3320); // the dark pen outline of the cut-outs

/// The paper a note is cut from, and the ink that can be read on it — always
/// as a pair.
///
/// This class exists because the app had grown two opposite conventions for
/// the same object. The coach's floating note carried its own paper *and* its
/// own ink in both themes and was correct. Four other notes took a pale paper
/// and then coloured their text with `context.palette.ink` — which is dark in
/// light mode and **cream** in dark mode, painted onto that same pale paper.
///
/// Measured, on the note the coach writes its daily message on:
///
///     cream ink #EDE4D0 on paper #F1E5D2  ->  1.02:1
///
/// One-point-oh-two to one. The words were simply not there at night. The
/// primitive itself had the right answer all along — it merges a dark
/// `DefaultTextStyle` onto every note — and the call sites overrode it.
///
/// So: a note's ink belongs to the note, not to the page. Read it from here.
class NoteInk {
  /// Pen ink for the words on a light paper note. 9.8:1 on the standard yellow.
  static const Color onPaper = Color(0xFF3B3320);

  /// Pencil-grey for the smaller line under it. Still 5.6:1 on that paper.
  static const Color mutedOnPaper = Color(0xFF6B5A2E);

  /// Pen ink when the note itself is a dark paper. 11.9:1 on #2A2622.
  static const Color onDarkPaper = Color(0xFFEFE3D2);

  /// The muted line on a dark paper note. 6.4:1 on #2A2622.
  static const Color mutedOnDarkPaper = Color(0xFFB9AC98);

  /// Pick the right pair for a note whose paper is [paper].
  ///
  /// Chosen from the *paper's own luminance*, not from `context.isDark` — a
  /// yellow sticky note stays yellow at night, so its ink must stay dark even
  /// though the page around it has gone dark. Reading the brightness off the
  /// ambient theme instead is exactly the mistake that made the text vanish.
  static Color forPaper(Color paper) =>
      paper.computeLuminance() > 0.35 ? onPaper : onDarkPaper;

  /// The quieter line under [forPaper].
  static Color mutedForPaper(Color paper) =>
      paper.computeLuminance() > 0.35 ? mutedOnPaper : mutedOnDarkPaper;

  /// True when this paper is dark enough to need light ink on it.
  static bool isDarkPaper(Color paper) => paper.computeLuminance() <= 0.35;

  /// The tan wash a light note gets, and the reason it is a wash and not a
  /// lerp: see [StickyNote.surfaceOf].
  static const Color _tan = Color(0xFFEAD9BC);

  /// The colour the note is actually painted, given the colour asked for.
  ///
  /// Every note used to be lerped 32% toward tan, on the reasoning that real
  /// scrapbook paper is slightly faded. True — but it was applied
  /// unconditionally, so a call site that had carefully picked a dark paper for
  /// night time got `#22322C` back as `#62675A`, a muddy grey-green that
  /// matched neither the light theme nor the dark one. The wash belongs to
  /// light paper only; dark paper is left exactly as asked for.
  static Color surfaceOf(Color color) {
    if (isDarkPaper(color)) return color;
    return Color.lerp(color, _tan, 0.32)!;
  }
}

class StickyNote extends StatelessWidget {
  final Widget child;
  final Color color;
  final double angle;
  final EdgeInsetsGeometry padding;
  final NoteEdge edge;

  /// Lift the bottom corner like a curled page.
  final bool curl;

  const StickyNote({
    super.key,
    required this.child,
    this.color = const Color(0xFFFFE98A),
    this.angle = 0.02,
    this.padding = const EdgeInsets.fromLTRB(14, 14, 14, 16),
    bool cutout = false,
    NoteEdge? edge,
    this.curl = false,
  }) : edge = edge ?? (cutout ? NoteEdge.zigzag : NoteEdge.straight);

  /// A different cut for each note in a row, so a page of notes looks
  /// hand-made rather than a grid.
  static NoteEdge edgeFor(int i) => const [NoteEdge.torn, NoteEdge.straight, NoteEdge.spiral, NoteEdge.zigzag][i % 4];

  /// The colour this note ends up painted — useful for picking an ink that will
  /// actually be readable on it. See [NoteInk].
  Color get surface => NoteInk.surfaceOf(color);

  /// The pen colour [child] will inherit, so call sites that need to colour
  /// text themselves can stay consistent with the default instead of
  /// overriding it with something the theme will flip underneath them.
  Color get ink => NoteInk.forPaper(surface);

  /// The quieter line under [ink].
  Color get muted => NoteInk.mutedForPaper(surface);

  @override
  Widget build(BuildContext context) {
    // Earthy, slightly faded paper like the scrapbook cut-outs — but only when
    // the paper is light. See NoteInk.surfaceOf.
    final base = surface;
    final pad = padding.add(EdgeInsets.only(
      bottom: edge == NoteEdge.zigzag || edge == NoteEdge.torn ? 5 : 0,
    )).add(EdgeInsetsDirectional.only(start: edge == NoteEdge.spiral ? 10 : 0));
    return Transform.rotate(
      angle: angle,
      child: CustomPaint(
        painter: _NotePainter(base, edge, curl, Directionality.of(context) == TextDirection.rtl, back: true),
        foregroundPainter: _NotePainter(base, edge, curl, Directionality.of(context) == TextDirection.rtl, back: false),
        child: Padding(
          padding: pad,
          // The note sets its own ink, derived from its own paper. Anything
          // inside that does not name a colour gets one that can be read.
          child: DefaultTextStyle.merge(style: TextStyle(color: ink), child: child),
        ),
      ),
    );
  }
}

/// Paints a memo note: shadow, paper, pattern (behind the text) and the pen
/// outline, spiral holes and curled corner (in front).
class _NotePainter extends CustomPainter {
  final Color base;
  final NoteEdge edge;
  final bool curl;
  final bool rtl;
  final bool back;
  _NotePainter(this.base, this.edge, this.curl, this.rtl, {required this.back});

  Path _shape(Size s) {
    final p = Path()..moveTo(0, 0);
    p.lineTo(s.width, 0);
    switch (edge) {
      case NoteEdge.zigzag:
        p.lineTo(s.width, s.height - 4);
        var x = s.width;
        var down = true;
        while (x > 0) {
          x -= 3.5;
          p.lineTo(x.clamp(0.0, s.width), down ? s.height : s.height - 4);
          down = !down;
        }
      case NoteEdge.torn:
        p.lineTo(s.width, s.height - 3);
        final r = math.Random(s.width.toInt() * 7 + s.height.toInt());
        for (double x = s.width; x > 0; x -= 5 + r.nextDouble() * 6) {
          p.lineTo(x, s.height - 1 - r.nextDouble() * 5);
        }
        p.lineTo(0, s.height - 3);
      default:
        final c = curl ? 12.0 : 0.0;
        if (rtl) {
          p.lineTo(s.width, s.height);
          p.lineTo(c, s.height);
          if (curl) p.lineTo(0, s.height - c);
        } else {
          p.lineTo(s.width, s.height - c);
          if (curl) p.lineTo(s.width - c, s.height);
          p.lineTo(0, s.height);
        }
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size s) {
    final shape = _shape(s);
    if (back) {
      canvas.drawShadow(shape, const Color(0x66000000), 3, false);
      canvas.drawPath(shape, Paint()..color = base);
      return;
    }
    // pen outline
    canvas.drawPath(
        shape,
        Paint()
          ..color = _noteInk.withValues(alpha: 0.75)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..strokeJoin = StrokeJoin.round);
    // notebook spiral holes along the start edge
    if (edge == NoteEdge.spiral) {
      final x = rtl ? s.width - 5 : 5.0;
      for (double y = 9; y < s.height - 6; y += 11) {
        canvas.drawCircle(Offset(x, y), 2.4, Paint()..color = const Color(0xFFF7F1E6));
        canvas.drawCircle(
            Offset(x, y),
            2.4,
            Paint()
              ..color = _noteInk.withValues(alpha: 0.6)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1);
      }
    }
    // curled corner: a lighter folded triangle with a pen line
    if (curl && (edge == NoteEdge.straight || edge == NoteEdge.spiral)) {
      const c = 12.0;
      final fold = rtl
          ? (Path()
            ..moveTo(c, s.height)
            ..lineTo(0, s.height - c)
            ..quadraticBezierTo(c * 0.9, s.height - c * 0.9, c, s.height)
            ..close())
          : (Path()
            ..moveTo(s.width - c, s.height)
            ..lineTo(s.width, s.height - c)
            ..quadraticBezierTo(s.width - c * 0.9, s.height - c * 0.9, s.width - c, s.height)
            ..close());
      canvas.drawPath(fold, Paint()..color = Color.lerp(base, Colors.white, 0.55)!);
      canvas.drawPath(
          fold,
          Paint()
            ..color = _noteInk.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1);
    }
  }

  @override
  bool shouldRepaint(_NotePainter o) =>
      o.base != base || o.edge != edge || o.curl != curl || o.rtl != rtl;
}

/// Polaroid frame: white border with a thicker bottom for a caption.
class Polaroid extends StatelessWidget {
  final Widget child;
  final String? caption;
  final double angle;
  final Color? tape;

  const Polaroid({super.key, required this.child, this.caption, this.angle = -0.035, this.tape});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Transform.rotate(
      angle: angle,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
            decoration: BoxDecoration(
              color: context.isDark ? const Color(0xFFEDE6D8) : Colors.white,
              boxShadow: [BoxShadow(color: p.shadow, blurRadius: 10, offset: const Offset(0, 5))],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(color: const Color(0xFFF1EDE4), child: child),
                if (caption != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      caption!,
                      style: context.text.titleMedium?.copyWith(color: NoteInk.onPaper),
                    ),
                  ),
              ],
            ),
          ),
          if (tape != null) Positioned(top: -10, child: WashiTape(color: tape!, width: 60, height: 20, angle: 0.08)),
        ],
      ),
    );
  }
}

/// Satin ribbon bookmark hanging from the top edge, with a notched tail.
class RibbonBookmark extends StatelessWidget {
  final Color color;
  final double height;
  const RibbonBookmark({super.key, required this.color, this.height = 90});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size(22, height), painter: _RibbonPainter(color));
  }
}

class _RibbonPainter extends CustomPainter {
  final Color color;
  _RibbonPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height - 9)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawShadow(path, Colors.black45, 3, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [Color.lerp(color, Colors.black, 0.2)!, color, Color.lerp(color, Colors.white, 0.15)!, color],
          stops: const [0, 0.35, 0.55, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_RibbonPainter old) => old.color != color;
}

/// A loose paper note pinned to the page with washi tape.
/// This is the main "card" of the journal.
/// The heading at the top of a page: the title, the hand-drawn squiggle under
/// it, and an optional quiet line beneath that.
///
/// Written after finding the same heading spelled out by hand in five places
/// with four different squiggle widths — 140 and 110 and 100 across three
/// consecutive onboarding steps, and 120 on the two tabs that have one — plus
/// three different gaps between the squiggle and the line under it. The
/// onboarding is the first thing anybody sees, and it could not keep its own
/// heading the same from one step to the next.
class PageHeading extends StatelessWidget {
  final String title;
  final String? subtitle;

  /// Extra breathing room under the whole heading.
  final double bottomGap;

  /// Whether the title is centred (the welcome step) or starts at the gutter.
  final bool centered;

  const PageHeading({
    super.key,
    required this.title,
    this.subtitle,
    this.bottomGap = 16,
    this.centered = false,
  });

  /// One width for the squiggle under every heading in the app. It used to be
  /// four.
  static const double squiggleWidth = 120;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: centered ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      children: [
        Text(title,
            textAlign: centered ? TextAlign.center : TextAlign.start,
            style: context.text.displaySmall?.copyWith(color: p.ink)),
        Squiggle(color: p.margin, width: squiggleWidth),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpace.sm),
          Text(subtitle!,
              textAlign: centered ? TextAlign.center : TextAlign.start,
              style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5)),
        ],
        SizedBox(height: bottomGap),
      ],
    );
  }
}

class JournalNote extends StatelessWidget {
  final Widget child;
  final int index; // varies tilt / tape so notes don't look identical
  final PaperKind paper;
  final EdgeInsetsGeometry padding;
  final bool tape;
  final Color? tint;

  const JournalNote({
    super.key,
    required this.child,
    this.index = 0,
    this.paper = PaperKind.plain,
    this.padding = const EdgeInsets.fromLTRB(16, 22, 16, 18),
    this.tape = true,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tilt = const [-0.008, 0.006, -0.004, 0.009, -0.007][index % 5];
    final tapeColor = p.tapes[index % p.tapes.length];
    final tapeOnStart = index.isEven;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
      child: Transform.rotate(
        angle: tilt,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              decoration: BoxDecoration(
                color: tint ?? p.card,
                borderRadius: BorderRadius.circular(3),
                boxShadow: [
                  BoxShadow(color: p.shadow, blurRadius: 10, offset: const Offset(0, 4)),
                  BoxShadow(color: p.shadow.withValues(alpha: 0.08), blurRadius: 1, offset: const Offset(0, 1)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: PaperBackground(
                  kind: paper,
                  margin: false,
                  spacing: 26,
                  color: tint ?? p.card,
                  child: Padding(padding: padding, child: child),
                ),
              ),
            ),
            if (tape)
              PositionedDirectional(
                top: -11,
                start: tapeOnStart ? 22 : null,
                end: tapeOnStart ? null : 22,
                child: WashiTape(
                  color: tapeColor,
                  angle: tapeOnStart ? -0.08 : 0.07,
                  pattern: index % 3,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Bullet-journal style bullet: • todo, ✕ done, > moved.
class BulletMark extends StatelessWidget {
  final bool done;
  final Color color;
  const BulletMark({super.key, required this.done, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 18,
      child: AnimatedSwitcher(
        duration: AppMotion.fast,
        transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
        child: done
            ? Text('✕', key: const ValueKey(1), style: TextStyle(color: color, fontWeight: FontWeight.w900))
            : Text('•', key: const ValueKey(0), style: TextStyle(color: color, fontSize: 22, height: 1)),
      ),
    );
  }
}
