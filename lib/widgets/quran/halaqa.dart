import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'flag_picker.dart';
import 'flags.dart';

import '../../data/halaqa.dart';
import '../../data/quran/quran_text.dart' show arabicDigits;
import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';
import '../illustrations/base.dart' show fillP, strokeP;
import 'halaqa_room.dart';
import '../illustrations/room.dart' show HalaqaIconPainter;
import '../../logic/prayer_schedule.dart' show timeProvider;

const _seats = 12;
const _you = Color(0xFF4F8F6E), _ink = Color(0xFF5A4632), _rug = Color(0xFFE9D9B8);

/// A halaqa seen from above: a rug, a stand with the open mushaf in the middle,
/// and cushions all round. Those reading the same page sit on them; you sit at
/// the bottom, nearest whoever looks.
class HalaqaPainter extends CustomPainter {
  final int others;
  final double breathe; // 0 to 1, a slow rise and fall of the readers
  /// Those reading elsewhere. When nobody else is on your page, the empty
  /// cushions are left out and these show as small lights round the rug's
  /// edge, so sitting alone at night never looks like an empty room.
  final int elsewhere;
  const HalaqaPainter(this.others, {this.breathe = 0, this.elsewhere = 0});

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2, c = size.center(Offset.zero);
    canvas.drawCircle(c, r * 0.98, fillP(_rug));
    canvas.drawCircle(c, r * 0.98, strokeP(_ink.withValues(alpha: 0.35), r * 0.025));
    canvas.drawCircle(c, r * 0.86, strokeP(const Color(0xFFC9A57A).withValues(alpha: 0.7), r * 0.02));
    // the stand and the book open on it
    final stand = Path()
      ..moveTo(c.dx - r * 0.2, c.dy + r * 0.1)
      ..lineTo(c.dx, c.dy - r * 0.04)
      ..lineTo(c.dx + r * 0.2, c.dy + r * 0.1);
    canvas.drawPath(stand, strokeP(const Color(0xFF8A5A3B), r * 0.05)..strokeCap = StrokeCap.round);
    for (final side in const [-1.0, 1.0]) {
      final page = Path()
        ..moveTo(c.dx, c.dy - r * 0.02)
        ..quadraticBezierTo(c.dx + side * r * 0.1, c.dy - r * 0.12, c.dx + side * r * 0.21, c.dy - r * 0.06)
        ..lineTo(c.dx + side * r * 0.21, c.dy - r * 0.19)
        ..quadraticBezierTo(c.dx + side * r * 0.1, c.dy - r * 0.25, c.dx, c.dy - r * 0.15)
        ..close();
      canvas.drawPath(page, fillP(const Color(0xFFFFFBF2)));
      canvas.drawPath(page, strokeP(_ink.withValues(alpha: 0.6), r * 0.015));
    }
    canvas.drawLine(Offset(c.dx, c.dy - r * 0.15), Offset(c.dx, c.dy - r * 0.02), strokeP(const Color(0xFF4F8F6E), r * 0.02));

    final sat = math.min(others, _seats - 1);
    final alone = others == 0 && elsewhere > 0;
    if (alone) {
      final lights = math.min(elsewhere, 24);
      for (var i = 0; i < lights; i++) {
        // spread evenly round the rug, each glowing in its own time
        // round the rug, leaving clear the bottom, where you sit
        final a = math.pi / 2 + 0.7 + (i + 0.5) * (2 * math.pi - 1.4) / lights;
        final at = c + Offset(math.cos(a), math.sin(a)) * r * 0.76;
        final glow = 0.5 + 0.5 * math.sin((breathe + i / lights) * 2 * math.pi);
        canvas.drawCircle(at, r * 0.075, fillP(const Color(0xFFF2C66D).withValues(alpha: 0.3 * glow)));
        canvas.drawCircle(at, r * 0.03, fillP(const Color(0xFFE0A93E).withValues(alpha: 0.6 + 0.35 * glow)));
      }
    }
    // seats go round from yours, at the bottom, both ways, so a few fill the
    // circle evenly about you
    for (var i = 0; i < _seats; i++) {
      final a = math.pi / 2 + i * 2 * math.pi / _seats;
      final at = c + Offset(math.cos(a), math.sin(a)) * r * 0.64;
      final order = i == 0 ? 0 : (i <= _seats / 2 ? i * 2 - 1 : (_seats - i) * 2);
      final taken = i == 0 || order <= sat;
      if (alone && i != 0) continue;
      canvas.drawOval(Rect.fromCenter(center: at, width: r * 0.3, height: r * 0.26), fillP(i == 0 ? const Color(0xFFCFE3D4) : const Color(0xFFE7C6A0)));
      canvas.drawOval(Rect.fromCenter(center: at, width: r * 0.3, height: r * 0.26), strokeP(_ink.withValues(alpha: 0.3), r * 0.015));
      if (!taken) continue;
      // a reader from above: shoulders and a head, turned to the middle
      final lift = math.sin((breathe + i / _seats) * 2 * math.pi) * r * 0.008;
      final toward = Offset(c.dx - at.dx, c.dy - at.dy) / (r * 0.64);
      final body = i == 0 ? _you : const Color(0xFFB98B67);
      canvas.drawOval(Rect.fromCenter(center: at - toward * r * 0.02, width: r * 0.22 + lift, height: r * 0.16 + lift), fillP(body));
      canvas.drawCircle(at + toward * r * 0.05, r * 0.065 + lift * 0.5, fillP(i == 0 ? const Color(0xFFF7F3E8) : const Color(0xFF6B4A35)));
      canvas.drawCircle(at + toward * r * 0.05, r * 0.065 + lift * 0.5, strokeP(_ink.withValues(alpha: 0.45), r * 0.012));
    }
  }

  @override
  bool shouldRepaint(HalaqaPainter old) => old.others != others || old.breathe != breathe;
}

/// The small halaqa at the top of the mushaf: tap it to see who reads with you.
class HalaqaBadge extends ConsumerWidget {
  final int page;
  const HalaqaBadge({super.key, required this.page});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(halaqaProvider);
    final l10n = AppLocalizations.of(context);
    if (count == null) {
      // stepped out: a faint halaqa to sit back in
      if (halaqaOn || !ref.read(halaqaBackendProvider).signedIn) return const SizedBox.shrink();
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => ref.read(halaqaProvider.notifier).set(true, page),
        child: Opacity(
          opacity: 0.55,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox.square(dimension: 40, child: CustomPaint(painter: HalaqaIconPainter(0))),
            const SizedBox(width: 6),
            Text(l10n.get('halaqaJoin'), style: context.text.labelLarge?.copyWith(color: const Color(0xFF3B2A22))),
          ]),
        ),
      );
    }
    return Semantics(
      button: true,
      label: l10n.fmt('halaqaHere', {'n': count.here}),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showHalaqa(context),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          SizedBox.square(dimension: 52, child: CustomPaint(painter: HalaqaIconPainter(count.here + 1))),
          const SizedBox(width: 6),
          Text(count.here == 0 ? l10n.get('halaqaShort0') : l10n.fmt('halaqaShort', {'n': arabicOr(l10n, count.here)}),
              style: context.text.labelLarge?.copyWith(color: const Color(0xFF3B2A22))),
        ]),
      ),
    );
  }
}

String arabicOr(AppLocalizations l10n, int n) => l10n.isRtl ? arabicDigits(n) : '$n';

/// The halaqa, large: how many read the same page with you, and how many read
/// anywhere. No names and no messages, so nobody can be reached through it.
Future<void> showHalaqa(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFFFFFBF2),
      builder: (context) => const _HalaqaSheet(),
    );

class _HalaqaSheet extends ConsumerStatefulWidget {
  const _HalaqaSheet();
  @override
  ConsumerState<_HalaqaSheet> createState() => _HalaqaSheetState();
}

class _HalaqaSheetState extends ConsumerState<_HalaqaSheet> {

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = ref.watch(halaqaProvider) ?? const HalaqaCount();
    final p = context.palette;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.get('halaqaTitle'), style: context.text.headlineSmall?.copyWith(color: p.ink)),
          const SizedBox(height: 14),
          HalaqaWorldScene(here: count.here, elsewhere: count.everywhere, countries: count.countries, mine: halaqaCountry, width: math.min(MediaQuery.sizeOf(context).width - 40, 360), hour: ref.watch(timeProvider).hour),
          const SizedBox(height: 14),
          Text(count.here == 0 ? l10n.get('halaqaHere0') : count.here <= 2 ? l10n.get('halaqaHere${count.here}') : l10n.fmt('halaqaHere', {'n': arabicOr(l10n, count.here)}),
              textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: p.ink)),
          const SizedBox(height: 4),
          Text(l10n.fmt(count.here == 0 && count.everywhere > 0 ? 'halaqaWorldLights' : 'halaqaWorld', {'n': arabicOr(l10n, count.everywhere)}), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.muted)),
          const SizedBox(height: 12),
          Text(l10n.get('halaqaQuiet'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: () async {
              if (await showFlagPicker(context) && mounted) setState(() {});
            },
            icon: halaqaCountry == null ? const Icon(Icons.flag_outlined, size: 18) : HandFlag(halaqaCountry!, size: 16, tall: 20),
            label: Text(l10n.get(halaqaCountry == null ? 'flagPickShort' : 'flagChangeShort'), style: context.text.labelLarge?.copyWith(color: p.pen)),
          ),
          TextButton(
            onPressed: () {
              ref.read(halaqaProvider.notifier).set(false, 0);
              Navigator.pop(context);
            },
            child: Text(l10n.get('halaqaLeave'), style: context.text.labelLarge?.copyWith(color: p.muted)),
          ),
        ]),
      ),
    );
  }
}
