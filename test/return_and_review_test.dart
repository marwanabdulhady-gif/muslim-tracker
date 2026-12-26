import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/return_and_review.dart';

/// UX round 2 rules: no-blame return, calm weekly review, missing-only
/// reminders. Ideas from external repos, original code (docs/ux-round-2-sources.md).
void main() {
  final today = DateTime(2026, 12, 26); // Saturday

  group('return card', () {
    test('greets a return after three quiet days', () {
      expect(
        returnCardDue(
            today: today,
            lastRecorded: DateTime(2026, 12, 21),
            dismissedFor: null,
            todayStarted: false),
        isTrue,
      );
    });
    test('one or two missed days need no ceremony', () {
      for (final back in [1, 2]) {
        expect(
          returnCardDue(
              today: today,
              lastRecorded: today.subtract(Duration(days: back)),
              dismissedFor: null,
              todayStarted: false),
          isFalse,
        );
      }
    });
    test('never nags: waved away once, gone for that return', () {
      expect(
        returnCardDue(
            today: today,
            lastRecorded: DateTime(2026, 12, 21),
            dismissedFor: '2026-12-21',
            todayStarted: false),
        isFalse,
      );
      // A later return is a new greeting.
      expect(
        returnCardDue(
            today: DateTime(2027, 1, 10),
            lastRecorded: DateTime(2027, 1, 5),
            dismissedFor: '2026-12-21',
            todayStarted: false),
        isTrue,
      );
    });
    test('hidden once today has started, and for a fresh journal', () {
      expect(
        returnCardDue(
            today: today,
            lastRecorded: DateTime(2026, 12, 21),
            dismissedFor: null,
            todayStarted: true),
        isFalse,
      );
      expect(
        returnCardDue(
            today: today,
            lastRecorded: null,
            dismissedFor: null,
            todayStarted: false),
        isFalse,
      );
    });
  });

  group('weekly review prompt', () {
    DateTime? ask({
      DateTime? on,
      int thisWeek = 0,
      int lastWeek = 3,
      String? opened,
      String? snoozed,
    }) =>
        weeklyReviewWeek(
          today: on ?? today,
          currentWeekStart: DateTime(2026, 12, 26),
          loggedThisWeek: thisWeek,
          loggedLastWeek: lastWeek,
          openedWeekKey: opened,
          snoozedUntil: snoozed,
        );

    test('offers last week on the first day of a new week', () {
      expect(ask(), DateTime(2026, 12, 19));
    });
    test('needs two logged days to say something fair', () {
      expect(ask(lastWeek: 1), isNull);
    });
    test('already opened: quiet', () {
      expect(ask(opened: '2026-12-19'), isNull);
    });
    test('"not today" snoozes to tomorrow, then returns', () {
      expect(ask(snoozed: '2026-12-27'), isNull);
      expect(ask(on: DateTime(2026, 12, 27), snoozed: '2026-12-27'),
          DateTime(2026, 12, 19));
    });
    test('late in the current week it offers the current week first', () {
      expect(
        weeklyReviewWeek(
          today: DateTime(2026, 12, 31),
          currentWeekStart: DateTime(2026, 12, 26),
          loggedThisWeek: 4,
          loggedLastWeek: 3,
          openedWeekKey: null,
          snoozedUntil: null,
        ),
        DateTime(2026, 12, 26),
      );
    });
  });

  group('missing-only azkar reminder', () {
    test('done today means no ping today', () {
      expect(azkarReminderNeeded(isToday: true, doneToday: true), isFalse);
      expect(azkarReminderNeeded(isToday: true, doneToday: false), isTrue);
    });
    test('future days are still scheduled', () {
      expect(azkarReminderNeeded(isToday: false, doneToday: true), isTrue);
    });
  });
}
