# Flow cost audit — كراستي (product_engineer_flow_audit)

Traced through real code, not impression. Numbers are traced taps/fields;
no seconds promised.

| Flow | Path in code | Taps | Fields | Decisions | Budget |
|---|---|---|---|---|---|
| Bank expense (auto-read) | AutoBankImportHost sheet → confirm | 1 | 0 | 1 (confirm) | ≤1 tap ✓ |
| Manual expense | ExpensePanel tap → showExpenseSheet → amount → category → save | 4 | 1 | 2 | ≤4 |
| Expense via assistant | propose_expense link → confirmation sheet → confirm | 1 | 0 | 1 | ≤1 ✓ |
| Task via assistant | propose_task link → confirm | 1 | 0 | 1 | ≤1 ✓ |
| Water (widget) | home widget tap | 1 | 0 | 0 | ≤1 ✓ |
| Expense (widget) | home widget 💸 → sheet → amount → save | 3 | 1 | 1 | ≤3 ✓ |
| Repeat last expense | ExpensePanel "Repeat {n} {c} · category/note" tap → recorded + undo snackbar | 1 | 0 | 0 | ≤1 ✓ |
| Manual expense (keyboard) | sheet → amount → keyboard Done (same save path as Save button) | 2 | 1 | 1 | ≤2 ✓ |

## Done since this audit
- Manual expense category defaults to last-used category (`lastUsedCategory`).
- **Repeat last expense (2026-12-25):** one tap on a labelled button in
  ExpensePanel records the same amount/category/note for today, with undo
  instead of a confirmation dialog. Traced: open sheet (1) + type amount
  (1 field) + save (1) = 2 taps + 1 field + 1 decision → **1 tap, 0 fields,
  0 decisions**. The label shows the exact amount/category/note, so no
  information is hidden to buy the tap. A bank-sourced last expense repeats
  as manual with no bank fingerprint. Pinned in `test/flow_perf_test.dart`.
- **Keyboard Done saves (2026-12-25):** amount/note fields submit through
  the same validated save path as the Save button; tap count is unchanged
  (Done replaces Save) but the reach past the keyboard is gone. Prayer
  (1 tap, auto on-time, log-pending bulk) and main task (inline, carry-over
  automatic, 1-tap complete) were re-traced and are already at budget.

## Ranked reductions (next)
1. Manual expense category defaults to last-used merchant category
   (merchant learning already exists for bank import) — saves 1 tap +
   1 decision on repeat merchants. Traced saving: 4→3 taps.
2. Amount keypad first-focus already; keep. Do not add confirmation
   dialogs where undo exists (expense delete already undoable).
3. Unhappy paths checked: empty amount blocked, double-submit guarded
   in bank sheet, offline = local-first (Hive), permission denied has
   manual-city / manual-entry exits. No dead ends found in traced flows.
