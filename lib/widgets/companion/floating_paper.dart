import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../illustrations/base.dart' show fillP;
import '../journal/decor.dart';
import '../journal/sketch.dart';
import 'floating_things.dart';

/// Between one ruled line and the next. What is written keeps to them.
const floatingLine = 34.0;

/// The sheet everything the coach says over other apps is written on: a page cut out of the
/// notebook, taped where the coach holds it. Drawn once; the phone keeps its top and its
/// bottom and repeats the lines between them as the note needs (see Sheet in FloatingCoach.kt).
class FloatingSheet extends StatelessWidget {
  static const size = Size(330, 420);

  /// Above the paper, for the tape.
  static const top = 12.0;

  /// Down to the first ruled line.
  static const first = 58.0;
  final double height;
  const FloatingSheet({super.key, this.height = 420});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: size.width,
      height: height,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _SheetPainter(p.paper, p.ruled, p.margin, p.border, Directionality.of(context) == TextDirection.rtl))),
        PositionedDirectional(top: 1, end: 26, child: WashiTape(color: p.tapes.first, width: 74, height: 22, angle: 0.05, pattern: 1)),
      ]),
    );
  }
}

class _SheetPainter extends CustomPainter {
  final Color paper, line, margin, edge;
  final bool rtl;
  const _SheetPainter(this.paper, this.line, this.margin, this.edge, this.rtl);

  @override
  void paint(Canvas canvas, Size size) {
    final dice = math.Random(4);
    final r = Rect.fromLTRB(4, FloatingSheet.top, size.width - 4, size.height - 5);
    // Cut by hand on three sides, torn along the bottom.
    Path cut(double torn) {
      final d = math.Random(9);
      final path = Path()..moveTo(r.left + 1, r.top + 1);
      Sketch.wobblyLine(path, r.topLeft, r.topRight, d, amp: 0.7, moveTo: false);
      Sketch.wobblyLine(path, r.topRight, r.bottomRight - const Offset(0, 6), d, amp: 0.8, moveTo: false);
      for (var x = r.right; x > r.left; x -= 3 + d.nextDouble() * 5) {
        path.lineTo(x, r.bottom - torn - 2 - d.nextDouble() * 3.2 - 2 * math.sin(x / 37));
      }
      path.lineTo(r.left, r.bottom - 6);
      Sketch.wobblyLine(path, r.bottomLeft - const Offset(0, 6), r.topLeft, d, amp: 0.8, moveTo: false);
      return path..close();
    }

    final whole = cut(0);
    canvas.drawPath(
        whole.shift(const Offset(0, 2)),
        Paint()
          ..color = const Color(0x40000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    canvas.drawPath(whole, fillP(Color.lerp(paper, Colors.white, 0.75)!)); // the fibres of the tear
    canvas.save();
    canvas.clipPath(cut(3));
    canvas.drawPaint(fillP(paper));
    final speck = fillP(Colors.brown.withValues(alpha: 0.07));
    for (var i = 0; i < size.height * 1.1; i++) {
      canvas.drawCircle(Offset(dice.nextDouble() * size.width, dice.nextDouble() * size.height), 0.3 + dice.nextDouble() * 0.9, speck);
    }
    final ruled = Paint()
      ..color = line.withValues(alpha: 0.75)
      ..strokeWidth = 1;
    for (var y = FloatingSheet.first; y < r.bottom - 24; y += floatingLine) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), ruled);
    }
    // The red margin, on the side the writing starts from.
    for (final (x, a) in const [(26.0, 0.6), (29.5, 0.28)]) {
      final at = rtl ? size.width - x : x;
      canvas.drawLine(
          Offset(at, 0),
          Offset(at, size.height),
          Paint()
            ..color = margin.withValues(alpha: a)
            ..strokeWidth = 1.2);
    }
    // It was crumpled a moment ago.
    for (final (from, to) in const [(Offset(0, 74), Offset(120, 30)), (Offset(330, 128), Offset(212, 60)), (Offset(40, 210), Offset(150, 150))]) {
      canvas.drawLine(
          from,
          to,
          Paint()
            ..color = const Color(0x0E5A4630)
            ..strokeWidth = 1.4);
      canvas.drawLine(
          from + const Offset(0, 1.6),
          to + const Offset(0, 1.6),
          Paint()
            ..color = const Color(0x66FFFFFF)
            ..strokeWidth = 1.4);
    }
    canvas.restore();
    canvas.drawPath(whole, Sketch.pen(edge.withValues(alpha: 0.7), width: 0.9));
  }

  @override
  bool shouldRepaint(_SheetPainter old) => old.paper != paper || old.line != line;
}

/// The answer the coach hopes for: a box to tick on the page, run over with a highlighter.
class FloatingTick extends StatelessWidget {
  static const size = Size(290, 62);
  final String label;
  final bool ticked;
  const FloatingTick(this.label, {super.key, this.ticked = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: size.height,
      child: CustomPaint(
        painter: _Highlighter(ticked ? const Color(0xFFBFE3B0) : const Color(0xFFFBE58C)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            CustomPaint(size: const Size.square(34), painter: _Box(p.pen, p.card, ticked)),
            const SizedBox(width: 12),
            Flexible(
              child: FittedBox(
                child: Text(label,
                    maxLines: 1,
                    style: context.text.titleLarge?.copyWith(color: Color.lerp(p.pen, p.ink, 0.45), fontWeight: FontWeight.w800, fontSize: 25, height: 1.3)),
              ),
            ),
            const SizedBox(width: 14),
          ]),
        ),
      ),
    );
  }
}

class _Box extends CustomPainter {
  final Color pen, paper;
  final bool ticked;
  const _Box(this.pen, this.paper, this.ticked);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final box = Sketch.rect(Rect.fromLTWH(3, 5, s - 8, s - 8), 5, amp: 0.8);
    canvas.drawPath(box, fillP(paper));
    canvas.drawPath(box, Sketch.pen(pen, width: 2.4));
    if (!ticked) return;
    final d = math.Random(16), tick = Path();
    Sketch.wobblyLine(tick, Offset(s * 0.16, s * 0.5), Offset(s * 0.42, s * 0.8), d, amp: 0.6);
    Sketch.wobblyLine(tick, Offset(s * 0.42, s * 0.8), Offset(s * 1.02, s * 0.02), d, amp: 0.9, moveTo: false);
    Sketch.ink(canvas, tick, pen, width: s * 0.15);
  }

  @override
  bool shouldRepaint(_Box old) => old.ticked != ticked || old.pen != pen;
}

/// Three quick runs of a wide marker, not quite over each other.
class _Highlighter extends CustomPainter {
  final Color color;
  const _Highlighter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final d = math.Random(21);
    canvas.saveLayer(Offset.zero & size, Paint()..color = Colors.white.withValues(alpha: 0.85));
    final band = (size.height - 18) / 3;
    for (var i = 0; i < 3; i++) {
      final y = 9 + band * (i + 0.5);
      final a = Offset(14 + d.nextDouble() * 14, y + 1.5), b = Offset(size.width - 14 - d.nextDouble() * 16, y - 1.5);
      final path = Path();
      Sketch.wobblyLine(path, a, b, d, amp: 1);
      canvas.drawPath(path, Sketch.pen(color, width: band + 5));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Highlighter old) => old.color != color;
}

/// Another answer: a slip of coloured paper, with a drawing when it is about a thing of its own.
class FloatingSlip extends StatelessWidget {
  static const high = 58.0, most = Size(290, high), mostLarge = Size(300, 88);
  final String label;
  final String? about;
  final Color? color;

  /// When it is the one thing on the page.
  final bool large;
  const FloatingSlip(this.label, {super.key, this.about, this.color, this.large = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: large ? mostLarge.height : high,
      child: Transform.rotate(
        angle: label.length.isEven ? 0.018 : -0.02,
        child: FloatingCut(
          color: color ?? (about == null ? const Color(0xFFF1E4C8) : floatingTint(about!)),
          seed: label.length,
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(about == null ? 18 : 12, 6, about == null ? 18 : 16, 8),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (about != null) ...[FloatingDrawing(about!, size: large ? 58 : 34), SizedBox(width: large ? 16 : 9)],
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label,
                      maxLines: 1,
                      style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w700, fontSize: large ? 22 : 19, height: 1.3)),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// A piece cut out of coloured paper.
class FloatingCut extends StatelessWidget {
  final Color color;
  final int seed;
  final bool crayon;
  final Widget child;
  const FloatingCut({super.key, required this.color, required this.child, this.seed = 1, this.crayon = true});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SlipPainter(color, seed, crayon), child: child);
}

/// Coloured in with a crayon, white showing between the strokes, like the coach's room.
class _SlipPainter extends CustomPainter {
  final Color color;
  final int seed;
  final bool crayon;
  const _SlipPainter(this.color, this.seed, this.crayon);

  @override
  void paint(Canvas canvas, Size size) {
    final d = math.Random(seed + 3);
    final r = Rect.fromLTRB(4, 4, size.width - 4, size.height - 6);
    final path = Path()..moveTo(r.left, r.top);
    Sketch.wobblyLine(path, r.topLeft, r.topRight, d, amp: 1, moveTo: false);
    Sketch.wobblyLine(path, r.topRight, r.bottomRight, d, amp: 0.8, moveTo: false);
    Sketch.wobblyLine(path, r.bottomRight, r.bottomLeft, d, amp: 1, moveTo: false);
    Sketch.wobblyLine(path, r.bottomLeft, r.topLeft, d, amp: 0.8, moveTo: false);
    path.close();
    canvas.drawPath(
        path.shift(const Offset(0, 2)),
        Paint()
          ..color = const Color(0x38000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
    canvas.drawPath(path, fillP(color));
    canvas.save();
    canvas.clipPath(path);
    for (var x = -size.height; crayon && x < size.width; x += 9 + d.nextDouble() * 8) {
      final stroke = Path();
      Sketch.wobblyLine(stroke, Offset(x, size.height), Offset(x + size.height * 0.8, 0), d, amp: 1.2);
      canvas.drawPath(stroke, Sketch.pen(Colors.white.withValues(alpha: 0.38), width: 1.6));
    }
    canvas.restore();
    canvas.drawPath(path, Sketch.pen(Color.lerp(color, const Color(0xFF5A4630), 0.35)!, width: 1));
  }

  @override
  bool shouldRepaint(_SlipPainter old) => old.color != color;
}
