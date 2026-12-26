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
1. ~~Manual expense category defaults to last-used merchant category~~
   — done 2026-12-26 via note inference (below).
2. Amount keypad first-focus already; keep. Do not add confirmation
   dialogs where undo exists (expense delete already undoable).
3. Unhappy paths checked: empty amount blocked, double-submit guarded
   in bank sheet, offline = local-first (Hive), permission denied has
   manual-city / manual-entry exits — but the vitality manual exit was
   ±1-only (thousands of taps) until the quick-adds above; re-check any
   future manual exit by tap count, not by existence.

## Round 2026-12-26 — five journeys re-traced, two most expensive reduced

Counting convention: from the Today overview, adult role; opening a
section tile counts 1 tap; typing characters are not taps (fields and
decisions counted separately). No visual/layout/colour change in this
round — input behaviour only.

| Journey | Traced path | Taps | Fields | Decisions |
|---|---|---|---|---|
| Prayer (current) | Today stamp "✓ prayed" (auto on-time) | 1 | 0 | 0 |
| Prayer (pending bulk) | Today "log them all" + undo snackbar | 1 | 0 | 0 |
| Manual expense (new, no note) | section → Add → amount (autofocus, category = last-used) → keyboard Done | 3 | 1 | 1 |
| Manual expense (repeat last) | section → labelled repeat row (+ undo) | 2 | 0 | 0 |
| Task (add todo) | section → tap field → type → Done (field stays focused: next todo = type + Done) | 3, then 1 each | 1 | 1 |
| Task (main/focus) | section → tap field → type (autosaves per keystroke) → Done dismisses keyboard | 3 | 1 | 1 |
| Task (complete) | section → tap row | 2 | 0 | 0 |
| Water | section → tap glass dot (direct-set) | 2 | 0 | 0 |
| Quran wird (khatma plan) | section → "✓ today's portion" chip (also ticks wird) | 2 | 0 | 0 |
| Quran wird (no plan, 20 pages) | section → 2× +10 → wird check | 4 | 0 | 0 |

### Most expensive, before → after

1. **Manual vitality exact values (permission-denied exit) — was the
   dead end.** Quick-add chips cannot land on an exact value:
   8,432 steps = 8×+1000, +500, 68×−1 = 77 taps (+ open sheet + save
   = **79**); 443 sleep minutes = 7×+60 + 23×+1 = 30 (+2 = **32**);
   all three metrics exact (8,432 / 443 / 47) = **118 taps**.
   Fix: the stepper value is now typeable in place (`editable:` opt-in
   on vitality ×3, Quran pages, fitness minutes — same number, same
   spot, no new surface). Tap value (selects all) → type → Done.
   After: steps **79 → 5 taps + 1 field**; all three **118 → 11 taps
   + 3 fields**. Eastern-Arabic digits accepted; commit clamps to
   min–max, happens on Done *and* on tap-outside (tapping Save does
   not unfocus by itself — a typed number must not be eaten), and an
   empty/invalid entry reverts instead of zeroing. Live-commit while
   typing was rejected: intermediate values (2 → 23 pages) would
   inflate Quran XP, which awards by diff.
2. **Quran pages exact, no plan:** 23 pages + wird check =
   section + 2×+10 + 3×+1 + check = **7 taps → 5** (section, tap
   value, type, Done, check) via the same editable stepper. Round
   numbers stay cheaper on chips (20 pages = 4) — both paths kept.
3. **Manual expense, known note, category ≠ last-used:** section →
   Add → note field → type → category chip → Done = **5 taps + 2
   fields → 4 taps**. The category now follows a known note as it is
   typed (`categoryForNote`: learned merchant mapping first, then the
   most recent expense with the same normalised note) until the user
   picks a category by hand — a manual pick is never overridden, and
   editing an existing expense never re-infers. Unknown notes keep
   the last-used default, unchanged.

Prayer, water, task-complete and plan-portion were already at budget
(1–2 taps, 0 decisions) and were left alone. Pinned in
`test/flow_cost_uxflow_test.dart` (typing, Arabic digits, clamp,
empty-revert, tap-outside commit, note inference + manual override).
