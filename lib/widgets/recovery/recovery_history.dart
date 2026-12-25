import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/recovery_engine.dart';
import '../../providers/recovery_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';

/// Opens the local recovery history without changing the current draft.
///
/// The history contains only dates, labels explicitly chosen by the person,
/// and their selected action. It has no note, location, AI, or network path.
Future<void> showRecoveryHistorySheet(BuildContext context) {
  final p = context.palette;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
    ),
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        child: const Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: RecoveryHistorySheet(),
        ),
      ),
    ),
  );
}

class RecoveryHistorySheet extends ConsumerWidget {
  const RecoveryHistorySheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final localizations = MaterialLocalizations.of(context);
    final events = ref.watch(recoveryLogProvider).events;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(color: p.border, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        Text(
          l10n.get('recoveryHistoryTitle'),
          style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.get('recoveryHistoryPrivate'),
          style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4),
        ),
        const SizedBox(height: 16),
        if (events.isEmpty)
          Text(
            l10n.get('recoveryHistoryEmpty'),
            style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5),
          )
        else ...[
          for (final event in events) ...[
            _RecoveryHistoryEvent(
              event: event,
              when: '${localizations.formatMediumDate(event.at)} · '
                  '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(event.at))}',
            ),
            const SizedBox(height: 10),
          ],
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => _confirmClear(context, ref),
              child: Text(l10n.get('recoveryHistoryClear')),
            ),
          ),
        ],
        const SizedBox(height: 4),
        SizedBox(
          width: double.infinity,
          height: AppSpace.touch,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(l10n.get('recoveryBack')),
          ),
        ),
      ],
    );
  }
}

class _RecoveryHistoryEvent extends ConsumerWidget {
  final RecoveryEvent event;
  final String when;

  const _RecoveryHistoryEvent({required this.event, required this.when});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final labels = <String>[
      for (final obstacle in propheticObstacles)
        if (event.obstacleTags.contains(obstacle.tag)) l10n.get(obstacle.labelKey),
      for (final state in HaltState.values)
        if (event.halt.contains(state)) l10n.get(haltLabelKey(state)),
    ];
    final cause = event.cause;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: p.cardAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            when,
            style: context.text.labelMedium?.copyWith(color: p.muted),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.get(event.actionKey),
            style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.5),
          ),
          if (cause != null) ...[
            const SizedBox(height: 6),
            Text(
              '${l10n.get('recoveryHistoryCause')}: ${l10n.get(recoveryCauseLabelKey(cause))}',
              style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
            ),
          ],
          if (labels.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '${l10n.get('recoveryHistoryLabels')}: ${labels.join(' · ')}',
              style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5),
            ),
          ],
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: () => _confirmRemove(context, ref, event),
              child: Text(l10n.get('recoveryHistoryRemove')),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _confirmRemove(BuildContext context, WidgetRef ref, RecoveryEvent event) async {
  final l10n = AppLocalizations.of(context);
  final controller = ref.read(recoveryLogProvider.notifier);
  final navigator = Navigator.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(l10n.get('recoveryHistoryRemoveTitle')),
      content: Text(l10n.get('recoveryHistoryRemoveBody')),
      actions: [
        TextButton(
          onPressed: () => navigator.pop(false),
          child: Text(l10n.get('cancel')),
        ),
        FilledButton(
          onPressed: () => navigator.pop(true),
          child: Text(l10n.get('recoveryHistoryRemove')),
        ),
      ],
    ),
  );
  if (confirmed == true) controller.remove(event.id);
}

Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final controller = ref.read(recoveryLogProvider.notifier);
  final navigator = Navigator.of(context);
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(l10n.get('recoveryHistoryClearTitle')),
      content: Text(l10n.get('recoveryHistoryClearBody')),
      actions: [
        TextButton(
          onPressed: () => navigator.pop(false),
          child: Text(l10n.get('cancel')),
        ),
        FilledButton(
          onPressed: () => navigator.pop(true),
          child: Text(l10n.get('recoveryHistoryClear')),
        ),
      ],
    ),
  );
  if (confirmed == true) controller.clear();
}
