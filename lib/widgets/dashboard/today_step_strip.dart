import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';

/// Grandmother test: the day's main step as one big button.
/// Home → this card → done = two taps from a cold start, no scrolling.
class TodayStepStrip extends ConsumerWidget {
  const TodayStepStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final data = ref.watch(dailyEntryProvider);
    final text = data.mainTask.trim();
    if (text.isEmpty) return const SizedBox.shrink();
    final done = data.mainTaskCompleted;

    return SketchBorder(
      color: done ? p.pen : p.accent,
      width: 1.6,
      seed: 21,
      fill: done ? p.highlighter.withValues(alpha: 0.35) : p.card,
      child: Semantics(
        button: true,
        label: done ? l10n.get('todayStepDone') : '${l10n.get('todayStepTitle')}: $text',
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            HapticFeedback.selectionClick();
            ref.read(dailyEntryProvider.notifier).updateMainTaskCompleted(!done);
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(
                    done ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                    size: 32,
                    color: done ? p.pen : p.ink,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          done ? l10n.get('todayStepDone') : l10n.get('todayStepTitle'),
                          style: context.text.labelLarge?.copyWith(color: p.muted),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          text,
                          style: context.text.titleLarge?.copyWith(
                            color: p.ink,
                            decoration: done ? TextDecoration.lineThrough : TextDecoration.none,
                          ),
                        ),
                        if (!done)
                          Text(
                            l10n.get('todayStepTap'),
                            style: context.text.bodyMedium?.copyWith(color: p.pen, fontWeight: FontWeight.w700),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
