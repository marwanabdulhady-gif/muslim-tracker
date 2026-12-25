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

## Ranked reductions (next)
1. Manual expense category defaults to last-used merchant category
   (merchant learning already exists for bank import) — saves 1 tap +
   1 decision on repeat merchants. Traced saving: 4→3 taps.
2. Amount keypad first-focus already; keep. Do not add confirmation
   dialogs where undo exists (expense delete already undoable).
3. Unhappy paths checked: empty amount blocked, double-submit guarded
   in bank sheet, offline = local-first (Hive), permission denied has
   manual-city / manual-entry exits. No dead ends found in traced flows.
