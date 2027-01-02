import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';
import '../ui/crayon.dart' show SwashPainter;

/// When to go to bed to wake for fajr rested: sleep goes in cycles of about
/// an hour and a half, and waking between them is easy. Four to six of them,
/// and a quarter of an hour to fall asleep.
class SleepCycles extends ConsumerWidget {
  final Color color;
  const SleepCycles({super.key, required this.color});

  static const cycle = Duration(minutes: 90), settle = Duration(minutes: 15);

  /// The times to lie down for [wake], longest night first.
  static List<(int, DateTime)> bedtimes(DateTime wake) => [for (final n in const [6, 5, 4]) (n, wake.subtract(cycle * n + settle))];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider);
    final p = context.palette;
    // a little before fajr, to wake with time for wudu
    final wake = ref.watch(scheduleProvider).nextFajr.subtract(const Duration(minutes: 20));
    String clock(DateTime t) => MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(t), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
    return SketchBorder(
      color: color,
      seed: 61,
      fill: color.withValues(alpha: 0.06),
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.fmt('sleepWake', {'t': clock(wake)}, her: her), style: context.text.titleMedium?.copyWith(color: p.ink)),
        const SizedBox(height: 8),
        for (final (n, at) in bedtimes(wake))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              // the middle one, which suits most nights, is coloured over
              CustomPaint(
                painter: n == 5 ? SwashPainter(color.withValues(alpha: 0.22), seed: 5, rtl: l10n.isRtl) : null,
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: Text(clock(at), style: context.text.titleLarge?.copyWith(color: n == 5 ? color : p.ink, fontWeight: n == 5 ? FontWeight.w800 : FontWeight.w600))),
              ),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.fmt('sleepCycles', {'n': n, 'h': (n * 1.5).toStringAsFixed(n.isEven ? 0 : 1)}), style: context.text.labelLarge?.copyWith(color: p.muted))),
            ]),
          ),
        const SizedBox(height: 6),
        Text(l10n.get('sleepTip', her: her), style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4)),
      ]),
    );
  }
}
