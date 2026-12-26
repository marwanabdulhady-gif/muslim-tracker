# Easy access — the standard

Granting access should feel as easy as it does in the tools people already
trust: tap, understand, done — and just as easy to undo. This is the UX bar
for first run and every permission in Muslim Tracker.

## Rules

1. **Value before account or permission.** The journal works fully as a
   guest; an account is only ever offered later, for backup.
2. **One permission at a time, in context.** Never a bundle, never on first
   launch, never as a side effect of something else (restoring a backup
   must not fire a notification prompt).
3. **Explain before the OS prompt (priming).** Plain words: what it is for,
   what stays on the phone, and the no-permission way out. Location and
   bank-SMS both prime; notifications explain at the toggle.
4. **Defer anything not needed now.** Every permission is optional and the
   app stays useful without it (pick a city by hand, log expenses by hand).
5. **State is always visible and reversible.** Settings → "What's
   connected" lists account, notifications, location and bank messages with
   honest on/off state and how to undo each.

## Steps to first value (counted 2026-12-25)

| Path | Taps | Typing | Permissions |
| --- | --- | --- | --- |
| First launch → guest → onboarding defaults (Next, Next, Start) → Today with prayer times | 4 | 0 | 0 |
| Same, choosing role + habits + city deliberately | 4 + choices | 0 | 0 |
| Optional: use my location for the city | +2 (chip, Allow once) + OS prompt | 0 | 1, primed |
| Optional: prayer/azkar reminders | +1 toggle in Settings | 0 | 1, in context |
| Optional: bank messages | +2 (open, Allow) + OS prompt | 0 | 1, primed |

No skip button on onboarding by design: the three steps are defaults-only
taps, and skipping risks a wrong role or wrong city — which means wrong
prayer times, the opposite of first value.

## Health row (2026-12-25)

"What's connected" now shows the health store's real state with exactly
one next step per state: not wired yet → the honest hint and the working
alternative (add-health link / manual entry), no dead button; available
→ priming text first (nothing read without your tap, nothing saved
without your confirmation) and one "Turn on" that asks permission once;
granted from the card → "On" and the button disappears; denied → "nothing
was read" with the same button as the way back. Availability alone is
never shown as "On" (iOS hides read denial). Every row also carries a
status dot plus the state in words for screen readers — state is never
colour-only. Checking availability on opening Settings never prompts and
never reads health data.
