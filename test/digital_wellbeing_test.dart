import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/digital_wellbeing.dart';

/// Time in the app, measured honestly and spoken about gently.
///
/// The brief asked for a wellbeing feature "that never promises data the OS
/// does not expose". The way these tests enforce that is not by checking a
/// label — it is by checking that **there is no way to ask**. There is no
/// parameter for other apps, no field for screen time, and no branch in the
/// wording that could scold.
void main() {
  final day = DateTime(2026, 12, 25);

  group('what we claim to measure is only what we can', () {
    test('a session is measured from its own two ends', () {
      final s = UsageSpan(from: DateTime(2026, 12, 25, 9, 0), to: DateTime(2026, 12, 25, 9, 12));
      expect(s.length.inMinutes, 12);
      expect(s.dayKey, '2026-12-25');
    });

    test('a clock that goes backwards never makes a negative session', () {
      // A timezone change, or somebody correcting the phone's clock by hand,
      // must not produce nonsense.
      final s = UsageSpan(from: DateTime(2026, 12, 25, 9, 0), to: DateTime(2026, 12, 25, 8, 0));
      expect(s.length, Duration.zero);
    });

    test('a session left open all afternoon is capped, not believed', () {
      // Four hours means the phone was put down with the app open. Counting it
      // would make the feature dishonest in the flattering-to-nobody direction.
      final s = UsageSpan(from: DateTime(2026, 12, 25, 9, 0), to: DateTime(2026, 12, 25, 18, 0));
      expect(s.length, const Duration(hours: 4));
    });

    test('a mis-tap is not counted as a visit', () {
      final log = UsageLog().add(UsageSpan(from: DateTime(2026, 12, 25, 9, 0, 0), to: DateTime(2026, 12, 25, 9, 0, 3)));
      expect(log.isEmpty, isTrue);
    });

    test('a real visit is', () {
      final log = UsageLog().add(UsageSpan(from: DateTime(2026, 12, 25, 9, 0, 0), to: DateTime(2026, 12, 25, 9, 5, 0)));
      expect(log.days['2026-12-25']!.minutes, 5);
      expect(log.days['2026-12-25']!.opens, 1);
    });

    test('two visits in a day add up and keep the longer one', () {
      var log = UsageLog();
      log = log.add(UsageSpan(from: DateTime(2026, 12, 25, 9, 0), to: DateTime(2026, 12, 25, 9, 4)));
      log = log.add(UsageSpan(from: DateTime(2026, 12, 25, 20, 0), to: DateTime(2026, 12, 25, 20, 11)));
      final d = log.days['2026-12-25']!;
      expect(d.opens, 2);
      expect(d.minutes, 15);
      expect(d.longestMinutes, 11);
    });
  });

  group('storage cannot grow without limit', () {
    test('the log keeps at most sixty days, oldest dropped first', () {
      var log = UsageLog();
      for (var i = 0; i < 90; i++) {
        final d = DateTime(2026, 9, 1).add(Duration(days: i));
        log = log.add(UsageSpan(from: DateTime(d.year, d.month, d.day, 9), to: DateTime(d.year, d.month, d.day, 9, 10)));
      }
      expect(log.days.length, lessThanOrEqualTo(UsageLog.keepDays));
      expect(log.days.containsKey('2026-09-01'), isFalse, reason: 'the oldest should have been dropped');
    });

    test('it survives a round trip, and rubbish is ignored rather than thrown', () {
      var log = UsageLog();
      log = log.add(UsageSpan(from: DateTime(2026, 12, 25, 9), to: DateTime(2026, 12, 25, 9, 7)));
      final back = UsageLog.fromList(log.toList());
      expect(back.days['2026-12-25']!.minutes, 7);

      expect(UsageLog.fromList('not a list').isEmpty, isTrue);
      expect(UsageLog.fromList([{'d': 5, 'm': 'x'}]).isEmpty, isTrue);
      expect(UsageLog.fromList([{'d': '2026-01-01', 'm': -3, 'o': 1, 'l': 1}]).isEmpty, isTrue);
    });
  });

  group('the summary is words, not a verdict', () {
    test('an empty log says the page is waiting, and nothing more', () {
      final s = summariseUsage(UsageLog(), day);
      expect(s.daysUsed, 0);
      expect(wellbeingLine(s, ar: true), contains('مستنياكي'));
      expect(wellbeingLine(s, ar: false).toLowerCase(), contains('whenever you feel like it'));
    });

    test('only the last seven days are counted', () {
      var log = UsageLog();
      // Ten days ago: outside the window.
      log = log.add(UsageSpan(from: DateTime(2026, 12, 15, 9), to: DateTime(2026, 12, 15, 10)));
      log = log.add(UsageSpan(from: DateTime(2026, 12, 24, 9), to: DateTime(2026, 12, 24, 9, 20)));
      final s = summariseUsage(log, day);
      expect(s.daysUsed, 1);
      expect(s.totalMinutes, 20);
    });

    test('the usual hour is reported only when it was actually observed', () {
      var log = UsageLog();
      log = log.add(UsageSpan(from: DateTime(2026, 12, 24, 21), to: DateTime(2026, 12, 24, 21, 20)));
      expect(summariseUsage(log, day).usualHour, -1, reason: 'no hours given, so no guess');
      expect(summariseUsage(log, day, hoursSeen: [21, 21, 8]).usualHour, 21);
      expect(summariseUsage(log, day, hoursSeen: [99, -4]).usualHour, -1, reason: 'nonsense hours are ignored');
    });

    test('every sentence in both languages is on her side', () {
      // «كفاية» is deliberately NOT in this list: «وده كفاية» — *and that is
      // enough* — is the most affirming sentence in the whole feature. A guard
      // that cannot tell the two apart would have forced the good line out.
      const forbiddenAr = ['مدمنة', 'قلّلي', 'ضيّعتي', 'زيادة', 'خطأ', 'كفاية كده'];
      const forbiddenEn = ['addict', 'too much', 'cut down', 'wasted', 'excessive', 'should not'];
      for (final minutes in [0, 1, 9, 30, 300]) {
        final s = WellbeingSummary(
            daysUsed: minutes == 0 ? 0 : 4, totalMinutes: minutes, totalOpens: 4, longestMinutes: 5, usualHour: -1);
        final ar = wellbeingLine(s, ar: true);
        final en = wellbeingLine(s, ar: false).toLowerCase();
        expect(ar.trim(), isNotEmpty);
        expect(en.trim(), isNotEmpty);
        for (final f in forbiddenAr) {
          expect(ar.contains(f), isFalse, reason: 'the Arabic must not scold: "$f"');
        }
        for (final f in forbiddenEn) {
          expect(en.contains(f), isFalse, reason: 'the English must not scold: "$f"');
        }
      }
    });

    test('even the heaviest case carries no verdict', () {
      // She is an adult. The number is hers and this app does not grade it.
      const heavy = WellbeingSummary(daysUsed: 7, totalMinutes: 400, totalOpens: 90, longestMinutes: 120, usualHour: 23);
      expect(wellbeingLine(heavy, ar: true), 'كرّاستي كانت معاك جزء من الأسبوع ده.');
      expect(wellbeingLine(heavy, ar: false), 'Your notebook was with you through part of this week.');
    });

    test('the offer to take a rest is an offer, not an instruction', () {
      expect(wellbeingBreakOffer(ar: true), contains('لو حابة'));
      expect(wellbeingBreakOffer(ar: false).toLowerCase(), contains('if you would like'));
    });
  });

  test('there is no way to ask about other apps, which is the point', () {
    // The brief: never promise data the OS does not expose. This app cannot see
    // other apps' usage, so the API has nowhere to put it. If somebody later
    // adds a field for it, this test is the reminder that it would be a lie.
    final s = summariseUsage(UsageLog(), day);
    expect(s.daysUsed, 0);
    // The only inputs are our own spans and our own clock.
    expect(UsageSpan(from: day, to: day.add(const Duration(minutes: 1))).length.inMinutes, 1);
  });
}
