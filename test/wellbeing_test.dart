import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/logic/coach_tone.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/wellbeing.dart';
import 'package:muslim_leader/providers/wellbeing_provider.dart';

import 'helpers/test_helper.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime(2026, 12, 23), noon = DateTime(2026, 12, 23, 12);
  // Hours count from the 23rd's midnight; the evening before is below zero.
  DateTime at(double h) => day.add(Duration(minutes: (h * 60).round()));
  Span use(double a, double b) => (from: at(a), to: at(b));

  Night? guess(List<Span> used, DateTime day, DateTime now) => guessNight(used, day, now, fajr: at(5.5));

  group('the night, from when the phone was in use', () {
    test('the longest time it was left alone', () {
      final n = guess([use(-3, -2.5), use(-1, 1.5), use(7, 7.2), use(9, 9.5)], day, noon)!;
      expect((n.from, n.to, n.sure), (at(1.5), at(7), false));
      expect(n.asleep, const Duration(hours: 5, minutes: 30));
    });

    test('up for Fajr and back to bed is one night, without the time awake', () {
      final n = guess([use(-2, -0.5), use(5.25, 5.5), use(8, 8.5)], day, noon)!;
      expect((n.from, n.to), (at(-0.5), at(8)));
      expect(n.asleep, const Duration(hours: 8, minutes: 15));
    });

    test('a quiet evening before one last look is not sleep', () {
      final n = guess([use(-5, -4), use(-1, -0.8), use(6, 6.5)], day, noon)!;
      expect(n.from, at(-0.8));
    });

    test('a working morning without the phone is not sleep, however long', () {
      final n = guess([use(-2, 1), use(6, 7.5), use(13.9, 14)], day, at(14))!;
      expect((n.from, n.to), (at(1), at(6)));
    });

    test('says nothing when it can’t tell', () {
      expect(guess([], day, noon), isNull);
      expect(guess([use(7, 8)], day, noon), isNull, reason: 'no use before the night');
      expect(guess([use(-1, 0), use(1, 2), use(3, 4), use(5, 6)], day, noon), isNull, reason: 'up all night');
      expect(guess([use(-2, -1)], day, at(4)), isNull, reason: 'still asleep');
    });
  });

  test('time on the phone is split at midnight', () {
    final spans = [use(-1, 0.5), use(10, 11)];
    expect(usedOn(spans, day), const Duration(minutes: 90));
    expect(usedOn(spans, DateTime(2026, 12, 22)), const Duration(hours: 1));
  });

  test('a bedtime after midnight belongs to the evening before', () {
    expect(bedtimeOn(day, 23 * 60 + 30), DateTime(2026, 12, 23, 23, 30));
    expect(bedtimeOn(day, 30), DateTime(2026, 12, 24, 0, 30));
  });

  group('what the coach talks about', () {
    WellTopic topic({Night? night, int phone = 0, int? usual, int moved = 0, double hour = 10}) => wellTopic(
        night: night, bedAt: 23 * 60 + 30, phone: Duration(minutes: phone), usual: usual == null ? null : Duration(minutes: usual), moved: moved, now: at(hour));

    test('a short night first, then a late one, and in the morning only', () {
      expect(topic(night: Night.told(at(2), at(7))), WellTopic.shortNight);
      expect(topic(night: Night.told(at(1), at(8.5))), WellTopic.lateNight);
      expect(topic(night: Night.told(at(-1), at(7))), WellTopic.goodNight);
      expect(topic(night: Night.told(at(2), at(7)), hour: 18, moved: 20), WellTopic.fine);
    });

    test('the phone is compared with the user’s own days', () {
      expect(topic(phone: 300), WellTopic.fine);
      expect(topic(phone: 300, usual: 200), WellTopic.muchPhone);
      expect(topic(phone: 210, usual: 200), WellTopic.fine);
    });

    test('no praise when nothing is known', () {
      expect(wellTopic(bedAt: 0, phone: null, moved: 0, now: at(10)), WellTopic.unknown);
    });

    test('moving comes up in the afternoon, until something is logged', () {
      expect(topic(hour: 11), WellTopic.fine);
      expect(topic(hour: 16), WellTopic.move);
      expect(topic(hour: 16, moved: 15), WellTopic.fine);
    });
  });

  test('every line has its words for him and for her, and no blanks left', () {
    for (final (a, b) in [...breakLines.values, ...bedLines.values]) {
      for (final s in [a, b]) {
        for (final her in [false, true]) {
          expect(s.named('مروان').of('ar', her: her), isNot(contains('{')));
        }
      }
    }
    expect(breakLines.keys.toList(), CoachTone.values, reason: 'the phone picks them by number');
    expect(bedLines.keys.toList(), CoachTone.values.take(3).toList());
  });

  test('bedtime reminders stop before Fajr', () {
    final nights = nightsAhead(at(1), 23 * 60 + 30, (d) => PrayerSchedule.of(cityById(null), d));
    expect(nights.first.$1, DateTime(2026, 12, 22, 23, 30), reason: 'tonight has already begun');
    for (final (a, b) in nights) {
      expect(b.difference(a), lessThan(const Duration(hours: 7)));
      expect(b.isAfter(a), isTrue);
    }
    expect(nights, hasLength(8));
  });

  test('a small habit is not reminded of twice', () {
    const s = WellbeingState(on: true, access: true, breaks: false);
    expect([for (final h in ['habit:sleep', 'habit:phone', 'habit:walk']) s.covers(h)], [true, false, false]);
    expect(s.copyWith(access: false).covers('habit:sleep'), isFalse, reason: 'nothing would be said');
  });

  group('kept on the phone', () {
    const channel = MethodChannel('muslim_leader/wellbeing');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var allowed = true;
    var spans = <Span>[];

    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      allowed = true;
      await openTestBoxes();
      messenger.setMockMethodCallHandler(channel, (call) async => switch (call.method) {
            'allowed' => allowed,
            'spans' => [for (final s in spans) ...[s.from.millisecondsSinceEpoch, s.to.millisecondsSinceEpoch]],
            _ => null,
          });
    });
    tearDown(() async {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
      await Hive.close();
    });

    test('reads nothing until it is turned on', () async {
      spans = [use(-2, -1), use(6, 7)];
      final n = WellbeingNotifier((_) => at(5.5));
      await n.refresh(noon);
      expect(n.state.nights, isEmpty);
      n.set(n.state.copyWith(on: true));
      await n.refresh(noon);
      expect(n.state.nightOf(day)!.asleep, const Duration(hours: 7));
      expect(n.state.phone[dayKey(day)], 60);
      expect(WellbeingNotifier((_) => at(5.5)).state.nightOf(day), n.state.nightOf(day), reason: 'still there next time');
    });

    test('the user’s own word stays, and so does what the phone has forgotten', () async {
      final n = WellbeingNotifier((_) => at(5.5))..set(const WellbeingState(on: true, phone: {'2026-12-22': 200}));
      final told = Night.told(at(0), at(6));
      n.tell(day, told);
      spans = [use(-2, -1), use(7, 7.5)];
      await n.refresh(noon);
      expect(n.state.nightOf(day), told);
      expect(n.state.phone['2026-12-22'], 200);
    });

    test('without the permission it still works by hand', () async {
      final n = WellbeingNotifier((_) => at(5.5))..set(const WellbeingState(on: true));
      allowed = false;
      await n.refresh(noon);
      expect(n.state.access, isFalse);
      expect(n.state.on, isTrue);
    });
  });
}
