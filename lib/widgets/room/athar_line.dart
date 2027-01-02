import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/app_providers.dart';
import '../../providers/athar_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/base.dart';
import '../revelation/mint_note.dart' show noteHand;
import '../ui/motion.dart';
import 'notebook.dart' show NotebookInk;
import 'page_marks.dart';

/// The four small marks, in pencil until coloured in, like the lanterns and
/// the glasses of the day's page.
PageMark atharMark(Athar a, {bool on = false, double size = 46}) => PageMark(Size.square(size), now: (a, on), (c, s, dark) {
      final k = s.width / 46;
      c
        ..save()
        ..scale(k);
      final pen = strokeP(on ? (dark ? const Color(0xFFF2D9A8) : const Color(0xFF6B4A2A)) : (dark ? const Color(0xFF9A9080) : const Color(0xFF9A8E80)), 1.7);
      void fill(Path p, Color col) {
        if (on) c.drawPath(p, fillP(col));
        c.drawPath(p, pen);
      }

      switch (a) {
        case Athar.money:
          // an open hand, and a heart over it
          final palm = Path()
            ..moveTo(5, 31)
            ..quadraticBezierTo(12, 26, 19, 29)
            ..quadraticBezierTo(24, 31, 29, 30)
            ..quadraticBezierTo(33, 30, 31, 33)
            ..lineTo(23, 34.5)
            ..moveTo(31, 32.5)
            ..quadraticBezierTo(37, 29, 41, 26.5)
            ..quadraticBezierTo(44, 26, 42, 29)
            ..quadraticBezierTo(34, 38, 26, 40)
            ..quadraticBezierTo(15, 41, 5, 38);
          if (on) {
            c.drawPath(
                Path()
                  ..moveTo(5, 31)
                  ..quadraticBezierTo(12, 26, 19, 29)
                  ..quadraticBezierTo(24, 31, 29, 30)
                  ..lineTo(31, 33)
                  ..quadraticBezierTo(37, 29, 42, 27)
                  ..quadraticBezierTo(34, 38, 26, 40)
                  ..quadraticBezierTo(15, 41, 5, 38)
                  ..close(),
                fillP(const Color(0xFFE2B48C)));
          }
          c.drawPath(palm, pen);
          final heart = Path()
            ..moveTo(24, 22)
            ..cubicTo(12, 14, 17, 5, 24, 10.5)
            ..cubicTo(31, 5, 36, 14, 24, 22)
            ..close();
          fill(heart, const Color(0xFFD9636A));
        case Athar.show:
          // a signpost
          c.drawLine(const Offset(22, 8), const Offset(22, 41), pen);
          fill(Path()..addPolygon(const [Offset(38, 11), Offset(13, 11), Offset(6, 16.5), Offset(13, 22), Offset(38, 22)], true), const Color(0xFFE9B45A));
          c
            ..drawLine(const Offset(15, 16.5), const Offset(31, 16.5), pen)
            ..drawLine(const Offset(14, 41), const Offset(31, 41), pen);
        case Athar.ask:
          // a glass of tea, hot, with someone
          fill(
              Path()
                ..moveTo(12, 18)
                ..lineTo(31, 18)
                ..lineTo(28.5, 37)
                ..quadraticBezierTo(21.5, 39.5, 14.5, 37)
                ..close(),
              const Color(0xFFC9764D));
          c
            ..drawArc(const Rect.fromLTWH(26, 21, 11, 11), -math.pi / 2, math.pi, false, pen)
            ..drawLine(const Offset(9, 41), const Offset(34, 41), pen);
          for (final x in const [17.5, 25.5]) {
            c.drawPath(
                Path()
                  ..moveTo(x, 14)
                  ..quadraticBezierTo(x - 3, 10.5, x, 8)
                  ..quadraticBezierTo(x + 2.4, 6, x, 3.5),
                pen);
          }
        case Athar.dhikr:
          // prayer beads
          const n = 13;
          for (var i = 0; i < n; i++) {
            final t = -math.pi / 2 + 0.42 + i * (2 * math.pi - 0.84) / (n - 1);
            final at = Offset(23 + math.cos(t) * 13.5, 20 + math.sin(t) * 13.5);
            fill(Path()..addOval(Rect.fromCircle(center: at, radius: 2.9)), const Color(0xFF6BA58B));
          }
          fill(Path()..addOval(Rect.fromCenter(center: const Offset(23, 6.5), width: 6, height: 7.5)), const Color(0xFFE2AC48));
          c.drawLine(const Offset(23, 10.5), const Offset(23, 15), pen);
      }
      c.restore();
    });

/// "The trace of today": one quiet line under the day's glasses. A tap opens
/// its four marks, and the one chosen is coloured in. No amount, no count, and
/// a day without one says nothing.
class AtharLine extends ConsumerStatefulWidget {
  const AtharLine({super.key});

  @override
  ConsumerState<AtharLine> createState() => _AtharLineState();
}

class _AtharLineState extends ConsumerState<AtharLine> {
  bool _open = false;
  String? _thanked; // the day something was just left in, for the coach's word

  void _tap(Athar a, String day, bool known) {
    HapticFeedback.lightImpact();
    if (known) {
      // it's written where it was done, and is taken back there
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('atharFrom_${a.name}')), duration: const Duration(seconds: 3)));
      return;
    }
    final adds = !(ref.read(atharProvider)[day]?.contains(a) ?? false);
    ref.read(atharProvider.notifier).toggle(day, a);
    if (adds) PaperSounds.play(PaperSound.check);
    setState(() {
      _open = !adds;
      _thanked = adds ? day : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), date = ref.watch(currentDateProvider), day = dayKey(date), today = DateUtils.isSameDay(date, ref.watch(timeProvider));
    final own = ref.watch(atharProvider)[day] ?? const <Athar>{}, known = ref.watch(atharKnownProvider);
    final on = [
      for (final a in Athar.values)
        if (own.contains(a) || known.contains(a)) a,
    ];
    final text = on.isEmpty ? l10n.get(today ? 'atharToday' : 'atharTitle') : [for (final a in on) l10n.get('athar_${a.name}')].join(l10n.isRtl ? '، ' : ', ');
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final marks = !_open
        ? const SizedBox(width: double.infinity)
        : Padding(
            padding: const EdgeInsets.fromLTRB(2, 2, 2, 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final a in Athar.values)
                Expanded(
                  child: Semantics(
                    button: true,
                    checked: on.contains(a),
                    label: l10n.get('athar_${a.name}'),
                    excludeSemantics: true,
                    child: TapScale(
                      onTap: () => _tap(a, day, known.contains(a) && !own.contains(a)),
                      child: Column(children: [
                        atharMark(a, on: on.contains(a)),
                        const SizedBox(height: 2),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.get('athar_${a.name}'), style: context.text.labelLarge?.copyWith(color: context.myInk, fontWeight: FontWeight.w600, height: 1.3, fontSize: 13))),
                        ),
                      ]),
                    ),
                  ),
                ),
            ]),
          );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Semantics(
        button: true,
        expanded: _open,
        label: on.isEmpty ? text : '${l10n.get('atharTitle')}: $text',
        excludeSemantics: true,
        child: TapScale(
          scale: 0.98,
          onTap: () {
            HapticFeedback.selectionClick();
            setState(() => _open = !_open);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(children: [
              const SizedBox(width: 6),
              atharMark(on.firstOrNull ?? Athar.money, on: on.isNotEmpty, size: 38),
              const SizedBox(width: 8),
              Expanded(child: Text(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: noteHand(context, size: 21, color: on.isEmpty ? context.pencil : context.myInk))),
              Icon(_open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: context.pencil.withValues(alpha: 0.8), size: 22),
              const SizedBox(width: 6),
            ]),
          ),
        ),
      ),
      // with no motion asked for there is nothing to animate, and a size that
      // changes in no time at all breaks the page's layout
      if (!still)
        AnimatedSize(duration: AppMotion.medium, curve: AppMotion.emphasized, alignment: Alignment.topCenter, child: marks)
      else
        marks,
      if (_thanked == day && !_open && own.isNotEmpty)
        Padding(
          padding: const EdgeInsetsDirectional.only(start: 52, bottom: 6),
          child: Handwritten(l10n.get('atharThanks'), color: context.coachInk, size: 19, writes: true),
        ),
    ]);
  }
}
