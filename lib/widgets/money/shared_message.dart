import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/expenses.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/bank_sms.dart';
import '../../theme/app_palette.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import 'money_widgets.dart';

/// Logs the spending in a message the user shared or pasted, and says so with
/// a way to change or delete it. The expense sheet opens instead when the user
/// has to decide: no clear amount, another currency, or a message seen before.
Future<void> showSharedMessage(BuildContext context, WidgetRef ref, String text) async {
  final l10n = AppLocalizations.of(context);
  final read = readSharedMessage(text, DateTime.now());
  switch (read.kind) {
    case SharedKind.code:
    case SharedKind.notSpending:
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.get(read.kind == SharedKind.code ? 'sharedCode' : 'sharedNotSpending'))));
    case SharedKind.unclear:
      await showExpenseSheet(context, ref, hint: l10n.get('sharedUnclear'));
    case SharedKind.spending:
      final t = read.txn!;
      final doc = ref.read(expensesProvider);
      final category = doc.categoryFor(t.merchant) ?? t.category;
      final foreign = t.currency.isNotEmpty && t.currency != doc.currency;
      final seen = doc.smsSeen.contains(t.ref);
      if (!seen && !foreign) {
        final e = ref
            .read(expensesProvider.notifier)
            .add(dayKey(t.date), t.amount, category: category, note: t.merchant, source: 'sms', ref: t.ref);
        HapticFeedback.lightImpact();
        final what = [
          '${money(t.amount)} ${l10n.get('cur_${doc.currency}')}',
          if (t.merchant.isNotEmpty) t.merchant,
          catLabel(category, l10n),
          '${t.date.day}/${t.date.month}',
        ].join(' · ');
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text(l10n.fmt('sharedAdded', {'what': what})),
            duration: const Duration(seconds: 8),
            persist: false, // a bar with a button stays up otherwise
            action: SnackBarAction(
              label: l10n.get('sharedChange'),
              onPressed: () {
                if (context.mounted) showExpenseSheet(context, ref, edit: e);
              },
            ),
          ));
        return;
      }
      await showExpenseSheet(
        context,
        ref,
        from: t,
        hint: seen
            ? l10n.get('sharedAgain')
            : foreign
                ? l10n.fmt('sharedOtherCurrency', {
                    'n': money(t.amount),
                    'c': l10n.get('cur_${t.currency}'),
                    'm': l10n.get('cur_${doc.currency}'),
                  })
                : null,
      );
  }
}

/// How to bring a bank message in without giving the app any permission.
Future<void> showShareHelp(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final paste = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkText('🏦 ${l10n.get('fromBank')}', style: c.text.headlineSmall),
            const SizedBox(height: 10),
            for (final k in const ['shareStep1', 'shareStep2', 'shareStep3'])
              Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(l10n.get(k), style: c.text.titleMedium)),
            Text(l10n.get('sharePrivacy'), style: c.text.bodyMedium?.copyWith(color: c.palette.muted)),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: moneyColor),
              onPressed: () => Navigator.pop(c, true),
              icon: const Doodle(Icons.content_paste_rounded, color: Colors.white, size: 20),
              label: Text(l10n.get('pasteMessage')),
            ),
          ],
        ),
      ),
    ),
  );
  if (paste != true) return;
  final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim() ?? '';
  if (!context.mounted) return;
  if (text.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('pasteEmpty'))));
    return;
  }
  await showSharedMessage(context, ref, text);
}
