import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';

const _brown = Color(0xFF6B4A36), _amber = Color(0xFFE9A93C), _blue = Color(0xFF5B9FCB), _rose = Color(0xFFD98A86);

/// Small things drawn on the notebook's page, by the same hand that writes.
class PageMark extends StatelessWidget {
  final Size size;
  final void Function(CrayonCanvas c, Size s, bool dark) draw;
  final Object? now; // drawn again when this changes
  const PageMark(this.size, this.draw, {super.key, this.now});

  /// A prayer's lantern, [fill] of the way lit; [due] while its time runs.
  factory PageMark.lantern(double fill, {bool due = false}) => PageMark(const Size(46, 50), now: (fill, due), (c, s, dark) {
        final at = Offset(s.width / 2, 30);
        final body = Path()..addPolygon([at + const Offset(-8, -10), at + const Offset(8, -10), at + const Offset(12, 2), at + const Offset(7, 14), at + const Offset(-7, 14), at + const Offset(-12, 2)], true);
        if (fill > 0) {
          c.plain.drawCircle(
              at,
              23 * fill,
              Paint()
                ..color = const Color(0x66FFC84E)
                ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
          c
            ..save()
            ..clipRect(Rect.fromLTRB(0, at.dy + 16 - 30 * fill, s.width, s.height))
            ..drawPath(body, fillP(_amber))
            ..restore();
        }
        final pen = strokeP(fill > 0.9 ? (dark ? const Color(0xFFF2D9A8) : _brown) : (due ? (dark ? const Color(0xFFE9A93C) : const Color(0xFFB07A2A)) : (dark ? const Color(0xFF9A9080) : const Color(0xFF9A8E80))), due ? 2.2 : 1.7);
        c
          ..drawPath(body, pen)
          ..drawPath(
              Path()
                ..moveTo(at.dx - 9, at.dy - 10)
                ..quadraticBezierTo(at.dx, at.dy - 24, at.dx + 9, at.dy - 10),
              pen)
          ..drawLine(at + const Offset(-9, 17), at + const Offset(9, 17), pen)
          ..drawCircle(at + const Offset(0, -21), 2.6, pen);
      });

  /// A glass of water.
  factory PageMark.glass(double fill) => PageMark(const Size(30, 36), now: fill, (c, s, dark) {
        final at = Offset(s.width / 2, s.height / 2);
        Path cup(double top) {
          final a = 9.0 - (13 - top) * 0.11;
          return Path()
            ..moveTo(at.dx - a, at.dy - top)
            ..lineTo(at.dx + a, at.dy - top)
            ..lineTo(at.dx + 6.4, at.dy + 12)
            ..quadraticBezierTo(at.dx, at.dy + 14, at.dx - 6.4, at.dy + 12)
            ..close();
        }

        if (fill > 0) c.drawPath(cup(-11 + 19 * fill), fillP(_blue));
        c.drawPath(cup(13), strokeP(fill > 0.5 ? (dark ? const Color(0xFF9CCBE8) : const Color(0xFF3B6E93)) : (dark ? const Color(0xFF9A9080) : const Color(0xFF9A8E80)), 1.6));
      });

  /// The eraser that rubs a line out.
  factory PageMark.eraser() => PageMark(const Size(38, 30), (c, s, dark) {
        c
          ..translate(s.width / 2, s.height / 2)
          ..rotate(-0.35)
          ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-15, -8, 15, 8), const Radius.circular(4))), fillP(const Color(0xFFEFA6A6)))
          ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-15, -8, -3, 8), const Radius.circular(3))), fillP(const Color(0xFF8DB4CE)));
      });

  factory PageMark.mic() => PageMark(const Size(34, 40), (c, s, dark) {
        final at = Offset(s.width / 2, s.height / 2), pen = strokeP(dark ? const Color(0xFFF2D9A8) : _brown, 1.9);
        c
          ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at + const Offset(0, -7), width: 13, height: 21), const Radius.circular(6.5))), fillP(_rose))
          ..drawPath(
              Path()
                ..moveTo(at.dx - 11, at.dy - 6)
                ..quadraticBezierTo(at.dx - 9, at.dy + 8, at.dx, at.dy + 8)
                ..quadraticBezierTo(at.dx + 9, at.dy + 8, at.dx + 11, at.dy - 6),
              pen)
          ..drawLine(at + const Offset(0, 8), at + const Offset(0, 14), pen)
          ..drawLine(at + const Offset(-6, 15), at + const Offset(6, 14), pen);
      });

  /// The pen, lying by the line that is being written.
  factory PageMark.pen({double turn = 0.9, bool ready = false}) => PageMark(const Size(46, 46), now: ready, (c, s, dark) {
        c
          ..translate(6, s.height - 5)
          ..rotate(turn)
          ..scale(0.56)
          ..drawPath(Path()..addPolygon(const [Offset(-6, -16), Offset(6, -16), Offset(6, -86), Offset(-6, -86)], true), fillP(ready ? const Color(0xFF3E8A74) : const Color(0xFF9DB9AC)))
          ..drawPath(Path()..addPolygon(const [Offset(0, 0), Offset(6, -16), Offset(-6, -16)], true), fillP(const Color(0xFFF0D2A4)))
          ..drawPath(Path()..addPolygon(const [Offset(-6, -86), Offset(6, -86), Offset(6, -92), Offset(-6, -92)], true), fillP(_amber))
          ..drawPath(Path()..addOval(const Rect.fromLTRB(-6, -103, 6, -90)), fillP(_rose));
      });

  /// How the user said they feel, as a face in the margin.
  factory PageMark.face(String mood) => PageMark(const Size(34, 34), now: mood, (c, s, dark) {
        final o = Offset(s.width / 2, s.height / 2), pen = strokeP(_brown, 1.7);
        final (low, glad) = (mood == '😔', mood == '😄');
        c.drawCircle(o, 14, fillP(low ? const Color(0xFFB9CDE2) : (glad ? const Color(0xFFF8D166) : const Color(0xFFF6C7A2))));
        for (final x in const [-5.0, 5.0]) {
          final bend = low ? 3.0 : (glad ? -3.0 : 0.0);
          c.drawPath(
              Path()
                ..moveTo(o.dx + x - 3, o.dy - 3)
                ..quadraticBezierTo(o.dx + x, o.dy - 3 + bend, o.dx + x + 3, o.dy - 3),
              pen);
        }
        final smile = low ? -3.0 : (mood == '😐' ? 0.0 : (glad ? 6.0 : 4.0));
        c.drawPath(
            Path()
              ..moveTo(o.dx - 5, o.dy + 6)
              ..quadraticBezierTo(o.dx, o.dy + 6 + smile, o.dx + 5, o.dy + 6),
            pen);
      });

  /// The page's ribbon: lets the notebook down, or picks it up.
  factory PageMark.ribbon({required bool up}) => PageMark(const Size(34, 40), now: up, (c, s, dark) {
        final m = s.width / 2, pen = strokeP(const Color(0xFFFFF8E6), 2.4), d = up ? -1.0 : 1.0;
        c
          ..drawPath(Path()..addPolygon([Offset(m - 9, 0), Offset(m + 9, 0), Offset(m + 9, 36), Offset(m, 29), Offset(m - 9, 36)], true), fillP(const Color(0xFFC25A6A)))
          ..drawPath(Path()..addPolygon([Offset(m - 4.5, 13 - 2.5 * d), Offset(m, 13 + 2.5 * d), Offset(m + 4.5, 13 - 2.5 * d)], false), pen);
      });

  @override
  Widget build(BuildContext context) => CustomPaint(size: size, painter: _MarkPainter(draw, now, Theme.of(context).brightness == Brightness.dark));
}

class _MarkPainter extends CustomPainter {
  final void Function(CrayonCanvas c, Size s, bool dark) draw;
  final Object? now;
  final bool dark;
  const _MarkPainter(this.draw, this.now, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    draw(CrayonCanvas(canvas, paper: dark ? const Color(0xFF352F26) : const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0), size, dark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.now != now || old.dark != dark;
}

/// Part of a line coloured over, because it was understood.
typedef Colored = ({int from, int to, Color color});

/// A line written by hand: the first [u] of it, with [marks] coloured in
/// behind its words.
class Handwritten extends StatefulWidget {
  final String text;
  final Color color;
  final double size;
  final List<Colored> marks;

  /// Written out now, rather than being there already.
  final bool writes;
  final VoidCallback? onWritten;
  const Handwritten(this.text, {super.key, required this.color, this.size = 25, this.marks = const [], this.writes = false, this.onWritten});

  @override
  State<Handwritten> createState() => _HandwrittenState();
}

class _HandwrittenState extends State<Handwritten> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: (300 + widget.text.length * 34).clamp(400, 2600)), value: widget.writes ? 0 : 1);

  @override
  void initState() {
    super.initState();
    if (!widget.writes) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
      if (still) {
        _c.value = 1;
        widget.onWritten?.call();
      } else {
        _c.forward().then((_) => mounted ? widget.onWritten?.call() : null);
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rtl = RegExp(r'[\u0600-\u06FF]').hasMatch(widget.text), scale = MediaQuery.textScalerOf(context);
    final style = TextStyle(fontFamily: rtl ? 'Aref Ruqaa' : 'Caveat', fontFamilyFallback: const ['Aref Ruqaa', 'Caveat', 'Marhey'], fontSize: rtl ? widget.size : widget.size * 1.06, color: widget.color, height: 1.36);
    return Semantics(
      container: true,
      label: widget.text,
      child: LayoutBuilder(builder: (context, box) {
        final tp = TextPainter(text: TextSpan(text: widget.text, style: style), textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, textScaler: scale)..layout(minWidth: box.maxWidth, maxWidth: box.maxWidth);
        final size = Size(box.maxWidth, tp.height);
        return CustomPaint(size: size, painter: _HandPainter(tp, widget.marks, _c, rtl));
      }),
    );
  }
}

class _HandPainter extends CustomPainter {
  final TextPainter text;
  final List<Colored> marks;
  final Animation<double> u;
  final bool rtl;
  _HandPainter(this.text, this.marks, this.u, this.rtl) : super(repaint: u);

  @override
  void paint(Canvas canvas, Size size) {
    if (u.value >= 1) {
      for (final (i, m) in marks.indexed) {
        for (final b in text.getBoxesForSelection(TextSelection(baseOffset: m.from, extentOffset: m.to))) {
          final r = b.toRect(), h = r.height;
          for (final (k, dy) in const [0.52, 0.66, 0.8].indexed) {
            canvas.drawPath(
                Path()
                  ..moveTo(r.right + 3 - k, r.top + h * dy + (i.isEven ? 1 : -1))
                  ..quadraticBezierTo(r.center.dx, r.top + h * dy - 3, r.left - 3 + k, r.top + h * dy + 1),
                strokeP(m.color.withValues(alpha: 0.34), math.max(6, h * 0.17)));
          }
        }
      }
      text.paint(canvas, Offset.zero);
      return;
    }
    final lines = text.computeLineMetrics(), all = lines.fold(0.0, (a, l) => a + l.width);
    var left = all * u.value, y = 0.0;
    final clip = Path();
    for (final l in lines) {
      final w = math.min(l.width, math.max(0.0, left));
      left -= l.width;
      final from = rtl ? size.width - w : 0.0;
      if (w > 0) clip.addRect(Rect.fromLTWH(from - (rtl ? 0 : 6), y - 6, w + 6, l.height + 10));
      y += l.height;
    }
    canvas
      ..save()
      ..clipPath(clip);
    text.paint(canvas, Offset.zero);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_HandPainter old) => old.text.text != text.text || old.text.width != text.width || old.marks.length != marks.length;
}
