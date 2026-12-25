import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/vitality.dart';
import '../../providers/vitality_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../ui/cards.dart';
import '../ui/inputs.dart';

/// A quiet, optional body-care dashboard.
///
/// The values in this first version are entered by the person. This card does
/// not pretend to read HealthKit, Health Connect, steps, or sleep, and it never
/// turns a suggestion into an automatic training-plan change.
class VitalityCard extends ConsumerWidget {
  const VitalityCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final day = ref.watch(vitalityProvider);
    final controller = ref.read(vitalityProvider.notifier);
    final available = day.source == VitalityInputSource.manual;
    final suggestion = controller.suggestion;

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.gutter),
      child: SectionCard(
        title: l10n.get('vitalityTitle'),
        subtitle: l10n.get('vitalityHint'),
        emoji: '🌱',
        color: CategoryColors.fitness,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.get('vitalityLocalNote'),
              style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
            ),
            if (!available) ...[
              const SizedBox(height: AppSpace.md),
              Text(
                l10n.get('vitalityEmpty'),
                style: context.text.bodyMedium?.copyWith(color: p.ink),
              ),
              const SizedBox(height: AppSpace.sm),
              FilledButton.icon(
                onPressed: () => showVitalityEntry(context, ref),
                icon: const Doodle(Icons.edit_note_rounded),
                label: Text(l10n.get('vitalityAddManual')),
              ),
            ] else ...[
              const SizedBox(height: AppSpace.md),
              Wrap(
                spacing: AppSpace.md,
                runSpacing: AppSpace.sm,
                children: [
                  _Metric(label: l10n.get('vitalitySteps'), value: '${day.steps}'),
                  _Metric(label: l10n.get('vitalitySleep'), value: '${day.sleepMinutes}'),
                  _Metric(label: l10n.get('vitalityExercise'), value: '${day.exerciseMinutes}'),
                ],
              ),
              if (day.fasting) ...[
                const SizedBox(height: AppSpace.sm),
                Text(l10n.get('vitalityFastingOn'), style: context.text.labelMedium?.copyWith(color: p.muted)),
              ],
              const SizedBox(height: AppSpace.md),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpace.md),
                decoration: BoxDecoration(
                  color: CategoryColors.fitness.withValues(alpha: context.isDark ? 0.18 : 0.08),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.get(suggestion.titleKey),
                      style: context.text.titleMedium?.copyWith(color: p.ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.get(suggestion.bodyKey),
                      style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                l10n.get('vitalityStrengthNote'),
                style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
              ),
              const SizedBox(height: AppSpace.sm),
              Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: [
                  FilledButton.icon(
                    onPressed: () => showVitalityEntry(context, ref),
                    icon: const Doodle(Icons.edit_note_rounded),
                    label: Text(l10n.get('vitalityEdit')),
                  ),
                  TextButton.icon(
                    onPressed: () => controller.clear(),
                    icon: const Doodle(Icons.delete_outline_rounded),
                    label: Text(l10n.get('vitalityClear')),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  const _Metric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: context.text.titleLarge?.copyWith(color: p.ink)),
        Text(label, style: context.text.labelSmall?.copyWith(color: p.muted)),
      ],
    );
  }
}

Future<void> showVitalityEntry(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final current = ref.read(vitalityProvider);
  var steps = current.source == VitalityInputSource.manual ? current.steps : 0;
  var sleep = current.source == VitalityInputSource.manual ? current.sleepMinutes : 0;
  var exercise = current.source == VitalityInputSource.manual ? current.exerciseMinutes : 0;
  var fasting = current.fasting;
  final color = CategoryColors.fitness;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (context, setState) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.get('vitalityEntryTitle'), style: context.text.headlineSmall),
                const SizedBox(height: 8),
                Text(l10n.get('vitalityEntryHint'), style: context.text.bodySmall),
                const SizedBox(height: 16),
                _EntryRow(
                  label: l10n.get('vitalitySteps'),
                  child: NumberStepper(
                    value: steps,
                    max: 100000,
                    color: color,
                    onChanged: (value) => setState(() => steps = value),
                  ),
                ),
                _EntryRow(
                  label: l10n.get('vitalitySleepMinutes'),
                  child: NumberStepper(
                    value: sleep,
                    max: 1440,
                    color: color,
                    onChanged: (value) => setState(() => sleep = value),
                  ),
                ),
                _EntryRow(
                  label: l10n.get('vitalityExerciseMinutes'),
                  child: NumberStepper(
                    value: exercise,
                    max: 600,
                    color: color,
                    onChanged: (value) => setState(() => exercise = value),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.get('vitalityFasting')),
                  value: fasting,
                  onChanged: (value) => setState(() => fasting = value),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () async {
                    await ref.read(vitalityProvider.notifier).saveManual(
                          steps: steps,
                          sleepMinutes: sleep,
                          exerciseMinutes: exercise,
                          fasting: fasting,
                        );
                    if (context.mounted) Navigator.pop(context);
                  },
                  child: Text(l10n.get('save')),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _EntryRow extends StatelessWidget {
  final String label;
  final Widget child;
  const _EntryRow({required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: context.text.bodyMedium)),
          child,
        ],
      ),
    );
  }
}
