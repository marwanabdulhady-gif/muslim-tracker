# UX round — connectivity, automatic reading, performance (2026-12-26)

UX/logic only. No visual, colour, layout, drawing or room files touched;
existing widgets and styles reused, only state, copy and flow changed.
Branch `hill-climb/uxconn-2026-12-26` from `hill-climb/room-2026-12-26`,
local commit only, no push.

Skills applied: `app_hill_climb_rounds` (least-effort connection, measure
taps before/after, external ideas implemented in original code with
source+licence), `product_engineer_flow_audit` (traced tap counts and the
unhappy-path matrix: denial, revocation, failure, double-submit),
`async_safety` (no silent catch in the auto-import path — log with stack,
mounted/context.mounted guards after awaits, single-flight instead of
racing sheets).

## External ideas (ideas only, no code copied)

1. **Import reconciliation beyond exact ids** — Actual Budget
   (github.com/actualbudget/actual, MIT): import dedupes by imported id
   first, then fuzzy-matches similar date + same amount + similar payee,
   so a manually entered transaction is not duplicated by a later import.
   Cashew (github.com/jameskokoska/Cashew, GPL-3.0 — idea only, nothing
   copied) shows the same review-inbox shape for auto-transactions.
   Implemented originally as `likelyAlreadyRecorded` in
   `lib/logic/connectivity_flow.dart`: same amount, day within ±1
   (posting lag), merchant key overlapping the manual note. The import
   sheet shows the row with "looks already recorded by you" in its
   existing subtitle but does not pre-tick it; one tap re-includes.
2. **Single-flight + failure backoff for automatic sync/import** —
   flutter_offline_sync_manager (github.com/poojadev/flutter_offline_sync_manager,
   MIT): single-flight execution, exponential backoff with a cap, failed
   work parked visibly instead of silently dropped. Implemented
   originally as `AutoImportGate`: launch/resume cannot stack two
   confirmation sheets; an ineligible check (reading off, snoozed, no
   permission yet) consumes no throttle, so enabling in Settings and
   returning reads immediately; a failed read backs off 5→10→20→30 min
   instead of waiting the full 30-minute success throttle in silence.
3. **Permission denial is a state with one next step** — Android
   Developers permission guidance (developer.android.com, docs): explain
   before the prompt, and after denial route to the one place that can
   still grant it (app Settings) instead of re-prompting or going silent.
   Bank-SMS and notification denial now show that next step; the
   Connected card distinguishes "on in the app, phone permission off"
   from plain "Off".

## Flow cost before/after (traced through code)

- First bank value from Connected card: Enable → priming dialog Allow →
  OS Allow → confirm sheet = **3 taps** before value. After: the row
  itself explains benefit/privacy, so Enable → OS Allow → sheet =
  **2 taps**. Same for the money-settings switch (its subtitle already
  explained): **3 → 2 taps**. Entry points with no explanation (money
  panel bank button) keep the priming dialog — the OS prompt is never cold.
- Denial (bank or notifications): before, silent return, **0 next steps**
  (dead end). After: one message naming the single next step.
- Revoked bank permission: before, row said "Off" (wrong state). After:
  "On in the app, but the phone permission is off" + Enable.
- Enable-then-return: before, automatic check blocked up to **30 min**
  by a throttle burned at an ineligible launch. After: **immediate** on
  resume.
- Duplicate manual expense in import: before, pre-ticked (duplicate by
  default, user must notice and untick). After: not pre-ticked, labelled.
- Performance: automatic path parsed the inbox twice (`findSpendings` in
  the host, then again in the sheet over up to 400 messages). After:
  parsed once, result handed to the sheet (`prefound`).

## Files

- `lib/logic/connectivity_flow.dart` (new: gate, link state, fuzzy match)
- `lib/widgets/money/money_widgets.dart` (gate wiring, denial next step,
  explained entry points, prefound, duplicate pre-untick)
- `lib/widgets/settings/connected_card.dart` (honest bank state,
  notification denial next step)
- l10n: 5 keys ar+en in ARB + runtime map + regenerated gen-l10n output
- `test/connectivity_flow_test.dart` (new), one widget test in
  `test/expenses_test.dart`

## Verification

- `flutter analyze --no-pub`: 0 errors (301 pre-existing info lints,
  none introduced in touched files beyond the repo-wide pattern).
- Relevant tests: connectivity_flow + expenses + bank_sms + l10n_keys +
  ux_easy_access = **114 passed**.
