/// Order of the coach button's quick actions, by time of day.
///
/// The same five actions always exist — nothing is hidden — but what a
/// thumb reaches for at 7am (log the day, water) is not what it reaches
/// for at 11pm (the urge timer, a quiet word). Ordering by context
/// saves the scan without removing anything.
enum CoachQuickAction { chat, log, recovery, water, urge }

List<CoachQuickAction> coachActionsForHour(int hour) {
  if (hour >= 5 && hour < 12) {
    // Morning: start the day, drink water, then talk.
    return const [
      CoachQuickAction.log,
      CoachQuickAction.water,
      CoachQuickAction.chat,
      CoachQuickAction.recovery,
      CoachQuickAction.urge,
    ];
  }
  if (hour >= 12 && hour < 18) {
    // Afternoon: talk first, keep logging.
    return const [
      CoachQuickAction.chat,
      CoachQuickAction.log,
      CoachQuickAction.water,
      CoachQuickAction.recovery,
      CoachQuickAction.urge,
    ];
  }
  if (hour >= 18 && hour < 23) {
    // Evening: wind down — recovery and the urge timer rise.
    return const [
      CoachQuickAction.chat,
      CoachQuickAction.recovery,
      CoachQuickAction.urge,
      CoachQuickAction.log,
      CoachQuickAction.water,
    ];
  }
  // Night: the quiet hours — urge first, no lecture.
  return const [
    CoachQuickAction.urge,
    CoachQuickAction.recovery,
    CoachQuickAction.chat,
    CoachQuickAction.water,
    CoachQuickAction.log,
  ];
}
