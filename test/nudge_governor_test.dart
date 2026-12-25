import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/habit_reminders.dart';
import 'package:muslim_leader/logic/nudge_governor.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';

/// When the app is allowed to speak.
///
/// The brief asks for a proactive companion with "quiet hours, prioritisation
/// and easy opt-out". Auditing the app gave a split verdict, and these tests
/// hold both halves:
///
/// - **Opt-out was already excellent** — every reminder defaults to off — and
///   is not touched here.
/// - **Quiet hours and prioritisation did not exist at all.** Nothing could
///   answer "do not wake me", and nothing stopped four reminders landing within
///   minutes of each other on a busy evening.
void main() {
  const text = NudgeText('ع', 'ع', 'e', 'e');
  PlannedNudge n(int id, Nudge k, DateTime when) => PlannedNudge(id, k, when, text);

  group('opt-out was already right, and stays right', () {
    test('a fresh install asks for nothing at all', () {
      const p = ReminderPrefs();
      expect(p.any, isFalse);
      expect(p.prayers, isFalse);
      expect(p.azkar, isFalse);
      expect(p.water, isFalse);
      expect(p.exercise, isFalse);
      expect(p.silat, isFalse);
    });
  });

  group('quiet hours', () {
    test('are off until somebody turns them on', () {
      expect(QuietHours.off.enabled, isFalse);
      expect(QuietHours.off.covers(DateTime(2026, 12, 25, 3, 0)), isFalse);
    });

    test('an ordinary night window covers the middle of the night', () {
      const q = QuietHours(fromMinutes: 22 * 60, toMinutes: 6 * 60, enabled: true);
      expect(q.covers(DateTime(2026, 12, 25, 23, 30)), isTrue);
      expect(q.covers(DateTime(2026, 12, 25, 2, 0)), isTrue, reason: 'the window wraps over midnight');
      expect(q.covers(DateTime(2026, 12, 25, 5, 59)), isTrue);
      expect(q.covers(DateTime(2026, 12, 25, 6, 0)), isFalse, reason: 'the end is exclusive');
      expect(q.covers(DateTime(2026, 12, 25, 21, 59)), isFalse);
    });

    test('a window inside one day works too', () {
      const q = QuietHours(fromMinutes: 13 * 60, toMinutes: 15 * 60, enabled: true);
      expect(q.covers(DateTime(2026, 12, 25, 14, 0)), isTrue);
      expect(q.covers(DateTime(2026, 12, 25, 16, 0)), isFalse);
      expect(q.covers(DateTime(2026, 12, 25, 2, 0)), isFalse);
    });

    test('a zero-length window is not a window', () {
      const q = QuietHours(fromMinutes: 22 * 60, toMinutes: 22 * 60, enabled: true);
      expect(q.covers(DateTime(2026, 12, 25, 22, 0)), isFalse);
    });

    test('rubbish in storage falls back instead of throwing', () {
      expect(QuietHours.fromMap('nonsense'), QuietHours.off);
      expect(QuietHours.fromMap({'f': 99999, 't': 0, 'e': true}), QuietHours.off);
      expect(QuietHours.fromMap({'f': 1, 't': 2, 'e': 'yes'}), QuietHours.off);
      expect(QuietHours.fromMap(null), QuietHours.off);
    });

    test('a real choice survives a round trip', () {
      const q = QuietHours(fromMinutes: 21 * 60 + 30, toMinutes: 5 * 60, enabled: true);
      expect(QuietHours.fromMap(q.toMap()), q);
    });
  });

  group('inside quiet hours, nothing is delivered', () {
    const q = QuietHours(fromMinutes: 22 * 60, toMinutes: 6 * 60, enabled: true);

    test('and nothing is queued up for when the silence ends', () {
      // A burst at six in the morning would be worse than either the silence or
      // the interruption.
      final planned = [
        n(1, Nudge.water, DateTime(2026, 12, 25, 23, 0)),
        n(2, Nudge.water, DateTime(2026, 12, 26, 1, 0)),
        n(3, Nudge.water, DateTime(2026, 12, 26, 3, 0)),
      ];
      final g = governNudges(planned, quiet: q);
      expect(g.kept, isEmpty);
      expect(g.silencedByQuietHours.length, 3);
    });

    test('even the important one is silenced, because silence with an exception is not silence', () {
      final planned = [n(1, Nudge.silat, DateTime(2026, 12, 25, 23, 30))];
      final g = governNudges(planned, quiet: q);
      expect(g.kept, isEmpty);
      expect(g.silencedByQuietHours.single.kind, Nudge.silat);
    });

    test('but the daytime ones come through untouched', () {
      final planned = [
        n(1, Nudge.water, DateTime(2026, 12, 25, 10, 0)),
        n(2, Nudge.water, DateTime(2026, 12, 25, 23, 0)),
      ];
      final g = governNudges(planned, quiet: q);
      expect(g.kept.length, 1);
      expect(g.kept.single.when.hour, 10);
    });
  });

  group('when two things want the same moment, the more important one wins', () {
    test('a call to family outranks a glass of water', () {
      final when = DateTime(2026, 12, 25, 19, 0);
      final g = governNudges([n(1, Nudge.water, when), n(2, Nudge.silat, when)]);
      expect(g.kept.length, 1);
      expect(g.kept.single.kind, Nudge.silat);
      expect(g.droppedForCrowding.single.kind, Nudge.water);
    });

    test('and exercise outranks water too', () {
      final when = DateTime(2026, 12, 25, 18, 0);
      final g = governNudges([n(1, Nudge.water, when), n(2, Nudge.exercise, when)]);
      expect(g.kept.single.kind, Nudge.exercise);
    });

    test('the dropped one is dropped, not delayed', () {
      // Delaying it would mean a pile-up later, which is the thing we are
      // trying to prevent.
      final when = DateTime(2026, 12, 25, 19, 0);
      final g = governNudges([n(1, Nudge.water, when), n(2, Nudge.silat, when)]);
      expect(g.kept.single.when, when);
      expect(g.droppedForCrowding.single.when, when);
    });

    test('things far enough apart are both kept', () {
      final g = governNudges([
        n(1, Nudge.water, DateTime(2026, 12, 25, 10, 0)),
        n(2, Nudge.exercise, DateTime(2026, 12, 25, 18, 0)),
      ]);
      expect(g.kept.length, 2);
      expect(g.droppedForCrowding, isEmpty);
    });

    test('and twenty minutes is the gap', () {
      final a = DateTime(2026, 12, 25, 10, 0);
      final near = governNudges([n(1, Nudge.silat, a), n(2, Nudge.water, a.add(const Duration(minutes: 19)))]);
      expect(near.kept.length, 1);
      final far = governNudges([n(1, Nudge.silat, a), n(2, Nudge.water, a.add(const Duration(minutes: 21)))]);
      expect(far.kept.length, 2);
    });

    test('the order is deterministic, so it can be relied on', () {
      final when = DateTime(2026, 12, 25, 19, 0);
      final first = governNudges([n(1, Nudge.water, when), n(2, Nudge.silat, when)]);
      final again = governNudges([n(2, Nudge.silat, when), n(1, Nudge.water, when)]);
      expect(first.kept.single.kind, again.kept.single.kind);
    });
  });

  group('a prayer reminder always wins, even though it is scheduled elsewhere', () {
    test('a water nudge steps aside for a claimed moment', () {
      // Prayer and azkar are scheduled on their own path. Passing their times in
      // is what lets a habit nudge notice them and get out of the way.
      final asrReminder = DateTime(2026, 12, 25, 15, 20);
      final g = governNudges(
        [n(1, Nudge.water, DateTime(2026, 12, 25, 15, 25))],
        reserved: [asrReminder],
      );
      expect(g.kept, isEmpty);
      expect(g.droppedForCrowding.length, 1);
    });

    test('and one well away from it is kept', () {
      final g = governNudges(
        [n(1, Nudge.water, DateTime(2026, 12, 25, 17, 0))],
        reserved: [DateTime(2026, 12, 25, 15, 20)],
      );
      expect(g.kept.length, 1);
    });
  });

  group('the app can never produce a pile-up', () {
    test('the worst realistic day is bounded', () {
      // Water every hour from 9 to 22, plus exercise and the family call.
      final planned = <PlannedNudge>[
        for (var h = 9; h <= 22; h++) n(h, Nudge.water, DateTime(2026, 12, 25, h)),
        n(100, Nudge.exercise, DateTime(2026, 12, 25, 18)),
        n(101, Nudge.silat, DateTime(2026, 12, 25, 19)),
      ];
      final g = governNudges(planned);
      // Twenty minutes between each means at most three an hour could ever get
      // through, and in practice it is one, because they are on the hour.
      expect(mostInOneDay(g.kept), lessThanOrEqualTo(14));
      expect(g.kept.length + g.silencedByQuietHours.length + g.droppedForCrowding.length, planned.length,
          reason: 'nothing may vanish without being accounted for');
    });

    test('and every planned nudge is accounted for in exactly one bucket', () {
      const q = QuietHours(fromMinutes: 21 * 60, toMinutes: 7 * 60, enabled: true);
      final planned = <PlannedNudge>[
        for (var h = 6; h <= 23; h++) n(h, Nudge.water, DateTime(2026, 12, 25, h)),
      ];
      final g = governNudges(planned, quiet: q);
      final ids = [
        ...g.kept.map((e) => e.id),
        ...g.silencedByQuietHours.map((e) => e.id),
        ...g.droppedForCrowding.map((e) => e.id),
      ];
      expect(ids.toSet().length, ids.length, reason: 'no nudge may appear in two buckets');
      expect(ids.length, planned.length, reason: 'and none may disappear');
    });

    test('an empty plan is not a problem', () {
      final g = governNudges(const []);
      expect(g.isEmpty, isTrue);
      expect(mostInOneDay(const []), 0);
    });
  });

  test('kept nudges come back in time order, whatever order they went in', () {
    final g = governNudges([
      n(3, Nudge.water, DateTime(2026, 12, 25, 20, 0)),
      n(1, Nudge.silat, DateTime(2026, 12, 25, 9, 0)),
      n(2, Nudge.exercise, DateTime(2026, 12, 25, 14, 0)),
    ]);
    expect(g.kept.map((e) => e.when.hour).toList(), [9, 14, 20]);
  });

  group('the words never make her learn the vocabulary', () {
    test('every string the quiet-hours card needs exists in both languages', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      const keys = ['quietTitle', 'quietSub', 'quietSwitch', 'quietFrom', 'quietTo', 'quietWhat', 'quietOff'];
      for (final k in keys) {
        expect(en.get(k), isNot(k), reason: 'no English for "$k"');
        expect(ar.get(k), isNot(k), reason: 'no Arabic for "$k"');
      }
    });

    test('and none of them says "quiet hours" as a term', () {
      // The brief: nobody should have to understand internal terminology.
      // So it is «متكلّمنيش من … لحد …», not a feature name.
      final ar = AppLocalizations(const Locale('ar'));
      expect(ar.get('quietSwitch'), 'متكلّمنيش بين وقتين');
      expect(ar.get('quietTitle'), isNot(contains('ساعات هادية')));
      expect(AppLocalizations(const Locale('en')).get('quietSwitch').toLowerCase(), isNot(contains('quiet hours')));
    });

    test('it says plainly that prayer reminders are silenced too, and nothing is saved up', () {
      // Both of those are promises, and both are the kind of thing an app
      // quietly breaks. So they are said out loud and asserted here.
      expect(AppLocalizations(const Locale('ar')).get('quietWhat'), contains('ولا حتى تذكير بالصلاة'));
      expect(AppLocalizations(const Locale('ar')).get('quietWhat'), contains('مفيش حاجة بتتأجل'));
      expect(AppLocalizations(const Locale('en')).get('quietWhat').toLowerCase(), contains('not even a reminder to pray'));
      expect(AppLocalizations(const Locale('en')).get('quietWhat').toLowerCase(), contains('nothing is saved up'));
    });
  });
}
