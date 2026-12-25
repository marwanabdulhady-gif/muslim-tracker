import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/fatigue_mode.dart';
import '../../providers/app_providers.dart';
import '../../providers/fatigue_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../ui/motion.dart';

/// «اليوم صعب؟» — on the home screen, not in settings.
///
/// The brief is explicit about this and the research reference explains why:
/// Habitica hid the switch that stops the damage inside its settings, and its
/// own reviewers named that as the reason people abandoned it. A control that
/// exists to be pressed on the worst day has to be reachable on the worst day,
/// and nobody opens a settings tree on their worst day.
///
/// So this is a single quiet row under the header. When it is off it is one
/// line and one tap. When it is on it says how long it has left and offers the
/// way out in the same breath — because a mode with no visible exit is a trap,
/// however kindly it was meant.
///
/// The wording never says «وضع الطوارئ» or anything clinical. It asks a plain
/// question and answers it plainly.
class FatigueCard extends ConsumerWidget {
  const FatigueCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(fatigueProvider);
    final plan = ref.watch(fatiguePlanProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final ar = lang == 'ar';
    final p = context.palette;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, AppSpace.sm, AppSpace.gutterEnd, 0),
      child: plan.active ? _On(mode: mode, ar: ar) : _Off(ar: ar, muted: p.muted),
    );
  }
}

/// Resting state: one question, one tap, no explanation.
class _Off extends ConsumerWidget {
  final bool ar;
  final Color muted;
  const _Off({required this.ar, required this.muted});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return TapScale(
      onTap: () {
        HapticFeedback.selectionClick();
        ref.read(fatigueProvider.notifier).start();
      },
      child: Container(
        constraints: const BoxConstraints(minHeight: AppSpace.touch),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
        child: Row(
          children: [
            Doodle(Icons.spa_outlined, size: 20, color: muted),
            const SizedBox(width: AppSpace.sm),
            Expanded(
              child: Text(
                AppLocalizations.of(context).get('fatigueAsk'),
                style: context.text.bodyMedium?.copyWith(color: muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// While it is on: what changed, when it ends, and how to end it early.
class _On extends ConsumerWidget {
  final FatigueMode mode;
  final bool ar;
  const _On({required this.mode, required this.ar});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final left = mode.daysLeft(DateTime.now());
    const color = CategoryColors.evening;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md),
      decoration: BoxDecoration(
        color: color.withValues(alpha: context.isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text('🌿', style: TextStyle(fontSize: 18)),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  FatigueCopy.headline(mode.reason, ar: ar),
                  style: context.text.titleMedium?.copyWith(color: p.pen),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            FatigueCopy.body(ar: ar),
            style: context.text.bodySmall?.copyWith(color: p.ink, height: 1.6),
          ),
          const SizedBox(height: AppSpace.sm),
          Row(
            children: [
              Expanded(
                child: Text(
                  left > 0 ? l10n.fmt('fatigueEndsIn', {'n': '$left'}) : l10n.get('fatigueOnNow'),
                  style: context.text.labelMedium?.copyWith(color: p.muted),
                ),
              ),
              TapScale(
                onTap: () {
                  HapticFeedback.lightImpact();
                  ref.read(fatigueProvider.notifier).stop();
                },
                child: Container(
                  constraints: const BoxConstraints(minHeight: AppSpace.touchCompact),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                  child: Text(
                    l10n.get('fatigueEndNow'),
                    style: context.text.labelLarge?.copyWith(color: p.pen),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
