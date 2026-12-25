import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/recovery_engine.dart';
import '../../providers/recovery_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ui/motion.dart';
import 'recovery_history.dart';

/// Opens the recovery flow from the home screen's contextual actions.
///
/// The sheet is scroll-controlled because the app supports larger text. It has
/// no network call, no AI client, and no free-text input: a hard moment is not
/// something the app needs to send anywhere.
Future<void> showRecoverySheet(BuildContext context) {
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
          child: RecoverySheet(),
        ),
      ),
    ),
  );
}

class RecoverySheet extends ConsumerStatefulWidget {
  const RecoverySheet({super.key});

  @override
  ConsumerState<RecoverySheet> createState() => _RecoverySheetState();
}

class _RecoverySheetState extends ConsumerState<RecoverySheet> {
  @override
  void initState() {
    super.initState();
    // A closed sheet never leaves a half-finished interpretation on the next
    // opening. The completed event, if there was one, is already local.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(recoveryDraftProvider.notifier).reset();
    });
  }

  void _record() {
    final draft = ref.read(recoveryDraftProvider);
    final action = draft.actionKey;
    if (action == null || !recoveryActionKeys.contains(action)) return;
    final event = RecoveryEvent.fromDraft(draft, now: DateTime.now());
    ref.read(recoveryLogProvider.notifier).add(event);
    ref.read(recoveryDraftProvider.notifier).complete();
    HapticFeedback.selectionClick();
  }

  void _skipCause() {
    ref.read(recoveryDraftProvider.notifier).clearInterpretation();
    ref.read(recoveryDraftProvider.notifier).showAction();
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(recoveryDraftProvider);
    final l10n = AppLocalizations.of(context);
    final p = context.palette;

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
          l10n.get('recoveryOpen'),
          style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.get('recoveryOpenHint'),
          style: context.text.bodyMedium?.copyWith(color: p.muted),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.get('recoveryPrivate'),
          style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4),
        ),
        const SizedBox(height: 18),
        if (draft.step == RecoveryStep.containment) _containment(l10n),
        if (draft.step == RecoveryStep.cause) _cause(draft, l10n),
        if (draft.step == RecoveryStep.action) _action(draft, l10n),
        if (draft.step == RecoveryStep.done) _done(l10n),
      ],
    );
  }

  Widget _containment(AppLocalizations l10n) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.get('recoveryContainTitle'),
          style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.5),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.get('recoveryContainBody'),
          style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5),
        ),
        const SizedBox(height: 18),
        _primaryButton(
          l10n.get('recoveryContinue'),
          () => ref.read(recoveryDraftProvider.notifier).openCause(),
        ),
        const SizedBox(height: 4),
        _textAction(
          l10n.get('recoveryHistoryOpen'),
          () => showRecoveryHistorySheet(context),
        ),
      ],
    );
  }

  Widget _cause(RecoveryDraft draft, AppLocalizations l10n) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.get('recoveryCauseTitle'),
          style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.4),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.get('recoveryCauseBody'),
          style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4),
        ),
        const SizedBox(height: 14),
        for (final cause in RecoveryCause.values) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _RecoveryChoice(
              label: l10n.get(recoveryCauseLabelKey(cause)),
              selected: draft.cause == cause,
              onTap: () => ref.read(recoveryDraftProvider.notifier).chooseCause(cause),
            ),
          ),
        ],
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(top: 8),
          title: Text(
            l10n.get('recoveryOptionalTitle'),
            style: context.text.titleSmall?.copyWith(color: p.ink),
          ),
          subtitle: Text(
            l10n.get('recoveryOptionalHint'),
            style: context.text.labelMedium?.copyWith(color: p.muted),
          ),
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final obstacle in propheticObstacles)
                  _RecoveryChoice(
                    label: l10n.get(obstacle.labelKey),
                    selected: draft.obstacleTags.contains(obstacle.tag),
                    onTap: () => ref.read(recoveryDraftProvider.notifier).toggleObstacle(obstacle.tag),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final state in HaltState.values)
                  _RecoveryChoice(
                    label: l10n.get(haltLabelKey(state)),
                    selected: draft.halt.contains(state),
                    onTap: () => ref.read(recoveryDraftProvider.notifier).toggleHalt(state),
                  ),
              ],
            ),
            if (draft.obstacleTags.isNotEmpty || draft.halt.isNotEmpty) ...[
              const SizedBox(height: 8),
              _textAction(
                l10n.get('recoveryClear'),
                () => ref.read(recoveryDraftProvider.notifier).clearInterpretation(),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        _primaryButton(
          l10n.get('recoveryContinue'),
          () => ref.read(recoveryDraftProvider.notifier).showAction(),
        ),
        const SizedBox(height: 4),
        _textAction(l10n.get('recoverySkip'), _skipCause),
      ],
    );
  }

  Widget _action(RecoveryDraft draft, AppLocalizations l10n) {
    final p = context.palette;
    final action = draft.actionKey ?? 'recoveryActionWrite';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.get('recoveryActionTitle'),
          style: context.text.titleMedium?.copyWith(color: p.ink),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.get('recoveryActionBody'),
          style: context.text.bodyMedium?.copyWith(color: p.muted),
        ),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: p.highlighter,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: p.pen.withValues(alpha: 0.45)),
          ),
          child: Text(
            l10n.get(action),
            style: context.text.titleMedium?.copyWith(color: AppInk.on(p.highlighter), height: 1.5),
          ),
        ),
        const SizedBox(height: 16),
        _primaryButton(l10n.get('recoveryTakeStep'), _record),
        const SizedBox(height: 4),
        _textAction(
          l10n.get('recoveryChange'),
          () => ref.read(recoveryDraftProvider.notifier).back(),
        ),
      ],
    );
  }

  Widget _done(AppLocalizations l10n) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.get('recoveryDoneTitle'),
          style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.4),
        ),
        const SizedBox(height: 8),
        Text(
          l10n.get('recoveryDoneBody'),
          style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5),
        ),
        const SizedBox(height: 12),
        Text(
          l10n.get('recoveryPrivate'),
          style: context.text.labelMedium?.copyWith(color: p.muted),
        ),
        const SizedBox(height: 16),
        _primaryButton(
          l10n.get('recoveryClose'),
          () => Navigator.of(context).pop(),
        ),
        const SizedBox(height: 4),
        _textAction(
          l10n.get('recoveryHistoryOpen'),
          () => showRecoveryHistorySheet(context),
        ),
      ],
    );
  }

  Widget _primaryButton(String label, VoidCallback onTap) {
    final p = context.palette;
    return SizedBox(
      width: double.infinity,
      child: TapScale(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpace.touch),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(color: p.pen, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: context.text.labelLarge?.copyWith(color: AppInk.on(p.pen), fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }

  Widget _textAction(String label, VoidCallback onTap) {
    final p = context.palette;
    return SizedBox(
      width: double.infinity,
      height: AppSpace.touch,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: p.pen),
        child: Text(label, style: context.text.labelLarge),
      ),
    );
  }
}

/// A large, correctable choice. It is used for both the ordinary causes and the
/// optional obstacle/HALT labels, so every option remains a real tap target.
class _RecoveryChoice extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RecoveryChoice({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final surface = selected ? p.highlighter : p.cardAlt;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpace.touch),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: selected ? p.pen : p.border),
          ),
          child: Center(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: context.text.labelLarge?.copyWith(color: AppInk.on(surface)),
            ),
          ),
        ),
      ),
    );
  }
}
