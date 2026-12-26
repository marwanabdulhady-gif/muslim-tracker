library;

/// Three quiet-return rules, in original code, inspired by ideas seen in
/// external open-source habit/journal apps (see docs/ux-round-2-sources.md):
/// a no-blame welcome after a gap, a calm weekly-review prompt that can be
/// snoozed, and reminders only for what is still missing. Pure logic, so
/// every rule is testable without a phone.

DateTime _day(DateTime v) => DateTime(v.year, v.month, v.day);

String dayKeyOf(DateTime v) =>
    '${v.year.toString().padLeft(4, '0')}-${v.month.toString().padLeft(2, '0')}-${v.day.toString().padLeft(2, '0')}';

/// Days of quiet before the welcome-back card is worth showing. One or two
/// missed days are ordinary life and need no ceremony; the existing
/// streak-grace copy already covers them.
const int kReturnGapDays = 3;

/// Whether to greet a return today.
///
/// [lastRecorded] is the newest day with anything written in it, before
/// today. [dismissedFor] is the day-key of the last-recorded day the person
/// already waved away, so one return is greeted once, not every morning
/// until they log something. [todayStarted] hides the card the moment today
/// has anything in it — the tiny first win already happened.
bool returnCardDue({
  required DateTime today,
  required DateTime? lastRecorded,
  required String? dismissedFor,
  required bool todayStarted,
}) {
  if (todayStarted || lastRecorded == null) return false;
  final gap = _day(today).difference(_day(lastRecorded)).inDays;
  if (gap < kReturnGapDays) return false;
  return dismissedFor != dayKeyOf(lastRecorded);
}

/// Which week's review to offer, or null for "stay quiet".
///
/// The review used to exist only on Friday, and only outside the default
/// room view, so most people never met it. Now it is offered calmly when
/// there is something fair to review: late in the current week, or for the
/// week that just ended. [openedWeekKey] is the week-start day-key whose
/// review was already opened, [snoozedUntil] is the day-key before which
/// "not today" keeps it away. Two logged days minimum, matching the review
/// card's own fairness floor.
DateTime? weeklyReviewWeek({
  required DateTime today,
  required DateTime currentWeekStart,
  required int loggedThisWeek,
  required int loggedLastWeek,
  required String? openedWeekKey,
  required String? snoozedUntil,
}) {
  final t = _day(today);
  if (snoozedUntil != null && dayKeyOf(t).compareTo(snoozedUntil) < 0) {
    return null;
  }
  final start = _day(currentWeekStart);
  final daysIntoWeek = t.difference(start).inDays;
  final candidates = <(DateTime, int)>[
    if (daysIntoWeek >= 4) (start, loggedThisWeek),
    (start.subtract(const Duration(days: 7)), loggedLastWeek),
  ];
  for (final (week, logged) in candidates) {
    if (logged < 2) continue;
    if (openedWeekKey == dayKeyOf(week)) continue;
    return week;
  }
  return null;
}

/// A reminder is only for what is still missing. Prayer reminders already
/// skip prayers logged today; azkar reminders did not, so a finished
/// morning azkar still produced a "morning azkar" ping.
bool azkarReminderNeeded({required bool isToday, required bool doneToday}) =>
    !isToday || !doneToday;
