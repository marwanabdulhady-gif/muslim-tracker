import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';

/// The notebook's cover, turning on its spine. [open] runs from 0 (shut) to 1.
class TurningCover extends StatelessWidget {
  final Animation<double> open;
  final String name;
  final VoidCallback onTap;
  const TurningCover({super.key, required this.open, required this.name, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl; // the spine is where reading begins
    return AnimatedBuilder(
      animation: open,
      builder: (context, child) => open.value > 0.62
          ? const SizedBox.expand()
          : Transform(
              alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0011)
                ..rotateY((rtl ? -1 : 1) * Curves.easeInOutCubic.transform(open.value) * math.pi * 0.66),
              child: child,
            ),
      child: GestureDetector(onTap: onTap, child: CoverFace(name)),
    );
  }
}

/// The cover: its title, and whose notebook it is. [field] stands where the
/// name goes, for writing it there.
class CoverFace extends StatelessWidget {
  final String name;
  final Widget? field;
  const CoverFace(this.name, {super.key, this.field});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: context.palette.heroGradient)),
        child: CustomPaint(
          painter: _StitchPainter(Directionality.of(context) == TextDirection.rtl),
          child: Center(
            child: Container(
              width: 238,
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 20),
              decoration: BoxDecoration(
                color: const Color(0xFFFBF4E4),
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 6))],
              ),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                FittedBox(fit: BoxFit.scaleDown, child: Text(AppLocalizations.of(context).get('roomCover'), style: context.text.displayMedium?.copyWith(color: const Color(0xFF1E3352), height: 1.3, fontSize: 50))),
                const SizedBox(height: 6),
                Container(height: 2, width: 120, color: const Color(0xFFE06262)),
                if (field case final field?) ...[
                  const SizedBox(height: 6),
                  field,
                ] else if (name.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleLarge?.copyWith(color: const Color(0xFF7A6B54))),
                ],
              ]),
            ),
          ),
        ),
      );
}

class _StitchPainter extends CustomPainter {
  final bool rtl;
  const _StitchPainter(this.rtl);

  @override
  void paint(Canvas c, Size s) {
    if (!rtl) {
      c.translate(s.width, 0);
      c.scale(-1, 1);
    }
    final stitch = Paint()
      ..color = const Color(0x99FBF4E4)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var y = 20.0; y < s.height - 20; y += 13) {
      c.drawLine(Offset(16, y), Offset(16, y + 7), stitch);
    }
    for (var x = 16.0; x < s.width - 40; x += 13) {
      c.drawLine(Offset(x, 18), Offset(x + 7, 18), stitch);
      c.drawLine(Offset(x, s.height - 18), Offset(x + 7, s.height - 18), stitch);
    }
    c.drawRect(Rect.fromLTRB(s.width - 26, 0, s.width, s.height), Paint()..color = const Color(0x33000000)); // the spine
    c.drawRect(Rect.fromLTRB(44, 0, 53, s.height), Paint()..color = const Color(0xFFB9813A)); // the band that keeps it shut
  }

  @override
  bool shouldRepaint(_StitchPainter old) => old.rtl != rtl;
}
