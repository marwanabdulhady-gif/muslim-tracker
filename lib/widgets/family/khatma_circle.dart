import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/family/family.dart';
import '../../data/quran/quran_text.dart' show arabicDigits;
import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';
import '../illustrations/base.dart' show fillP, strokeP;
import '../journal/doodle_icons.dart' show EmojiGlyph;

const _ink = Color(0xFF5A4632), _rug = Color(0xFFE9D9B8), _read = Color(0xFF4F8F6E), _cushion = Color(0xFFE7C6A0);

/// The khatma as a halaqa: the rug, the mushaf on its stand in the middle, and
/// each one of the family or the friends on a cushion round it, with their
/// name and their part. You sit at the bottom. Places nobody has taken wait
/// with a dashed edge, to be filled by an invite.
class KhatmaCircle extends StatelessWidget {
  final FamilyState state;
  final VoidCallback? onInvite;
  const KhatmaCircle({super.key, required this.state, this.onInvite});

  static const size = 300.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final me = state.myId;
    // you first, so you sit at the bottom; then the others as they joined
    final people = [
      ...state.members.where((m) => m.userId == me),
      ...state.members.where((m) => m.userId != me),
    ];
    final seats = math.max(6, people.length + 1).clamp(6, 12);
    String n(int v) => l10n.isRtl ? arabicDigits(v) : '$v';
    const r = size / 2;
    return Semantics(
      container: true,
      label: l10n.fmt('khatmaCircleLabel', {'n': people.length}),
      child: SizedBox.square(
        dimension: size,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: CustomPaint(painter: _Rug(seats))),
          for (var i = 0; i < seats; i++)
            () {
              final a = math.pi / 2 + i * 2 * math.pi / seats;
              final at = const Offset(r, r) + Offset(math.cos(a), math.sin(a)) * r * 0.7;
              if (i >= people.length) {
                return Positioned(
                  left: at.dx - 34,
                  top: at.dy - 22,
                  width: 68,
                  child: Semantics(
                    button: onInvite != null,
                    label: l10n.get('khatmaSeatEmpty'),
                    child: GestureDetector(
                      onTap: onInvite,
                      behavior: HitTestBehavior.opaque,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.add_rounded, size: 20, color: p.muted.withValues(alpha: 0.7)),
                        Text(l10n.get('khatmaSeatEmpty'), textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted.withValues(alpha: 0.8), height: 1.1)),
                      ]),
                    ),
                  ),
                );
              }
              final m = people[i];
              final parts = state.khatma.takenBy(m.userId);
              final reading = parts.where((j) => state.khatma.of(j)?.done != true).toList();
              final done = parts.length - reading.length;
              final line = reading.isNotEmpty
                  ? l10n.fmt('khatmaSeatReading', {'n': n(reading.first)})
                  : done > 0
                      ? l10n.fmt('khatmaSeatDone', {'n': n(done)})
                      : l10n.get('khatmaSeatNone');
              return Positioned(
                left: at.dx - 40,
                top: at.dy - 26,
                width: 80,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: m.userId == me ? const Color(0xFFCFE3D4) : _cushion,
                      border: Border.all(color: reading.isNotEmpty ? _read : _ink.withValues(alpha: 0.35), width: reading.isNotEmpty ? 2 : 1.2),
                      boxShadow: reading.isNotEmpty ? [BoxShadow(color: const Color(0xFFF2C66D).withValues(alpha: 0.55), blurRadius: 10)] : null,
                    ),
                    child: EmojiGlyph(m.avatar, size: 22),
                  ),
                  const SizedBox(height: 2),
                  Text(m.userId == me ? l10n.get('khatmaSeatYou') : m.name,
                      maxLines: 1, overflow: TextOverflow.fade, softWrap: false, textAlign: TextAlign.center,
                      style: context.text.labelMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w700, height: 1.1)),
                  Text(line, textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: done > 0 && reading.isEmpty ? _read : p.muted, height: 1.1)),
                ]),
              );
            }(),
        ]),
      ),
    );
  }
}

/// The rug and the stand with the open mushaf, from above, as in the halaqa.
class _Rug extends CustomPainter {
  final int seats;
  const _Rug(this.seats);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2, c = size.center(Offset.zero);
    canvas.drawCircle(c, r * 0.98, fillP(_rug));
    canvas.drawCircle(c, r * 0.98, strokeP(_ink.withValues(alpha: 0.35), r * 0.02));
    canvas.drawCircle(c, r * 0.88, strokeP(const Color(0xFFC9A57A).withValues(alpha: 0.7), r * 0.016));
    // the stand and the book open on it
    final stand = Path()
      ..moveTo(c.dx - r * 0.16, c.dy + r * 0.08)
      ..lineTo(c.dx, c.dy - r * 0.03)
      ..lineTo(c.dx + r * 0.16, c.dy + r * 0.08);
    canvas.drawPath(stand, strokeP(const Color(0xFF8A5A3B), r * 0.04)..strokeCap = StrokeCap.round);
    for (final side in const [-1.0, 1.0]) {
      final page = Path()
        ..moveTo(c.dx, c.dy - r * 0.02)
        ..quadraticBezierTo(c.dx + side * r * 0.08, c.dy - r * 0.1, c.dx + side * r * 0.17, c.dy - r * 0.05)
        ..lineTo(c.dx + side * r * 0.17, c.dy - r * 0.16)
        ..quadraticBezierTo(c.dx + side * r * 0.08, c.dy - r * 0.21, c.dx, c.dy - r * 0.13)
        ..close();
      canvas.drawPath(page, fillP(const Color(0xFFFFFBF2)));
      canvas.drawPath(page, strokeP(_ink.withValues(alpha: 0.6), r * 0.012));
    }
    canvas.drawLine(Offset(c.dx, c.dy - r * 0.13), Offset(c.dx, c.dy - r * 0.02), strokeP(_read, r * 0.016));
    // an empty cushion, dashed, under each place nobody sits in yet: drawn
    // under every place, the taken ones are covered by their person
    for (var i = 0; i < seats; i++) {
      final a = math.pi / 2 + i * 2 * math.pi / seats;
      final at = c + Offset(math.cos(a), math.sin(a)) * r * 0.7 + const Offset(0, -6);
      final dash = strokeP(_ink.withValues(alpha: 0.28), 1.3);
      const steps = 14;
      for (var s = 0; s < steps; s += 2) {
        canvas.drawArc(Rect.fromCircle(center: at, radius: 21), s * 2 * math.pi / steps, math.pi / steps, false, dash);
      }
    }
  }

  @override
  bool shouldRepaint(_Rug old) => old.seats != seats;
}
