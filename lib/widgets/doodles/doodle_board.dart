import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/doodle.dart';
import '../../logic/ink.dart';
import '../illustrations/base.dart';
import '../room/page_marks.dart';
import '../ui/motion.dart';
import 'ink_paper.dart';

const doodlePaper = Color(0xFFFFFDF6);

/// The box of crayons. [simple] boxes hold the first five.
const crayons = [Color(0xFF2A3350), Color(0xFFD9584F), Color(0xFFE9A93C), Color(0xFF4E9A63), Color(0xFF3E7CB1), Color(0xFFDD7FA0), Color(0xFF8A68B5), Color(0xFF8E6242)];

/// A sheet to draw on with the crayons under it. The [simple] one is for small
/// hands: fewer and thicker crayons, an eraser, and nothing to read.
class DoodleBoard extends StatelessWidget {
  final InkPen pen;
  final bool simple;
  const DoodleBoard({super.key, required this.pen, this.simple = false});

  static const thin = 11.0, thick = 28.0, broad = 40.0;

  /// A pen that starts with the first crayon.
  static InkPen fresh({List<InkStroke> strokes = const [], bool simple = false}) => InkPen(strokes: strokes, color: crayons[simple ? 4 : 0], width: simple ? broad : thin);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(
        builder: (context, box) => DecoratedBox(
          decoration: const BoxDecoration(color: doodlePaper, boxShadow: [BoxShadow(color: Color(0x33402A10), blurRadius: 10, offset: Offset(1, 4))]),
          child: InkPaper(pen: pen, height: box.maxWidth * Drawing.shape, label: l10n.get('boardHint')),
        ),
      ),
      const SizedBox(height: 12),
      ListenableBuilder(
        listenable: pen,
        builder: (context, _) => Column(children: [
          Row(children: [
            for (final (i, c) in crayons.take(simple ? 5 : crayons.length).indexed)
              Expanded(child: _Tool(label: l10n.fmt('boardColour', {'n': '${i + 1}'}), on: !pen.rubbing && pen.color == c, onTap: () => pen.hold(color: c), child: _crayon(c, up: !pen.rubbing && pen.color == c, broad: simple))),
          ]),
          const SizedBox(height: 2),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            if (!simple)
              for (final w in const [thin, thick])
                _Tool(label: l10n.get(w == thin ? 'boardThin' : 'boardThick'), on: !pen.rubbing && pen.width == w, onTap: () => pen.hold(width: w), child: _line(w, pen.color, on: !pen.rubbing && pen.width == w)),
            _Tool(label: l10n.get('boardRubber'), on: pen.rubbing, onTap: pen.rub, child: Transform.scale(scale: pen.rubbing ? 1.3 : 1.05, child: PageMark.eraser())),
            _Tool(label: l10n.get('boardUndo'), onTap: pen.canUndo ? pen.undo : null, child: Opacity(opacity: pen.canUndo ? 1 : 0.35, child: _back())),
          ]),
        ]),
      ),
    ]);
  }

  static Widget _crayon(Color color, {required bool up, required bool broad}) => PageMark(Size(38, broad ? 76 : 62), now: (color, up), (c, s, dark) {
        final w = broad ? 13.0 : 9.0, x = s.width / 2, top = up ? 3.0 : 15.0;
        c
          ..save()
          ..clipRect(Offset.zero & s)
          ..drawPath(_poly([Offset(x - w, top + 17), Offset(x + w, top + 17), Offset(x + w, s.height + 8), Offset(x - w, s.height + 8)]), fillP(color))
          ..drawPath(_poly([Offset(x - w * 0.36, top), Offset(x + w * 0.36, top), Offset(x + w * 0.8, top + 17), Offset(x - w * 0.8, top + 17)]), fillP(Color.lerp(color, Colors.black, 0.18)!))
          ..drawPath(_poly([Offset(x - w, top + 24), Offset(x + w, top + 24), Offset(x + w, top + 28), Offset(x - w, top + 28)]), fillP(const Color(0x66FFFDF6)))
          ..restore();
      });

  static Widget _line(double width, Color color, {required bool on}) => PageMark(const Size(56, 40), now: (width, color, on), (c, s, dark) {
        c.drawPath(
            Path()
              ..moveTo(9, 25)
              ..cubicTo(20, 6, 34, 36, 47, 15),
            strokeP(on ? color : color.withValues(alpha: 0.4), width == thin ? 3 : 9));
      });

  static Widget _back() => PageMark(const Size(44, 40), (c, s, dark) {
        final pen = strokeP(dark ? const Color(0xFFF2D9A8) : const Color(0xFF6B4A36), 2.6);
        c
          ..drawPath(
              Path()
                ..moveTo(9, 17)
                ..cubicTo(22, 6, 38, 14, 34, 25)
                ..quadraticBezierTo(31, 33, 20, 31),
              pen)
          ..drawPath(
              Path()
                ..moveTo(15, 8)
                ..lineTo(8, 17)
                ..lineTo(18, 22),
              pen);
      });
}

Path _poly(List<Offset> points) => Path()..addPolygon(points, true);

class _Tool extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;
  final Widget child;
  const _Tool({required this.label, this.on = false, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        enabled: onTap != null,
        selected: on,
        label: label,
        excludeSemantics: true,
        child: TapScale(
          onTap: onTap == null
              ? null
              : () {
                  HapticFeedback.selectionClick();
                  onTap!();
                },
          child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 48, minWidth: 48), child: Center(widthFactor: 1, heightFactor: 1, child: child)),
        ),
      );
}
