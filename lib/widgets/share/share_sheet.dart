import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/expenses.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ai_deep_link.dart';
import '../../logic/vitality.dart' show VitalityInputSource;
import '../../logic/bank_sms.dart' show learnedCategoryFor;
import '../../logic/shared_text.dart';
import '../../providers/app_providers.dart';
import '../../providers/vitality_provider.dart';
import '../../services/share_receiver.dart';

/// Listens for text shared from other apps and offers ONE obvious action:
/// bank message → record the expense, anything else → add to today's tasks.
/// The user confirms; nothing is saved silently, and one-time codes are
/// stripped by classifySharedText before anything is shown or stored.
class ShareReceiverHost extends ConsumerStatefulWidget {
  final Widget child;
  const ShareReceiverHost({super.key, required this.child});

  @override
  ConsumerState<ShareReceiverHost> createState() => _ShareReceiverHostState();
}

class _ShareReceiverHostState extends ConsumerState<ShareReceiverHost> {
  StreamSubscription<String>? _sub;
  bool _showing = false;

  @override
  void initState() {
    super.initState();
    if (!ShareReceiver.supported) return;
    _sub = ShareReceiver.stream.listen(_offer);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final text = await ShareReceiver.initial();
      if (text != null && mounted) _offer(text);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  Future<void> _offer(String raw) async {
    if (_showing || !mounted) return;
    final draft = AssistantDeepLink.parse(Uri.tryParse(raw.trim()) ?? Uri());
    if (draft != null) {
      _showing = true;
      try {
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (_) => AssistantExpenseSheet(draft: draft),
        );
      } finally {
        _showing = false;
      }
      return;
    }
    final health = AssistantDeepLink.parseHealth(Uri.tryParse(raw.trim()) ?? Uri());
    if (health != null) {
      _showing = true;
      try {
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (_) => AssistantHealthSheet(draft: health),
        );
      } finally {
        _showing = false;
      }
      return;
    }
    final bankText =
        AssistantDeepLink.parseBankMessage(Uri.tryParse(raw.trim()) ?? Uri());
    if (bankText != null) {
      final sharedBank = classifySharedText(bankText);
      if (sharedBank.safeText.isEmpty) return;
      _showing = true;
      try {
        await showModalBottomSheet<void>(
          context: context,
          showDragHandle: true,
          builder: (_) => ShareConfirmSheet(shared: sharedBank),
        );
      } finally {
        _showing = false;
      }
      return;
    }
    final task = AssistantDeepLink.parseTask(Uri.tryParse(raw.trim()) ?? Uri());
    final shared = task != null
        ? SharedText(SharedKind.note, stripOneTimeCodes(task.displayText))
        : classifySharedText(raw);
    if (shared.safeText.isEmpty) return;
    _showing = true;
    try {
      await showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        builder: (_) => ShareConfirmSheet(shared: shared),
      );
    } finally {
      _showing = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class ShareConfirmSheet extends ConsumerWidget {
  final SharedText shared;
  const ShareConfirmSheet({super.key, required this.shared});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final txn = shared.transaction;
    final isBank = shared.kind == SharedKind.bankTransaction && txn != null;
    final alreadySaved = isBank &&
        txn.ref.isNotEmpty &&
        ref.watch(expensesProvider).items.any((e) => e.ref == txn.ref);
    final preview = shared.safeText.length > 240
        ? '${shared.safeText.substring(0, 240)}…'
        : shared.safeText;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isBank
                  ? l10n.get('share_bank_title')
                  : l10n.get('share_note_title'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(preview, maxLines: 5, overflow: TextOverflow.ellipsis),
            if (isBank) ...[
              const SizedBox(height: 8),
              Text(
                '${money(txn.amount)} ${txn.currency}'
                '${txn.merchant.isEmpty ? '' : ' · ${txn.merchant}'}',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
            const SizedBox(height: 16),
            if (alreadySaved) ...[
              Text(l10n.get('share_already_saved')),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: alreadySaved
                  ? null
                  : () {
                      if (isBank) {
                        final now = DateTime.now();
                        final day =
                            '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                        final cat = learnedCategoryFor(txn.merchant,
                                ref.read(expensesProvider).merchantCats) ??
                            txn.category;
                        ref.read(expensesProvider.notifier).add(
                              day,
                              txn.amount,
                              category: cat,
                              note: txn.merchant,
                              source: 'share',
                              ref: txn.ref,
                            );
                        ref
                            .read(expensesProvider.notifier)
                            .learnMerchants({txn.merchant: cat});
                      } else {
                        final task =
                            shared.safeText.replaceAll('\n', ' ').trim();
                        ref.read(dailyEntryProvider.notifier).updateRoleTask(
                              task.length > 120 ? task.substring(0, 120) : task,
                              false,
                            );
                      }
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.get('share_saved'))),
                      );
                    },
              child: Text(
                  l10n.get(isBank ? 'share_bank_action' : 'share_note_action')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.get('cancel')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Confirmation for an expense proposed by an AI assistant / automation
/// link. The link itself never saves anything.
class AssistantExpenseSheet extends ConsumerWidget {
  final AssistantExpenseDraft draft;
  const AssistantExpenseSheet({super.key, required this.draft});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final currency = draft.currency.isEmpty
        ? ref.watch(expensesProvider).currency
        : draft.currency;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('share_assistant_title'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              '${money(draft.amount)} $currency'
              ' · ${expenseCategory(draft.category).emoji} ${l10n.get(expenseCategory(draft.category).labelKey)}'
              '${draft.note.isEmpty ? '' : ' · ${draft.note}'}'
              '${draft.day.isEmpty ? '' : ' · ${draft.day}'}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () {
                final now = DateTime.now();
                final today =
                    '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
                ref.read(expensesProvider.notifier).add(
                      draft.day.isEmpty ? today : draft.day,
                      draft.amount,
                      category: draft.category,
                      note: draft.note,
                      source: 'assistant',
                    );
                Navigator.of(context).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(l10n.get('share_saved'))),
                );
              },
              child: Text(l10n.get('share_bank_action')),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.get('cancel')),
            ),
          ],
        ),
      ),
    );
  }
}


/// Confirmation for proposed health numbers — from an automation/assistant
/// add-health link, or from a native health reading the user just asked for.
/// Merges with what is already saved today; the proposal itself writes
/// nothing, and [source] records where the confirmed numbers came from.
class AssistantHealthSheet extends ConsumerStatefulWidget {
  final AssistantHealthDraft draft;
  final VitalityInputSource source;
  const AssistantHealthSheet({
    super.key,
    required this.draft,
    this.source = VitalityInputSource.manual,
  });

  @override
  ConsumerState<AssistantHealthSheet> createState() => _AssistantHealthSheetState();
}

class _AssistantHealthSheetState extends ConsumerState<AssistantHealthSheet> {
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final draft = widget.draft;
    final parts = [
      if (draft.steps != null) '${draft.steps} ${l10n.get('vitalitySteps')}',
      if (draft.sleepMinutes != null) '${draft.sleepMinutes} ${l10n.get('vitalitySleep')}',
      if (draft.exerciseMinutes != null) '${draft.exerciseMinutes} ${l10n.get('vitalityExercise')}',
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('share_health_title'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(parts.join(' · '), style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            FilledButton(
              // Disabled while saving: a second tap during the await used
              // to save again and pop a second time — closing the page
              // under the sheet. A failed save stays open to retry.
              onPressed: _busy
                  ? null
                  : () async {
                      setState(() => _busy = true);
                      try {
                        await ref.read(vitalityProvider.notifier).saveConfirmed(
                              steps: draft.steps,
                              sleepMinutes: draft.sleepMinutes,
                              exerciseMinutes: draft.exerciseMinutes,
                              source: widget.source,
                            );
                      } catch (_) {
                        if (mounted) {
                          setState(() => _busy = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.get('unexpectedError'))),
                          );
                        }
                        return;
                      }
                      if (!mounted) return;
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.get('share_saved'))),
                      );
                    },
              child: Text(l10n.get('share_health_action')),
            ),
            TextButton(
              onPressed: _busy ? null : () => Navigator.of(context).pop(),
              child: Text(l10n.get('cancel')),
            ),
          ],
        ),
      ),
    );
  }
}
