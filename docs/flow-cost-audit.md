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
| Quran portion (30-day khatma) | "✓ Today's portion · 21" chip → pages=goal + wird ticked | 1 | 0 | 0 | ≤1 ✓ (was 21) |
| Quran pages (no plan) | +10 chip per 10 pages | 1/10pg | 0 | 0 | was 10/10pg |
| Vitality manual steps 8,000 | open sheet → 8× +1000 → save | 10 | 0 | 1 | was 8,002 |
| Vitality manual sleep 420m | 7× +60 (in same sheet) | 7 | 0 | 0 | was 420 |
| Prayer / water / azkar / main task | re-traced 2026-12-25: 1-tap toggle / direct-set glass / 1-tap / inline + 1-tap complete | 1 | 0–1 | 0 | at budget ✓ |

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

- **Stepper quick-adds + portion infer (2026-12-25):** `NumberStepper` was
  ±1 only, so the daily khatma portion cost one tap per page (traced:
  ceil(604/30)=21 taps on a 30-day plan) and the vitality manual entry —
  the exit when health permission is denied — cost up to 8,000 taps for
  steps and 420 for sleep: a practical dead end the earlier audit missed.
  Now: opt-in `quickAdds` chips (fitness/salawat pattern) on Quran pages
  (+5/+10) and vitality (steps +500/+1000, sleep +30/+60, exercise
  +10/+30), plus a one-tap exact-set "✓ Today's portion · {goal}" chip
  that also ticks the wird. Traced after: portion 21→**1 tap**, 8,000
  steps 8,002→**10 taps** incl. open+save, sleep 420→**7**. XP unchanged
  (`updateQuranPages` awards by diff). Unhappy: chips clamp at max and
  disable there (double-submit cannot overshoot), portion chip is
  idempotent and disappears once reached, accidental +N recovers by
  long-press −N clamped at min (salawat precedent), empty=0 stays valid,
  offline is local Hive. Pinned in `test/flow_cost_stepper_test.dart`;
  `vitality_test.dart` finder moved from position to the Increase label.

## Ranked reductions (next)
1. Manual expense category defaults to last-used merchant category
   (merchant learning already exists for bank import) — saves 1 tap +
   1 decision on repeat merchants. Traced saving: 4→3 taps.
2. Amount keypad first-focus already; keep. Do not add confirmation
   dialogs where undo exists (expense delete already undoable).
3. Unhappy paths checked: empty amount blocked, double-submit guarded
   in bank sheet, offline = local-first (Hive), permission denied has
   manual-city / manual-entry exits — but the vitality manual exit was
   ±1-only (thousands of taps) until the quick-adds above; re-check any
   future manual exit by tap count, not by existence.
