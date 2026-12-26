import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/bank_sms.dart' show learnedCategoryFor, normalizeMerchantKey;
import 'synced_doc.dart';

/// A spending category: emoji + l10n key.
class ExpenseCategory {
  final String id;
  final String emoji;
  const ExpenseCategory(this.id, this.emoji);
  String get labelKey => 'cat_$id';
}

const expenseCategories = [
  ExpenseCategory('food', '🍽️'),
  ExpenseCategory('groceries', '🛒'),
  ExpenseCategory('transport', '🚗'),
  ExpenseCategory('bills', '🧾'),
  ExpenseCategory('home', '🏠'),
  ExpenseCategory('health', '💊'),
  ExpenseCategory('family', '👨‍👩‍👧'),
  ExpenseCategory('shopping', '🛍️'),
  ExpenseCategory('learning', '📚'),
  ExpenseCategory('charity', '🤲'),
  ExpenseCategory('other', '📦'),
];

ExpenseCategory expenseCategory(String id) =>
    expenseCategories.firstWhere((c) => c.id == id, orElse: () => expenseCategories.last);

/// Most recent expense category, so a new manual expense starts where the
/// user left off instead of a fixed guess (flow-cost audit: one less tap
/// and decision on repeat spending). Falls back to 'food'.
String lastUsedCategory(List<Expense> items) =>
    items.isEmpty ? 'food' : items.last.category;

/// Category for a note the user has spent on before (flow-cost audit
/// 2026-12-26): typing "قهوة" again used to still cost a category tap
/// whenever the last expense was something else. The user's own learned
/// merchant mapping wins; otherwise the most recent expense with the
/// same normalised note. Null when the note is new — the caller keeps
/// the last-used default and the user picks as before. Only ever a
/// default: a manual category tap afterwards always overrides it.
String? categoryForNote(
  List<Expense> items,
  Map<String, String> merchantCats,
  String note,
) {
  final key = normalizeMerchantKey(note);
  if (key.isEmpty) return null;
  final learned = learnedCategoryFor(note, merchantCats);
  if (learned != null) return learned;
  for (final e in items.reversed) {
    if (normalizeMerchantKey(e.note) == key) return e.category;
  }
  return null;
}

/// Currencies offered in the picker (the user's choice is saved in the doc).
const expenseCurrencies = ['SAR', 'EGP', 'AED', 'KWD', 'QAR', 'USD', 'EUR'];

/// One thing money was spent on.
class Expense {
  final String id;
  final String day; // "2026-12-21"
  final double amount;
  final String category;
  final String note;
  final String source; // manual · sms · coach
  final String ref; // bank message fingerprint (sms only)
  const Expense({
    required this.id,
    required this.day,
    required this.amount,
    this.category = 'other',
    this.note = '',
    this.source = 'manual',
    this.ref = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'day': day,
        'amount': amount,
        'category': category,
        'note': note,
        'source': source,
        if (ref.isNotEmpty) 'ref': ref,
      };

  static Expense fromJson(Map<String, dynamic> j) => Expense(
        id: j['id'] as String? ?? '',
        day: j['day'] as String? ?? '',
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        category: j['category'] as String? ?? 'other',
        note: j['note'] as String? ?? '',
        source: j['source'] as String? ?? 'manual',
        ref: j['ref'] as String? ?? '',
      );

  Expense copyWith({double? amount, String? category, String? note, String? day}) => Expense(
        id: id,
        day: day ?? this.day,
        amount: amount ?? this.amount,
        category: category ?? this.category,
        note: note ?? this.note,
        source: source,
        ref: ref,
      );
}

/// Spending log, currency, monthly budget and which bank messages were handled.
class ExpensesDoc {
  final List<Expense> items;
  final String currency;
  final double monthlyBudget; // 0 = none
  final bool smsOn; // the user turned on reading bank messages
  final String smsSince; // ISO date: read messages from here on
  final List<String> smsSeen; // fingerprints already added or skipped
  final String smsSnoozeUntil; // ISO: automatic prompt paused until then
  final Map<String, String> merchantCats; // learned: merchant key -> category
  const ExpensesDoc({
    this.items = const [],
    this.currency = 'SAR',
    this.monthlyBudget = 0,
    this.smsOn = false,
    this.smsSince = '',
    this.smsSeen = const [],
    this.smsSnoozeUntil = '',
    this.merchantCats = const {},
  });

  List<Expense> on(String day) => items.where((e) => e.day == day).toList();
  double totalOn(String day) => on(day).fold(0, (a, e) => a + e.amount);

  /// Everything spent on these day keys.
  List<Expense> inDays(Iterable<String> days) {
    final set = days.toSet();
    return items.where((e) => set.contains(e.day)).toList();
  }

  double totalIn(Iterable<String> days) => inDays(days).fold(0, (a, e) => a + e.amount);

  /// Category → total, biggest first.
  List<MapEntry<String, double>> byCategory(Iterable<String> days) {
    final m = <String, double>{};
    for (final e in inDays(days)) {
      m[e.category] = (m[e.category] ?? 0) + e.amount;
    }
    return m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
  }

  double monthTotal(DateTime d) {
    final prefix = '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-';
    return items.where((e) => e.day.startsWith(prefix)).fold(0, (a, e) => a + e.amount);
  }

  ExpensesDoc copyWith({
    List<Expense>? items,
    String? currency,
    double? monthlyBudget,
    bool? smsOn,
    String? smsSince,
    List<String>? smsSeen,
    String? smsSnoozeUntil,
    Map<String, String>? merchantCats,
  }) =>
      ExpensesDoc(
        items: items ?? this.items,
        currency: currency ?? this.currency,
        monthlyBudget: monthlyBudget ?? this.monthlyBudget,
        smsOn: smsOn ?? this.smsOn,
        smsSince: smsSince ?? this.smsSince,
        smsSeen: smsSeen ?? this.smsSeen,
        smsSnoozeUntil: smsSnoozeUntil ?? this.smsSnoozeUntil,
        merchantCats: merchantCats ?? this.merchantCats,
      );
}

/// Compiled once: [money] runs per row inside build(), and a fresh
/// RegExp per call recompiles the pattern every time.
final _thousandsSep = RegExp(r'\B(?=(\d{3})+(?!\d))');
final _trailingZero = RegExp(r'0$');

/// Show money without trailing ".0" ("12", "12.5", "1,250").
String money(double v) {
  final neg = v < 0;
  final a = v.abs();
  final whole = a.truncate();
  final cents = ((a - whole) * 100).round();
  final w = whole.toString().replaceAllMapped(_thousandsSep, (_) => ',');
  final s = cents == 0 ? w : '$w.${cents.toString().padLeft(2, '0').replaceFirst(_trailingZero, '')}';
  return neg ? '-$s' : s;
}

class ExpensesNotifier extends SyncedDocNotifier<ExpensesDoc> {
  ExpensesNotifier() : super('expenses', const ExpensesDoc());

  static const _maxSeen = 800;

  @override
  ExpensesDoc decode(Map<String, dynamic> j) => ExpensesDoc(
        items: (j['items'] as List? ?? const [])
            .map((e) => Expense.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        currency: j['currency'] as String? ?? 'SAR',
        monthlyBudget: (j['monthlyBudget'] as num?)?.toDouble() ?? 0,
        smsOn: j['smsOn'] as bool? ?? false,
        smsSince: j['smsSince'] as String? ?? '',
        smsSeen: (j['smsSeen'] as List? ?? const []).cast<String>(),
        smsSnoozeUntil: j['smsSnoozeUntil'] as String? ?? '',
        merchantCats: (j['merchantCats'] as Map? ?? const {})
            .map((k, v) => MapEntry('$k', '$v')),
      );

  @override
  Map<String, dynamic> encode(ExpensesDoc d) => {
        'items': d.items.map((e) => e.toJson()).toList(),
        'currency': d.currency,
        'monthlyBudget': d.monthlyBudget,
        'smsOn': d.smsOn,
        'smsSince': d.smsSince,
        'smsSeen': d.smsSeen,
        'smsSnoozeUntil': d.smsSnoozeUntil,
        'merchantCats': d.merchantCats,
      };

  String _newId() => 'x${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  Expense add(String day, double amount, {String category = 'other', String note = '', String source = 'manual', String ref = ''}) {
    final e = Expense(
      id: _newId(),
      day: day,
      amount: amount.abs(),
      category: category,
      note: note.trim(),
      source: source,
      ref: ref,
    );
    save(state.copyWith(
      items: [...state.items, e],
      smsSeen: ref.isEmpty ? null : _seen([ref]),
    ));
    return e;
  }

  void update(Expense e) => save(state.copyWith(items: [for (final x in state.items) x.id == e.id ? e : x]));

  void remove(String id) => save(state.copyWith(items: state.items.where((e) => e.id != id).toList()));

  /// Undo a delete: the same expense, same id, back in the log.
  void restore(Expense e) {
    if (state.items.any((x) => x.id == e.id)) return;
    save(state.copyWith(items: [...state.items, e]));
  }

  void setCurrency(String c) => save(state.copyWith(currency: c));

  void setBudget(double b) => save(state.copyWith(monthlyBudget: b < 0 ? 0 : b));

  void setSms(bool on, {DateTime? since}) => save(state.copyWith(
        smsOn: on,
        smsSince: since != null ? since.toIso8601String() : (state.smsSince.isEmpty && on ? DateTime.now().toIso8601String() : null),
      ));

  void setSmsSince(DateTime d) => save(state.copyWith(smsSince: d.toIso8601String()));

  /// "Not now": pause the automatic prompt, keep everything unread.
  void snoozeSmsUntil(DateTime d) => save(state.copyWith(smsSnoozeUntil: d.toIso8601String()));

  /// Remember the category the user confirmed for a merchant, so the
  /// next bank message from the same shop arrives pre-categorised the
  /// way *they* chose — correcting the same merchant every month is
  /// exactly the friction automatic reading was meant to remove.
  void learnMerchants(Map<String, String> merchantToCategory) {
    final next = {...state.merchantCats};
    var changed = false;
    merchantToCategory.forEach((merchant, category) {
      final key = normalizeMerchantKey(merchant);
      if (key.isEmpty || next[key] == category) return;
      next[key] = category;
      changed = true;
    });
    if (!changed) return;
    // Cap the memory; oldest lessons fall off first (insertion order).
    while (next.length > 200) {
      next.remove(next.keys.first);
    }
    save(state.copyWith(merchantCats: next));
  }

  /// Forget one learned merchant (the user changed their mind).
  void forgetMerchant(String merchant) {
    final key = normalizeMerchantKey(merchant);
    if (!state.merchantCats.containsKey(key)) return;
    save(state.copyWith(merchantCats: {...state.merchantCats}..remove(key)));
  }

  /// Bank messages the user decided not to add.
  void skip(Iterable<String> refs) => save(state.copyWith(smsSeen: _seen(refs)));

  List<String> _seen(Iterable<String> refs) {
    final all = [...state.smsSeen, ...refs.where((r) => !state.smsSeen.contains(r))];
    return all.length > _maxSeen ? all.sublist(all.length - _maxSeen) : all;
  }
}

final expensesProvider = StateNotifierProvider<ExpensesNotifier, ExpensesDoc>((ref) {
  ref.watch(authUserIdProvider);
  return ExpensesNotifier();
});

/// The slice money surfaces actually render (flutter_performance: shrink
/// rebuild scope with `select`). Watching the whole doc rebuilt the panel
/// and the spending summary on changes they never show — SMS snooze/seen
/// fingerprints, learned merchants. The record only changes when the items
/// list identity, currency or budget changes, so unrelated doc writes no
/// longer rebuild them. Pinned by test/flow_perf_test.dart.
final expensePanelSliceProvider =
    Provider<({List<Expense> items, String currency, double monthlyBudget})>(
  (ref) => ref.watch(expensesProvider.select(
    (d) => (items: d.items, currency: d.currency, monthlyBudget: d.monthlyBudget),
  )),
);
