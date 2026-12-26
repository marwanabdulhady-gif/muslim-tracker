import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/expenses.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/bank_sms.dart';
import '../../logic/connectivity_flow.dart';
import '../../providers/app_providers.dart';
import '../../services/sms_reader.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../ui/inputs.dart';
import '../ui/motion.dart';

const moneyColor = CategoryColors.money;

/// Compiled once, not on every rebuild of the add-expense sheet.
final _amountInputFormatter = FilteringTextInputFormatter.allow(RegExp(r'[0-9٠-٩.,٫٬]'));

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
    // Slice, not the whole doc: SMS snooze/seen and learned-merchant writes
    // must not rebuild this panel (expensePanelSliceProvider).
    final slice = ref.watch(expensePanelSliceProvider);
    final date = ref.watch(currentDateProvider);
    final day = dayKey(date);
    // One pass for today's rows, today's total and the month total —
    // was three full scans of the items list in every build.
    final monthPrefix = day.substring(0, 8); // "2026-12-"
    final today = <Expense>[];
    var totalToday = 0.0;
    var month = 0.0;
    for (final e in slice.items) {
      if (e.day == day) {
        today.add(e);
        totalToday += e.amount;
      }
      if (e.day.startsWith(monthPrefix)) month += e.amount;
    }
    final todayRows = today.reversed.toList();
    final cur = l10n.get('cur_${slice.currency}');
    final last = slice.items.isEmpty ? null : slice.items.last;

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
                  Text('${money(totalToday)} $cur',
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
        _MonthBar(spent: month, budget: slice.monthlyBudget, cur: cur),
        const SizedBox(height: 12),
        if (todayRows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(l10n.get('noSpendingToday'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
          ),
        for (final e in todayRows) ExpenseTile(expense: e, cur: cur),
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
            if (SmsReader.supported) ...[
              const SizedBox(width: 8),
              Expanded(
                child: TapScale(
                  onTap: () => showBankSheet(context, ref),
                  child: SketchBorder(
                    color: p.border,
                    seed: 72,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const Text('🏦', style: TextStyle(fontSize: 18)),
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
        // Repeat the last expense in one tap (flow-cost audit): the daily
        // coffee/transport used to cost open sheet + type amount + save.
        // The label shows exactly what will be recorded — amount, category
        // and note — so nothing is hidden, and undo replaces a confirmation
        // dialog. A bank-sourced last expense repeats as a manual entry
        // with no bank fingerprint, so dedupe state is never duplicated.
        if (last != null) ...[
          const SizedBox(height: 8),
          TapScale(
            key: const ValueKey('repeat-last-expense'),
            minTarget: 48,
            semanticLabel:
                '${l10n.fmt('repeatExpense', {'n': money(last.amount), 'c': cur})} · ${last.note.isEmpty ? catLabel(last.category, l10n) : last.note}',
            onTap: () {
              final messenger = ScaffoldMessenger.maybeOf(context);
              final n = ref.read(expensesProvider.notifier);
              final added = n.add(day, last.amount, category: last.category, note: last.note);
              messenger
                ?..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(
                  content: Text(l10n.fmt('expenseAdded', {'n': money(added.amount), 'c': cur})),
                  action: SnackBarAction(label: l10n.get('undo'), onPressed: () => n.remove(added.id)),
                ));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Doodle(Icons.refresh_rounded, color: moneyColor, size: 18),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '${l10n.fmt('repeatExpense', {'n': money(last.amount), 'c': cur})} · ${expenseCategory(last.category).emoji} ${last.note.isEmpty ? catLabel(last.category, l10n) : last.note}',
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(color: moneyColor),
                  ),
                ),
              ]),
            ),
          ),
        ],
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
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: () => showExpenseSheet(context, ref, edit: expense),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Text(cat.emoji, style: const TextStyle(fontSize: 22)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(expense.note.isEmpty ? catLabel(cat.id, l10n) : expense.note,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall),
                  Text(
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
              duration: AppMotion.perhaps(context, AppMotion.fast),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: c.id == value ? moneyColor.withValues(alpha: 0.16) : Colors.transparent,
                border: Border.all(color: c.id == value ? moneyColor : p.border),
                borderRadius: BorderRadius.circular(AppRadius.lg),
              ),
              child: Text('${c.emoji} ${l10n.get(c.labelKey)}', style: context.text.labelLarge),
            ),
          ),
      ],
    );
  }
}

/// Add or edit one expense.
Future<void> showExpenseSheet(BuildContext context, WidgetRef ref, {Expense? edit}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final day = dayKey(ref.read(currentDateProvider));
  final amount = TextEditingController(text: edit == null ? '' : money(edit.amount).replaceAll(',', ''));
  final note = TextEditingController(text: edit?.note ?? '');
  var cat = edit?.category ?? lastUsedCategory(ref.read(expensesProvider).items);
  // A category the user picks by hand is final; until then, a known note
  // ("قهوة" again) moves the default to its own category as they type,
  // saving the category tap (flow-cost audit 2026-12-26). Editing an
  // existing expense never re-infers over its saved category.
  var catTouched = edit != null;
  String? error;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      final cur = l10n.get('cur_${ref.read(expensesProvider).currency}');
      // One save path for the button and the keyboard's Done key: finishing
      // the amount no longer means dismissing/reaching past the keyboard
      // for Save (flow-cost audit). Same validation either way.
      void save() {
        final v = parseAmount(amount.text);
        if (v == null) {
          setState(() => error = l10n.get('amountInvalid'));
          return;
        }
        final n = ref.read(expensesProvider.notifier);
        if (edit == null) {
          n.add(day, v, category: cat, note: note.text);
        } else {
          n.update(edit.copyWith(amount: v, category: cat, note: note.text.trim()));
        }
        HapticFeedback.lightImpact();
        Navigator.pop(context);
      }
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(edit == null ? '💸 ${l10n.get('addExpense')}' : '💸 ${l10n.get('editExpense')}',
                    style: context.text.headlineSmall),
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('expense-amount'),
                  controller: amount,
                  autofocus: edit == null,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => save(),
                  inputFormatters: [_amountInputFormatter],
                  style: context.text.headlineSmall?.copyWith(color: moneyColor),
                  decoration: InputDecoration(labelText: l10n.get('amount'), suffixText: cur, errorText: error),
                ),
                TextField(
                  key: const ValueKey('expense-note'),
                  controller: note,
                  textInputAction: TextInputAction.done,
                  onChanged: (text) {
                    if (catTouched) return;
                    final doc = ref.read(expensesProvider);
                    final inferred = categoryForNote(doc.items, doc.merchantCats, text);
                    if (inferred != null && inferred != cat) {
                      setState(() => cat = inferred);
                    }
                  },
                  onSubmitted: (_) => save(),
                  style: context.text.titleMedium,
                  decoration: InputDecoration(labelText: '✎ ${l10n.get('spentOn')}'),
                ),
                const SizedBox(height: 12),
                CategoryPicker(
                    value: cat,
                    onChanged: (c) => setState(() {
                      cat = c;
                      catTouched = true;
                    }),
                  ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (edit != null)
                      TextButton.icon(
                        onPressed: () {
                          final n = ref.read(expensesProvider.notifier);
                          n.remove(edit.id);
                          Navigator.pop(context);
                          showUndoSnackBar(messenger, l10n,
                              edit.note.isEmpty ? '${money(edit.amount)} $cur' : edit.note,
                              () => n.restore(edit));
                        },
                        icon: const Doodle(Icons.delete_outline_rounded, color: Color(0xFFDC2626)),
                        label: Text(l10n.get('delete'), style: const TextStyle(color: Color(0xFFDC2626))),
                      ),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: moneyColor),
                      onPressed: save,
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
                    title: Text('🏦 ${l10n.get('bankSms')}'),
                    subtitle: Text(l10n.get('bankSmsPrivacy')),
                    value: d.smsOn,
                    onChanged: (v) async {
                      // The switch's own subtitle already explained what
                      // reading does, so this tap is informed: go straight
                      // to the OS prompt instead of a second explanation
                      // dialog (one less tap to first value). Denial is not
                      // a dead end either — say the one next step.
                      if (v && !await SmsReader.requestPermission()) {
                        if (context.mounted) _bankDeniedNextStep(context);
                        return;
                      }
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


/// Automatic reading, the way Marwan asked for it: permission once, then the
/// app reads bank messages by itself on launch and only asks the user to
/// confirm what it found. No manual share, no hunting for a button. Runs
/// once per session, only when the user already turned bank messages on
/// and granted the OS permission; never prompts on its own.
class AutoBankImportHost extends ConsumerStatefulWidget {
  final Widget child;

  /// Injectable for tests.
  final Future<List<SmsMessage>> Function(DateTime since)? readMessages;
  final Future<bool> Function()? hasPermission;

  /// Injectable for tests.
  final DateTime Function()? now;

  const AutoBankImportHost({super.key, required this.child, this.readMessages, this.hasPermission, this.now});

  static final _gate = AutoImportGate();

  /// Test seam: forget the throttle between widget tests.
  static void resetThrottleForTest() => _gate.reset();

  @override
  ConsumerState<AutoBankImportHost> createState() => _AutoBankImportHostState();
}

class _AutoBankImportHostState extends ConsumerState<AutoBankImportHost> with WidgetsBindingObserver {
  DateTime get _now => (widget.now ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The app often stays open for days: re-read on return, throttled so
    // switching apps back and forth never nags.
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    // Single-flight + throttle that only a real read consumes: turning
    // reading on in Settings and coming back reads immediately instead
    // of waiting out a throttle burned by an ineligible launch check.
    final gate = AutoBankImportHost._gate;
    if (!gate.tryBegin(_now)) return;
    try {
      if (!SmsReader.supported && widget.readMessages == null) {
        gate.abandoned();
        return;
      }
      final doc = ref.read(expensesProvider);
      if (!doc.smsOn) {
        gate.abandoned();
        return;
      }
      final snooze = DateTime.tryParse(doc.smsSnoozeUntil);
      if (snooze != null && _now.isBefore(snooze)) {
        gate.abandoned();
        return;
      }
      final allowed = await (widget.hasPermission ?? SmsReader.hasPermission)();
      if (!allowed || !mounted) {
        gate.abandoned();
        return;
      }
      final since = DateTime.tryParse(doc.smsSince) ??
          DateTime(DateTime.now().year, DateTime.now().month);
      final msgs = await (widget.readMessages ?? SmsReader.read)(since);
      final found = findSpendings(msgs, seen: doc.smsSeen.toSet());
      gate.succeeded(_now);
      if (found.isEmpty || !mounted) return;
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        // Hand the sheet the already-parsed result: it used to re-run
        // findSpendings over the same inbox a second time.
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.85,
          child: BankImportList(messages: msgs, prefound: found),
        ),
      );
    } catch (e, st) {
      // Automatic reading must never break launch; the manual bank button
      // remains as the fallback. Not silent, though: log it and back off
      // briefly so a transient failure recovers on a later resume.
      debugPrint('AutoBankImportHost check failed: $e\n$st');
      gate.failed(_now);
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Plain-language explanation before the OS permission prompt.
Future<bool> _confirmBankPriming(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('🏦 ${l10n.get('bankSms')}'),
      content: Text(l10n.get('bankSmsAsk')),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('allow'))),
      ],
    ),
  );
  return ok == true;
}

/// Denial is a state with one next step, never a silent dead end:
/// the OS will not prompt forever, so point at the one place that
/// can still grant it (and at the manual share fallback).
void _bankDeniedNextStep(BuildContext context) {
  final l10n = AppLocalizations.of(context);
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(l10n.get('connBankDeniedNext'))),
  );
}

/// Finds new spendings in bank messages and lets the user confirm each.
///
/// [explained] is true when the entry point already told the person
/// what reading does (the Connected card row, the money-settings
/// switch subtitle): their tap was informed, so skip the priming
/// dialog and go straight to the OS prompt — one less tap to the
/// first confirmed expense. Entry points with no explanation keep
/// the priming dialog; the OS prompt is never cold.
Future<void> showBankSheet(BuildContext context, WidgetRef ref, {bool explained = false}) async {
  final doc = ref.read(expensesProvider);
  if (!doc.smsOn || !await SmsReader.hasPermission()) {
    if (!context.mounted) return;
    if (!explained && !await _confirmBankPriming(context)) return;
    if (!context.mounted) return;
    if (!await SmsReader.requestPermission()) {
      if (context.mounted) _bankDeniedNextStep(context);
      return;
    }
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

  /// Spendings the automatic check already parsed from [messages];
  /// passing them avoids parsing the same inbox twice per launch.
  final List<BankTxn>? prefound;
  const BankImportList({super.key, this.messages, this.prefound});

  @override
  ConsumerState<BankImportList> createState() => _BankImportListState();
}

class _BankImportListState extends ConsumerState<BankImportList> {
  List<BankTxn>? _found;

  /// Refs that look already recorded by hand: shown, explained in the
  /// row's existing subtitle, but not pre-ticked (no duplicate by
  /// default; one tap re-includes).
  final _alreadyRecorded = <String>{};
  final _picked = <String>{};
  final _cats = <String, String>{};
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_error != null && mounted) {
      setState(() {
        _error = null;
        _found = null;
      });
    }
    try {
      final doc = ref.read(expensesProvider);
      final since = DateTime.tryParse(doc.smsSince) ?? DateTime(DateTime.now().year, DateTime.now().month);
      final msgs = widget.messages ?? await SmsReader.read(since);
      final seen = doc.smsSeen.toSet();
      final found = widget.prefound ?? findSpendings(msgs, seen: seen);
      if (!mounted) return;
      setState(() {
        _found = found;
        for (final f in found) {
          if (likelyAlreadyRecorded(f, doc.items)) {
            _alreadyRecorded.add(f.ref);
          } else {
            _picked.add(f.ref);
          }
        }
      });
      // The model takes a while: what it finds is added to the list when ready.
      final extra = extraSmsReader;
      if (extra == null) return;
      final got = {for (final f in found) f.ref};
      final unread = msgs.where((m) => !smsRefMatches(m, seen) && !got.contains(smsRef(m)) && looksLikeBank(m)).toList();
      if (unread.isEmpty) return;
      // The model is a bonus pass: its failure must not replace the
      // spendings already found with an error screen.
      final List<BankTxn> more;
      try {
        more = await extra(ref, unread);
      } catch (e) {
        debugPrint('bank extra reader failed: $e');
        return;
      }
      if (!mounted || more.isEmpty) return;
      setState(() {
        _found = [...found, ...more]..sort((a, b) => b.date.compareTo(a.date));
        for (final f in more) {
          if (likelyAlreadyRecorded(f, doc.items)) {
            _alreadyRecorded.add(f.ref);
          } else {
            _picked.add(f.ref);
          }
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  /// The category shown for a transaction: the user's own pick in this
  /// sheet, else what they taught us for this merchant, else our guess.
  String _catFor(BankTxn t) =>
      _cats[t.ref] ??
      learnedCategoryFor(t.merchant, ref.read(expensesProvider).merchantCats) ??
      t.category;

  bool _isLearned(BankTxn t) =>
      _cats[t.ref] == null &&
      learnedCategoryFor(t.merchant, ref.read(expensesProvider).merchantCats) != null;

  void _save() {
    final n = ref.read(expensesProvider.notifier);
    final found = _found ?? const <BankTxn>[];
    final picked = found.where((t) => _picked.contains(t.ref)).toList();
    for (final t in picked) {
      n.add(dayKey(t.date), t.amount, category: _catFor(t), note: t.merchant, source: 'sms', ref: t.ref);
    }
    // Every confirmation teaches: next month this merchant arrives
    // already categorised the way the user chose today.
    n.learnMerchants({for (final t in picked) t.merchant: _catFor(t)});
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
            Text('🏦 ${l10n.get('bankFound')}', style: context.text.headlineSmall),
            Text(l10n.get('bankSmsPrivacy'), style: context.text.labelMedium?.copyWith(color: p.muted)),
            const SizedBox(height: 8),
            Expanded(
              child: _error != null
                  ? Center(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(l10n.get('bankReadFailed'), textAlign: TextAlign.center),
                        // Not a dead end: after fixing the permission the
                        // sheet itself can try again.
                        TextButton(onPressed: _load, child: Text(l10n.get('backupRetry'))),
                      ]),
                    )
                  : found == null
                      ? const Center(child: CircularProgressIndicator())
                      : found.isEmpty
                          ? Center(child: Text(l10n.get('bankNothingNew'), textAlign: TextAlign.center))
                          // Bank messages are unbounded (a busy month is
                          // hundreds), so rows build lazily as they scroll
                          // into view instead of all up front.
                          : ListView.builder(
                              itemCount: found.length,
                              itemBuilder: (context, i) {
                                final t = found[i];
                                return CheckboxListTile(
                                  contentPadding: EdgeInsets.zero,
                                  value: _picked.contains(t.ref),
                                  activeColor: moneyColor,
                                  onChanged: (v) => setState(() => v == true ? _picked.add(t.ref) : _picked.remove(t.ref)),
                                  // Was a bare 26pt emoji: a 26dp target for the
                                  // one control in this row that is not the
                                  // checkbox. The emoji stays the same size —
                                  // only the area that answers a thumb grew.
                                  secondary: Semantics(
                                    button: true,
                                    label: l10n.get('changeCategory'),
                                    child: InkWell(
                                      onTap: () => _pickCategory(t),
                                      borderRadius: BorderRadius.circular(AppRadius.md),
                                      child: SizedBox.square(
                                        dimension: AppSpace.touchCompact,
                                        child: Center(
                                          child: Text(expenseCategory(_catFor(t)).emoji,
                                              style: const TextStyle(fontSize: 26)),
                                        ),
                                      ),
                                    ),
                                  ),
                                  title: Text(
                                    '${money(t.amount)} ${t.currency.isEmpty ? cur : l10n.get('cur_${t.currency}')}'
                                    '${t.merchant.isEmpty ? '' : ' · ${t.merchant}'}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    '${l10n.get('txn_${t.kind.name}')} · ${catLabel(_catFor(t), l10n)}${_isLearned(t) ? ' · ${l10n.get('bankLearned')}' : ''}${_alreadyRecorded.contains(t.ref) ? ' · ${l10n.get('bankAlreadyRecorded')}' : ''} · ${t.date.day}/${t.date.month}',
                                  ),
                                );
                              },
                            ),
            ),
            if (found != null && found.isNotEmpty) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      l10n.fmt('bankTotal', {
                        'amount': money(found.where((t) => _picked.contains(t.ref)).fold(0.0, (a, t) => a + t.amount)),
                        'cur': cur,
                      }),
                      style: context.text.titleSmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _picked.addAll(found.map((t) => t.ref))),
                    child: Text(l10n.get('bankSelectAll')),
                  ),
                  TextButton(
                    onPressed: () => setState(_picked.clear),
                    child: Text(l10n.get('bankSelectNone')),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      // "Not now" must not mean "ask me again next launch":
                      // pause the automatic prompt until tomorrow, keep
                      // everything unread for the manual button.
                      onPressed: () {
                        final now = DateTime.now();
                        ref.read(expensesProvider.notifier).snoozeSmsUntil(
                              DateTime(now.year, now.month, now.day).add(const Duration(days: 1)),
                            );
                        Navigator.maybePop(context);
                      },
                      child: Text(l10n.get('bankLater')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: moneyColor),
                      onPressed: _save,
                      child: Text(l10n.fmt('bankAddN', {'n': _picked.length})),
                    ),
                  ),
                ],
              ),
            ],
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
          child: CategoryPicker(value: _catFor(t), onChanged: (v) => Navigator.pop(c, v)),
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
    final slice = ref.watch(expensePanelSliceProvider);
    final doc = ExpensesDoc(items: slice.items, currency: slice.currency);
    final keys = days.map(dayKey).toList();
    final total = doc.totalIn(keys);
    if (total <= 0) return const SizedBox.shrink();
    final cats = doc.byCategory(keys);
    final cur = l10n.get('cur_${slice.currency}');
    final charity = cats.where((e) => e.key == 'charity').fold<double>(0, (a, e) => a + e.value);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(child: Text('💸 ${l10n.get('whereMoneyWent')}', style: context.text.titleLarge)),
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
            child: Text(l10n.fmt('charityShare', {'n': money(charity), 'c': cur, 'p': (charity / total * 100).round()}),
                style: context.text.bodyMedium?.copyWith(color: CategoryColors.prayer)),
          ),
      ],
    );
  }
}
