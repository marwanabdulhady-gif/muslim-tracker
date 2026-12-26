import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/gen_lookup.dart';
import '../../logic/health_source.dart';
import '../../logic/vitality.dart';
import '../../providers/health_source_provider.dart';
import '../../providers/vitality_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../share/share_sheet.dart' show AssistantHealthSheet;
import '../ui/cards.dart';
import '../ui/inputs.dart';

/// A quiet, optional body-care dashboard.
///
/// Values are typed by the person, or proposed by a native health reading
/// the person explicitly asked for and confirmed (see
/// logic/health_source.dart). This card never reads silently and never
/// turns a suggestion into an automatic training-plan change.
class VitalityCard extends ConsumerWidget {
  const VitalityCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.genL10n;
    final p = context.palette;
    final day = ref.watch(vitalityProvider);
    final controller = ref.read(vitalityProvider.notifier);
    final available = day.source != VitalityInputSource.unavailable;
    final suggestion = controller.suggestion;

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.gutter),
      child: SectionCard(
        title: l10n.vitalityTitle,
        subtitle: l10n.vitalityHint,
        emoji: '🌱',
        color: CategoryColors.fitness,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.vitalityLocalNote,
              style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
            ),
            if (!available) ...[
              const SizedBox(height: AppSpace.md),
              Text(
                l10n.vitalityEmpty,
                style: context.text.bodyMedium?.copyWith(color: p.ink),
              ),
              const SizedBox(height: AppSpace.sm),
              FilledButton.icon(
                onPressed: () => showVitalityEntry(context, ref),
                icon: const Doodle(Icons.edit_note_rounded),
                label: Text(l10n.vitalityAddManual),
              ),
              const SizedBox(height: AppSpace.sm),
              OutlinedButton.icon(
                onPressed: () => readPhoneHealth(context, ref),
                icon: const Doodle(Icons.favorite_border),
                label: Text(l10n.vitalityReadHealth),
              ),
            ] else ...[
              const SizedBox(height: AppSpace.md),
              Wrap(
                spacing: AppSpace.md,
                runSpacing: AppSpace.sm,
                children: [
                  _Metric(label: l10n.vitalitySteps, value: '${day.steps}'),
                  _Metric(label: l10n.vitalitySleep, value: '${day.sleepMinutes}'),
                  _Metric(label: l10n.vitalityExercise, value: '${day.exerciseMinutes}'),
                ],
              ),
              if (day.fasting) ...[
                const SizedBox(height: AppSpace.sm),
                Text(l10n.vitalityFastingOn, style: context.text.labelMedium?.copyWith(color: p.muted)),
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
                      VitalityCopy.title(suggestion, l10n: l10n),
                      style: context.text.titleMedium?.copyWith(color: p.ink),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      VitalityCopy.body(suggestion, l10n: l10n),
                      style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                l10n.vitalityStrengthNote,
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
                    label: Text(l10n.vitalityEdit),
                  ),
                  TextButton.icon(
                    onPressed: () => readPhoneHealth(context, ref),
                    icon: const Doodle(Icons.favorite_border),
                    label: Text(l10n.vitalityReadHealth),
                  ),
                  TextButton.icon(
                    onPressed: () => controller.clear(),
                    icon: const Doodle(Icons.delete_outline_rounded),
                    label: Text(l10n.vitalityClear),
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
  final l10n = context.genL10n;
  final current = ref.read(vitalityProvider);
  var steps = current.source != VitalityInputSource.unavailable ? current.steps : 0;
  var sleep = current.source != VitalityInputSource.unavailable ? current.sleepMinutes : 0;
  var exercise = current.source != VitalityInputSource.unavailable ? current.exerciseMinutes : 0;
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
                Text(l10n.vitalityEntryTitle, style: context.text.headlineSmall),
                const SizedBox(height: 8),
                Text(l10n.vitalityEntryHint, style: context.text.bodySmall),
                const SizedBox(height: 16),
                _EntryRow(
                  label: l10n.vitalitySteps,
                  child: NumberStepper(
                    value: steps,
                    max: 100000,
                    quickAdds: const [500, 1000],
                    editable: true,
                    color: color,
                    onChanged: (value) => setState(() => steps = value),
                  ),
                ),
                _EntryRow(
                  label: l10n.vitalitySleepMinutes,
                  child: NumberStepper(
                    value: sleep,
                    max: 1440,
                    quickAdds: const [30, 60],
                    editable: true,
                    color: color,
                    onChanged: (value) => setState(() => sleep = value),
                  ),
                ),
                _EntryRow(
                  label: l10n.vitalityExerciseMinutes,
                  child: NumberStepper(
                    value: exercise,
                    max: 600,
                    quickAdds: const [10, 30],
                    editable: true,
                    color: color,
                    onChanged: (value) => setState(() => exercise = value),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.vitalityFasting),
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
                  child: Text(l10n.save),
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

/// One explicit tap → availability/permission/read → the same confirmation
/// sheet an add-health link gets. Nothing is saved here; the sheet's
/// confirm button is the only write, with platform provenance.
Future<void> readPhoneHealth(BuildContext context, WidgetRef ref) async {
  final l10n = context.genL10n;
  final proposal = await proposeHealthReading(ref.read(healthSourceProvider),
      alreadySaved: ref.read(vitalityProvider));
  if (!context.mounted) return;
  switch (proposal.status) {
    case HealthProposalStatus.ready:
      if (proposal.isDuplicate) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.vitalityHealthUpToDate)),
        );
        return;
      }
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => AssistantHealthSheet(
          draft: proposal.draft!,
          source: VitalityInputSource.platform,
        ),
      );
    case HealthProposalStatus.permissionDenied:
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.vitalityHealthDenied)),
      );
    case HealthProposalStatus.empty:
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.vitalityHealthEmpty)),
      );
    case HealthProposalStatus.unavailable:
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.vitalityHealthUnavailable)),
      );
  }
}
