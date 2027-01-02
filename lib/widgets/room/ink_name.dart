import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../illustrations/base.dart' show strokeP;

/// A name handwritten over the room, with a crayon line under it.
class InkName extends StatelessWidget {
  final String name;
  final bool next; // the one with the next thing to do
  const InkName(this.name, {super.key, this.next = false});

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xFFFFF8E6);
    final word = Text(
      name,
      maxLines: 1,
      style: TextStyle(
        fontFamily: AppLocalizations.of(context).isRtl ? 'Aref Ruqaa' : 'Caveat',
        fontSize: 25,
        height: 1.3,
        fontWeight: FontWeight.w700,
        color: const Color(0xFF2A3350),
        shadows: [for (final o in const [Offset(1.6, 0), Offset(-1.6, 0), Offset(0, 1.6), Offset(0, -1.6), Offset.zero]) Shadow(color: cream, offset: o, blurRadius: 3)],
      ),
    );
    return CustomPaint(painter: _NameLine(next), child: Padding(padding: const EdgeInsets.fromLTRB(6, 4, 6, 6), child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: word)));
  }
}

class _NameLine extends CustomPainter {
  final bool next;
  const _NameLine(this.next);

  @override
  void paint(Canvas canvas, Size s) => canvas.drawPath(
      Path()
        ..moveTo(s.width - 4, s.height - 6)
        ..quadraticBezierTo(s.width / 2, s.height, 4, s.height - 5),
      strokeP(next ? const Color(0xFFD9584F) : const Color(0xFFE9A93C), next ? 3.4 : 2.4));

  @override
  bool shouldRepaint(_NameLine old) => old.next != next;
}
