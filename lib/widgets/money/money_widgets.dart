import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/expenses.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/bank_sms.dart';
import '../../providers/app_providers.dart';
import '../../services/shared_text.dart';
import '../../services/sms_reader.dart';
import '../../services/photos/photo_store.dart';
import '../../theme/app_palette.dart';
import '../companion/photos.dart';
import '../journal/decor.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../ui/undo.dart';
import '../journal/ink_text.dart';
import 'shared_message.dart';

const moneyColor = CategoryColors.money;

String catLabel(String id, AppLocalizations l10n) => l10n.get(expenseCategory(id).labelKey);

/// Reads a typed amount: Arabic digits, commas, "١٢٫٥" → 12.5.
double? parseAmount(String raw) {
  final s = normalizeDigits(raw).replaceAll(',', '').replaceAll(' ', '').trim();
  final v = double.tryParse(s);
  return v == null || v <= 0 ? null : v;
}

/// The money section body: today's spending, month vs budget, bank messages.
class ExpensePanel extends ConsumerWidget {
  const ExpensePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final doc = ref.watch(expensesProvider);
    final date = ref.watch(currentDateProvider);
    final day = dayKey(date);
    final today = doc.on(day).reversed.toList();
    final month = doc.monthTotal(date);
    final cur = l10n.get('cur_${doc.currency}');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.get('spentToday'), style: context.text.labelMedium?.copyWith(color: p.muted)),
                  Text('${money(doc.totalOn(day))} $cur',
                      style: context.text.headlineSmall?.copyWith(color: moneyColor, fontWeight: FontWeight.w800)),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.get('moneySettings'),
              onPressed: () => showMoneySettings(context, ref),
              icon: Doodle(Icons.more_vert_rounded, color: p.muted),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _MonthBar(spent: month, budget: doc.monthlyBudget, cur: cur),
        const SizedBox(height: 12),
        if (today.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(l10n.get('noSpendingToday'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
          ),
        for (final e in today) ExpenseTile(expense: e, cur: cur),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TapScale(
                onTap: () => showExpenseSheet(context, ref),
                child: SketchBorder(
                  color: moneyColor,
                  seed: 71,
                  fill: moneyColor.withValues(alpha: 0.08),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Doodle(Icons.add_rounded, color: moneyColor, size: 22),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(l10n.get('addExpense'),
                          overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: moneyColor)),
                    ),
                  ]),
                ),
              ),
            ),
            if (SmsReader.supported || SharedText.supported) ...[
              const SizedBox(width: 8),
              Expanded(
                child: TapScale(
                  onTap: () => SmsReader.supported ? showBankSheet(context, ref) : showShareHelp(context, ref),
                  child: SketchBorder(
                    color: p.border,
                    seed: 72,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const InkText('🏦', style: TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(l10n.get('fromBank'),
                            overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                      ),
                    ]),
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _MonthBar extends StatelessWidget {
  final double spent;
  final double budget;
  final String cur;
  const _MonthBar({required this.spent, required this.budget, required this.cur});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    if (budget <= 0) {
      return Text('${l10n.get('thisMonth')}: ${money(spent)} $cur', style: context.text.bodyMedium?.copyWith(color: p.muted));
    }
    final r = (spent / budget).clamp(0.0, 1.0);
    final over = spent > budget;
    final c = over ? const Color(0xFFDC2626) : (r > 0.8 ? const Color(0xFFE59A12) : moneyColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          over
              ? l10n.fmt('overBudget', {'n': money(spent - budget), 'c': cur})
              : l10n.fmt('budgetLeft', {'n': money(budget - spent), 'c': cur, 'm': money(budget)}),
          style: context.text.bodyMedium?.copyWith(color: over ? c : p.muted),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: r, minHeight: 8, color: c, backgroundColor: p.border.withValues(alpha: 0.4)),
        ),
      ],
    );
  }
}

class ExpenseTile extends ConsumerWidget {
  final Expense expense;
  final String cur;
  const ExpenseTile({super.key, required this.expense, required this.cur});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final cat = expenseCategory(expense.category);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => showExpenseSheet(context, ref, edit: expense),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            EmojiGlyph(cat.emoji, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(expense.note.isEmpty ? catLabel(cat.id, l10n) : expense.note,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                  InkText(
                    '${catLabel(cat.id, l10n)}${expense.source == 'sms' ? ' · 🏦' : expense.source == 'coach' ? ' · 🎙️' : ''}',
                    style: context.text.labelSmall?.copyWith(color: p.muted),
                  ),
                ],
              ),
            ),
            Text('${money(expense.amount)} $cur', style: context.text.titleSmall?.copyWith(color: moneyColor, fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }
}

/// Category chips, shared by the add sheet and the bank list.
class CategoryPicker extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const CategoryPicker({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final c in expenseCategories)
          TapScale(
            onTap: () => onChanged(c.id),
            child: AnimatedContainer(
              duration: AppMotion.fast,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: c.id == value ? moneyColor.withValues(alpha: 0.16) : Colors.transparent,
                border: Border.all(color: c.id == value ? moneyColor : p.border),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('${c.emoji} ${l10n.get(c.labelKey)}', style: context.text.labelLarge),
            ),
          ),
      ],
    );
  }
}

/// Add or edit one expense. [from] fills in a new one from a bank message the
/// user shared; [hint] is a line about that message.
Future<void> showExpenseSheet(BuildContext context, WidgetRef ref, {Expense? edit, BankTxn? from, String? hint}) async {
  final l10n = AppLocalizations.of(context);
  // A message can arrive while another day is open: it counts for its own day.
  final fromMessage = from != null || hint != null;
  final showDate = fromMessage || edit?.source == 'sms';
  DateTime date = DateTime.tryParse(edit?.day ?? '') ?? from?.date ?? (fromMessage ? DateTime.now() : ref.read(currentDateProvider));
  final currency = ref.read(expensesProvider).currency;
  // An amount in another currency is left for the user to convert.
  final fromAmount = from != null && (from.currency.isEmpty || from.currency == currency) ? from.amount : null;
  final startAmount = edit?.amount ?? fromAmount;
  final amount = TextEditingController(text: startAmount == null ? '' : money(startAmount).replaceAll(',', ''));
  final note = TextEditingController(text: edit?.note ?? from?.merchant ?? '');
  var cat = edit?.category ?? ref.read(expensesProvider).categoryFor(from?.merchant ?? '') ?? from?.category ?? 'food';
  String? error;
  XFile? receipt;
  Uint8List? shown;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      final cur = l10n.get('cur_${ref.read(expensesProvider).currency}');
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkText(edit == null ? '💸 ${l10n.get('addExpense')}' : '💸 ${l10n.get('editExpense')}',
                    style: context.text.headlineSmall),
                if (hint != null) Text(hint, style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('expense-amount'),
                  controller: amount,
                  autofocus: startAmount == null,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩.,٫٬]'))],
                  style: context.text.headlineSmall?.copyWith(color: moneyColor),
                  decoration: InputDecoration(labelText: l10n.get('amount'), suffixText: cur, errorText: error),
                ),
                TextField(
                  key: const ValueKey('expense-note'),
                  controller: note,
                  style: context.text.titleMedium,
                  decoration: InputDecoration(label: InkText('✎ ${l10n.get('spentOn')}')),
                ),
                if (showDate)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton(
                      onPressed: () async {
                        final now = DateTime.now();
                        final d = await showDatePicker(
                          context: context,
                          initialDate: date,
                          firstDate: DateTime(now.year - 1, now.month, now.day),
                          lastDate: now,
                        );
                        if (d != null && context.mounted) setState(() => date = d);
                      },
                      child: Text('📅 ${date.day}/${date.month}/${date.year}'),
                    ),
                  ),
                if (edit != null && receipt == null)
                  Align(alignment: AlignmentDirectional.centerStart, child: KeptPhoto(name: receiptName(edit.id), width: 120, quiet: true)),
                if (shown != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Polaroid(child: Image.memory(shown!, width: 120, height: 94, fit: BoxFit.cover)),
                    ),
                  ),
                if (ref.read(photosSupportedProvider))
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      icon: const Doodle(Icons.photo_camera_rounded, size: 22, color: moneyColor),
                      label: Text(l10n.get('receiptPhoto'), style: const TextStyle(color: moneyColor)),
                      onPressed: () async {
                        final photo = await choosePhoto(context, ref);
                        final bytes = await photo?.readAsBytes();
                        if (photo == null || !context.mounted) return;
                        setState(() {
                          receipt = photo;
                          shown = bytes;
                        });
                      },
                    ),
                  ),
                const SizedBox(height: 12),
                CategoryPicker(value: cat, onChanged: (c) => setState(() => cat = c)),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (edit != null)
                      TextButton.icon(
                        onPressed: () {
                          final back = ref.read(expensesProvider.notifier).remove(edit.id);
                          final photos = ref.read(photoStoreProvider), owner = photoOwner(ref), name = receiptName(edit.id);
                          // the receipt goes too, and is only held here until the undo passes
                          final photo = photos.read(owner, name).then((bytes) async {
                            await photos.delete(owner, name);
                            return bytes;
                          });
                          offerUndo(ScaffoldMessenger.of(context), l10n, l10n.get('removedOne'), () async {
                            final bytes = await photo;
                            if (bytes != null) await photos.keep(owner, name, XFile.fromData(bytes));
                            back();
                          });
                          Navigator.pop(context);
                        },
                        icon: const Doodle(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
                        label: Text(l10n.get('delete'), style: const TextStyle(color: Color(0xFFDC2626))),
                      ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: moneyColor),
                      onPressed: () {
                        final v = parseAmount(amount.text);
                        if (v == null) {
                          setState(() => error = l10n.get('amountInvalid'));
                          return;
                        }
                        final n = ref.read(expensesProvider.notifier);
                        var id = edit?.id;
                        if (edit == null) {
                          id = n.add(dayKey(date), v,
                              category: cat, note: note.text, source: from == null ? 'manual' : 'sms', ref: from?.ref ?? '').id;
                        } else {
                          n.update(edit.copyWith(amount: v, category: cat, note: note.text.trim(), day: dayKey(date)));
                        }
                        if (receipt != null) keepReceipt(ref, id!, receipt!);
                        HapticFeedback.lightImpact();
                        Navigator.pop(context);
                      },
                      child: Text(l10n.get('save')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }),
  );
}

/// Currency, monthly budget, bank messages on/off.
Future<void> showMoneySettings(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final doc = ref.read(expensesProvider);
  final budget = TextEditingController(text: doc.monthlyBudget > 0 ? money(doc.monthlyBudget).replaceAll(',', '') : '');
  var cur = doc.currency;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      final d = ref.watch(expensesProvider);
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.get('moneySettings'), style: context.text.headlineSmall),
                const SizedBox(height: 10),
                Text(l10n.get('currency'), style: context.text.titleSmall),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final c in expenseCurrencies)
                    ChoiceChip(
                      label: Text(l10n.get('cur_$c')),
                      selected: c == cur,
                      onSelected: (_) => setState(() => cur = c),
                    ),
                ]),
                const SizedBox(height: 10),
                TextField(
                  controller: budget,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: l10n.get('monthlyBudget'), hintText: l10n.get('budgetHint')),
                ),
                if (SmsReader.supported) ...[
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: InkText('🏦 ${l10n.get('bankSms')}'),
                    subtitle: Text(l10n.get('bankSmsPrivacy')),
                    value: d.smsOn,
                    onChanged: (v) async {
                      if (v && !await SmsReader.requestPermission()) return;
                      ref.read(expensesProvider.notifier).setSms(v, since: v ? DateTime(DateTime.now().year, DateTime.now().month) : null);
                    },
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: moneyColor),
                  onPressed: () {
                    final n = ref.read(expensesProvider.notifier);
                    n.setCurrency(cur);
                    n.setBudget(budget.text.trim().isEmpty ? 0 : (parseAmount(budget.text) ?? 0));
                    Navigator.pop(context);
                  },
                  child: Text(l10n.get('save')),
                ),
              ],
            ),
          ),
        ),
      );
    }),
  );
}

/// Optional extra reader for messages the rules couldn't read (the model
/// on the phone plugs in here). Returns spendings for those messages.
typedef ExtraSmsReader = Future<List<BankTxn>> Function(WidgetRef ref, List<SmsMessage> unread);
ExtraSmsReader? extraSmsReader;

/// Finds new spendings in bank messages and lets the user confirm each.
Future<void> showBankSheet(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final doc = ref.read(expensesProvider);
  if (!doc.smsOn || !await SmsReader.hasPermission()) {
    if (!context.mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: InkText('🏦 ${l10n.get('bankSms')}'),
        content: Text(l10n.get('bankSmsAsk')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('allow'))),
        ],
      ),
    );
    if (ok != true || !await SmsReader.requestPermission()) return;
    final now = DateTime.now();
    ref.read(expensesProvider.notifier).setSms(true, since: DateTime(now.year, now.month));
  }
  if (!context.mounted) return;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => const FractionallySizedBox(heightFactor: 0.85, child: BankImportList()),
  );
}

class BankImportList extends ConsumerStatefulWidget {
  /// Messages to use instead of the inbox (tests).
  final List<SmsMessage>? messages;
  const BankImportList({super.key, this.messages});

  @override
  ConsumerState<BankImportList> createState() => _BankImportListState();
}

class _BankImportListState extends ConsumerState<BankImportList> {
  List<BankTxn>? _found;
  final _picked = <String>{};
  final _cats = <String, String>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final doc = ref.read(expensesProvider);
      final since = DateTime.tryParse(doc.smsSince) ?? DateTime(DateTime.now().year, DateTime.now().month);
      final msgs = widget.messages ?? await SmsReader.read(since);
      final seen = doc.smsSeen.toSet();
      final found = findSpendings(msgs, seen: seen);
      if (!mounted) return;
      setState(() {
        _found = found;
        for (final f in found) {
          final usual = doc.categoryFor(f.merchant);
          if (usual != null) _cats[f.ref] = usual;
        }
        _picked.addAll(found.map((f) => f.ref));
      });
      // The model takes a while: what it finds is added to the list when ready.
      final extra = extraSmsReader;
      if (extra == null) return;
      final got = {for (final f in found) f.ref};
      final unread = msgs.where((m) => !seen.contains(smsRef(m)) && !got.contains(smsRef(m)) && looksLikeBank(m)).toList();
      if (unread.isEmpty) return;
      final more = await extra(ref, unread);
      if (!mounted || more.isEmpty) return;
      setState(() {
        _found = [...found, ...more]..sort((a, b) => b.date.compareTo(a.date));
        _picked.addAll(more.map((f) => f.ref));
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _save() {
    final n = ref.read(expensesProvider.notifier);
    final found = _found ?? const <BankTxn>[];
    for (final t in found.where((t) => _picked.contains(t.ref))) {
      n.add(dayKey(t.date), t.amount, category: _cats[t.ref] ?? t.category, note: t.merchant, source: 'sms', ref: t.ref);
    }
    n.skip(found.where((t) => !_picked.contains(t.ref)).map((t) => t.ref));
    n.setSmsSince(DateTime.now().subtract(const Duration(days: 2)));
    HapticFeedback.lightImpact();
    Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final cur = l10n.get('cur_${ref.watch(expensesProvider).currency}');
    final found = _found;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkText('🏦 ${l10n.get('bankFound')}', style: context.text.headlineSmall),
            Text(l10n.get('bankSmsPrivacy'), style: context.text.labelMedium?.copyWith(color: p.muted)),
            const SizedBox(height: 8),
            Expanded(
              child: _error != null
                  ? Center(child: Text(l10n.get('bankReadFailed')))
                  : found == null
                      ? const Center(child: CircularProgressIndicator())
                      : found.isEmpty
                          ? Center(child: Text(l10n.get('bankNothingNew'), textAlign: TextAlign.center))
                          : ListView(
                              children: [
                                for (final t in found)
                                  CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    value: _picked.contains(t.ref),
                                    activeColor: moneyColor,
                                    onChanged: (v) => setState(() => v == true ? _picked.add(t.ref) : _picked.remove(t.ref)),
                                    secondary: GestureDetector(
                                      onTap: () => _pickCategory(t),
                                      child: Text(expenseCategory(_cats[t.ref] ?? t.category).emoji, style: const TextStyle(fontSize: 26)),
                                    ),
                                    title: Text(
                                      '${money(t.amount)} ${t.currency.isEmpty ? cur : l10n.get('cur_${t.currency}')}'
                                      '${t.merchant.isEmpty ? '' : ' · ${t.merchant}'}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      '${l10n.get('txn_${t.kind.name}')} · ${catLabel(_cats[t.ref] ?? t.category, l10n)} · ${t.date.day}/${t.date.month}',
                                    ),
                                  ),
                              ],
                            ),
            ),
            if (found != null && found.isNotEmpty)
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: moneyColor),
                onPressed: _save,
                child: Text(l10n.fmt('bankAddN', {'n': _picked.length})),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCategory(BankTxn t) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: CategoryPicker(value: _cats[t.ref] ?? t.category, onChanged: (v) => Navigator.pop(c, v)),
        ),
      ),
    );
    if (picked != null) setState(() => _cats[t.ref] = picked);
  }
}

/// Small "where did the money go" list for week/month views.
class SpendingSummary extends ConsumerWidget {
  final List<DateTime> days;
  const SpendingSummary({super.key, required this.days});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final doc = ref.watch(expensesProvider);
    final keys = days.map(dayKey).toList();
    final total = doc.totalIn(keys);
    if (total <= 0) return const SizedBox.shrink();
    final cats = doc.byCategory(keys);
    final cur = l10n.get('cur_${doc.currency}');
    final charity = cats.where((e) => e.key == 'charity').fold<double>(0, (a, e) => a + e.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: InkText('💸 ${l10n.get('whereMoneyWent')}', style: context.text.titleLarge)),
          Text('${money(total)} $cur', style: context.text.titleMedium?.copyWith(color: moneyColor, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 8),
        for (final e in cats.take(6))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(width: 28, child: Text(expenseCategory(e.key).emoji, style: const TextStyle(fontSize: 18))),
                SizedBox(width: 90, child: Text(catLabel(e.key, l10n), maxLines: 1, overflow: TextOverflow.ellipsis)),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: e.value / total,
                      minHeight: 8,
                      color: e.key == 'charity' ? CategoryColors.prayer : moneyColor,
                      backgroundColor: p.border.withValues(alpha: 0.35),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(money(e.value), style: context.text.labelLarge),
              ],
            ),
          ),
        if (charity > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: InkText(l10n.fmt('charityShare', {'n': money(charity), 'c': cur, 'p': (charity / total * 100).round()}),
                style: context.text.bodyMedium?.copyWith(color: CategoryColors.prayer)),
          ),
      ],
    );
  }
}
