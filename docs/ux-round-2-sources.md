# UX round 2 — external ideas, original code

Searched 2026-12-26. Ideas only; no code copied from any of these.

| Source | Licence | Idea taken | Where it landed |
|---|---|---|---|
| knshielim/HabitTracker ("Sprig") | MIT | Welcome back after quiet days without guilt; offer the steadiest habit as a tiny first win | `ReturnCard`: no-blame greeting after ≥3 quiet days, one-tap glass of water, wave-away once |
| ZZELAV/ediurnum | AGPL-3.0 | Weekly review suggested when about a week passed without one, with "Write it now" / "Not today" | `WeeklyReviewPrompt` on Insights: offered for last week / late current week, snoozable, one tap to the existing sheet |
| ADez3/sabeeli | GPL-3.0 | Prayer notifications clear themselves when the next prayer begins — remind only about what is still pending | Azkar reminders now skip azkar already done today (prayer reminders already did) |
| muslimtify-org/muslimtify | GPL-3.0 | On wake, stay quiet about long-past prayers instead of replaying them | Same missing-only rule; no catch-up pings added |
| scastiel/kado (via getkado.app) | MIT | A score that nudges instead of a streak that resets | Not implemented: كراستي already has streak-grace copy; changing scoring is a product decision for Marwan |

Flow cost (traced in code, product_engineer_flow_audit):
- Weekly review before: Today → switch period to week (1 tap) → scroll → tap
  open (1), or Friday-only card outside the default room view. After:
  Insights tab (1) → tap open (1), no scroll. 3 taps + scroll + knowing
  where it hid → 2 taps.
- Restarting after a gap before: find the water section in the room/cards
  (scroll + tap corner) → tap +. After: 1 tap on the return card.
