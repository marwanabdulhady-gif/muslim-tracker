import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../logic/kid_age.dart';
import '../../theme/app_palette.dart';
import '../illustrations/room.dart' show BigRoundPainter, BigSign;
import '../journal/doodle_icons.dart' show EmojiGlyph;
import '../room/majlis.dart' show SlipPaper;
import '../room/notebook.dart' show InkWord;
import '../room/page_marks.dart' show PageMark;
import '../ui/motion.dart';

/// What the coach says and what may be answered, as each age meets it.

/// A round to press that needs no reading.
class BigRound extends StatelessWidget {
  final double size;
  final BigSign sign;
  final String? glyph; // a small drawing in place of the sign
  final Widget? inside;
  final Color color;
  final String label;
  final double lit;
  final VoidCallback onTap;
  const BigRound({super.key, required this.size, this.sign = BigSign.none, this.glyph, this.inside, this.color = BigRoundPainter.teal, required this.label, this.lit = 0, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: TapScale(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: CustomPaint(
              painter: BigRoundPainter(glyph == null && inside == null ? sign : BigSign.none, color: color, lit: lit),
              child: Center(child: inside ?? (glyph == null ? null : EmojiGlyph(glyph!, size: size * 0.5, color: const Color(0xFF2A3350)))),
            ),
          ),
        ),
      );
}

typedef KidAnswer = ({String word, bool main, String? sign, Widget? face, VoidCallback tap});

/// For a child who doesn't read yet: what the coach says is heard, and every
/// answer is a picture. «later» is a small way back at the side.
class LittleNote extends StatelessWidget {
  final String says, hearLabel, undoLabel;
  final List<KidAnswer> answers;
  final VoidCallback onHear;
  final VoidCallback? undo;
  final bool speaking, hears;
  const LittleNote({super.key, required this.says, required this.hearLabel, required this.undoLabel, required this.answers, required this.onHear, required this.undo, required this.speaking, required this.hears});

  @override
  Widget build(BuildContext context) {
    final short = MediaQuery.sizeOf(context).height < 700, big = short ? 108.0 : 132.0, side = short ? 58.0 : 66.0;
    final later = answers.where((a) => a.sign == 'later').firstOrNull, rest = [for (final a in answers) if (a.sign != 'later') a];
    final one = rest.length <= 1;
    Widget hear(double size) => BigRound(size: size, sign: speaking ? BigSign.stop : BigSign.play, color: BigRoundPainter.red, label: hearLabel, onTap: onHear);
    Widget answer(KidAnswer a, double size) => BigRound(
          key: ValueKey(a.word),
          size: size,
          sign: BigSign.yes,
          glyph: a.face != null || a.sign == 'yes' ? null : a.sign,
          inside: a.face,
          color: BigRoundPainter.green,
          label: a.word,
          lit: one ? 1 : 0,
          onTap: a.tap,
        );
    return Semantics(
      liveRegion: true,
      label: says,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 0, 12, 10 + MediaQuery.viewPaddingOf(context).bottom),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          SizedBox(
            width: side,
            child: later != null
                ? BigRound(size: side, sign: BigSign.later, color: BigRoundPainter.sand, label: later.word, onTap: later.tap)
                : (undo == null ? null : Semantics(button: true, label: undoLabel, excludeSemantics: true, child: TapScale(onTap: undo!, child: SizedBox(height: side, child: Center(child: PageMark.eraser()))))),
          ),
          Expanded(
            child: Center(
              heightFactor: 1,
              child: one
                  ? (rest.isEmpty ? (hears ? hear(big) : SizedBox(height: side)) : answer(rest.single, big))
                  : Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [for (final a in rest) answer(a, math.min(big * 0.78, 300 / math.min(rest.length, 3)))]),
            ),
          ),
          SizedBox(width: side, child: rest.isEmpty || !hears ? null : hear(side)),
        ]),
      ),
    );
  }
}

/// The one thing a small child presses, as wide as the paper.
class WideWord extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const WideWord(this.label, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: TapScale(
          onTap: onTap,
          scale: 0.98,
          child: CustomPaint(
            painter: const _Wide(),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 54),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              alignment: Alignment.center,
              child: Text(label, textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: const Color(0xFFFFFBF0), fontWeight: FontWeight.w700, height: 1.25)),
            ),
          ),
        ),
      );
}

class _Wide extends CustomPainter {
  const _Wide();
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(14, 3)
      ..quadraticBezierTo(s.width / 2, 0, s.width - 14, 4)
      ..quadraticBezierTo(s.width - 2, 5, s.width - 2, 17)
      ..quadraticBezierTo(s.width - 4, s.height / 2, s.width - 2, s.height - 15)
      ..quadraticBezierTo(s.width - 3, s.height - 3, s.width - 16, s.height - 3)
      ..quadraticBezierTo(s.width / 2, s.height, 15, s.height - 4)
      ..quadraticBezierTo(2, s.height - 4, 3, s.height - 16)
      ..quadraticBezierTo(5, s.height / 2, 2, 15)
      ..quadraticBezierTo(2, 4, 14, 3)
      ..close();
    canvas
      ..drawPath(p, Paint()..color = const Color(0xFF4F9A93))
      ..save()
      ..clipPath(p);
    final pen = Paint()
      ..color = const Color(0x38FFFFFF)
      ..strokeWidth = 1.4;
    for (var x = -s.height; x < s.width; x += 7) {
      canvas.drawLine(Offset(x, s.height), Offset(x + s.height * 0.8, 0), pen);
    }
    canvas
      ..restore()
      ..drawPath(p, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = const Color(0xFF2F6B66));
  }

  @override
  bool shouldRepaint(_Wide old) => false;
}

/// A line of the day, with the ring that ticks it.
typedef DayLine = ({String key, String word, bool done, VoidCallback tap});

/// For whoever runs their own day: what is left of it on one slip, and a tick
/// for each.
class DaySlip extends StatelessWidget {
  final String title, clear;
  final List<DayLine> lines;
  final List<Widget> doing;
  const DaySlip({super.key, required this.title, required this.clear, required this.lines, required this.doing});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2A3350);
    return CustomPaint(
      painter: const SlipPaper(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: context.text.titleLarge?.copyWith(color: ink, height: 1.3)),
          if (lines.every((l) => l.done)) Padding(padding: const EdgeInsets.only(top: 2, bottom: 2), child: Text(clear, style: context.text.bodyLarge?.copyWith(color: const Color(0xFF5C5140), height: 1.45))),
          for (final l in lines)
            Semantics(
              button: true,
              checked: l.done,
              label: l.word,
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('line ${l.key}'),
                behavior: HitTestBehavior.opaque,
                onTap: l.tap,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 42),
                  child: Row(children: [
                    SizedBox.square(dimension: 25, child: CustomPaint(painter: _Ring(l.done))),
                    const SizedBox(width: 11),
                    Expanded(child: Text(l.word, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(color: l.done ? const Color(0xFF8A7F6C) : ink, height: 1.3, decoration: l.done ? TextDecoration.lineThrough : null, decorationColor: const Color(0xFF8A7F6C)))),
                  ]),
                ),
              ),
            ),
          if (doing.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Wrap(alignment: WrapAlignment.center, spacing: 14, children: doing)),
        ]),
      ),
    );
  }
}

class _Ring extends CustomPainter {
  final bool on;
  const _Ring(this.on);
  @override
  void paint(Canvas canvas, Size s) {
    final m = s.center(Offset.zero), r = s.width / 2 - 2;
    if (on) canvas.drawCircle(m, r, Paint()..color = const Color(0xFF3F7D62));
    canvas.drawArc(Rect.fromCircle(center: m, radius: r), 0.2, 6.1, false, Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.3
      ..color = on ? const Color(0xFF2C5E48) : const Color(0xFFB79A6A));
    if (on) {
      canvas.drawPath(
          Path()
            ..moveTo(m.dx - 5.5, m.dy + 0.5)
            ..lineTo(m.dx - 1.5, m.dy + 4.5)
            ..lineTo(m.dx + 6, m.dy - 4.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..strokeWidth = 2.6
            ..color = const Color(0xFFFFFBF0));
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.on != on;
}

/// A quiet word on a slip.
Widget kidWord(String s, VoidCallback onTap, {bool main = false}) =>
    InkWord(s, on: main, color: const Color(0xFF2F6B55), patch: main ? const Color(0xFF6BAA8A) : const Color(0xFFE9A93C), onTap: onTap);

/// Which ages meet the coach at their own list rather than being asked.
bool runsOwnDay(KidAge? a) => a == KidAge.big || a == KidAge.teen;
