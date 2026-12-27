import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/page_lines.dart';
import 'package:muslim_leader/data/together_lines.dart';
import 'package:muslim_leader/logic/together.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/widgets/illustrations/coach_pose.dart';
import 'package:muslim_leader/widgets/illustrations/figures.dart';

void main() {
  DailyEntry day() => DailyEntry.createDefault('2026-06-10_adultMale_guest');
  DailyEntry prayed(String k) => day().copyWith(prayerStatus: {...day().prayerStatus, k: PrayerDetails(fard: true)});

  group('what is left to do together', () {
    test('the prayer whose time it is, until it is recorded', () {
      expect(deedOn('prayer', day(), currentFard: 'asr'), Deed.prayer);
      expect(deedOn('prayer', day()), isNull);
      expect(deedOn('prayer', prayed('asr'), currentFard: 'asr'), isNull);
    });

    test('no prayer or Quran on a day of rest, and no water while fasting', () {
      expect(deedOn('prayer', day(), currentFard: 'asr', resting: true), isNull);
      expect(deedOn('quran', day(), resting: true), isNull);
      expect(deedOn('water', day(), fasting: true), isNull);
      expect(deedOn('water', day()), Deed.water);
    });

    test('a task once there is one', () {
      expect(deedOn('tasks', day()), isNull);
      expect(deedOn('tasks', day().copyWith(mainTask: 'write')), Deed.task);
      expect(deedOn('tasks', day().copyWith(mainTask: 'write', mainTaskCompleted: true)), isNull);
    });

    test('every deed has a page, words and both genders where they differ', () {
      for (final d in Deed.values) {
        expect(pageLines, contains(d.page));
        final w = deedWords[d]!;
        for (final s in [w.ask, w.call, w.title, w.line, w.done]) {
          expect(s.of('ar'), isNotEmpty);
          expect(s.of('en'), isNotEmpty);
        }
      }
    });
  });

  group('the coach does the same along with the user', () {
    CoachMood? move(DailyEntry after, {bool resting = false, bool fasting = false, Map<String, CoachMood> habits = const {}}) =>
        actFor(day(), after, resting: resting, fasting: fasting, habits: habits)?.move;
    DailyEntry did(String key) => day().copyWith(roleSpecificTasks: {key: true});

    test('each thing has its own move', () {
      expect(move(prayed('fajr')), CoachMood.dua);
      expect(move(day().copyWith(waterIntake: 1)), CoachMood.water);
      expect(move(day().copyWith(quranPages: 1)), CoachMood.read);
      expect(move(day().copyWith(fitnessDuration: 10)), CoachMood.run);
      expect(move(day().copyWith(fitnessDuration: 10), resting: true), CoachMood.stretch);
      expect(move(day().copyWith(silatRahim: true)), CoachMood.call);
      expect(move(did('cooking')), CoachMood.sweep);
      expect(move(did('buy milk')), CoachMood.write);
      expect(move(did('habit:teeth'), habits: {'habit:teeth': CoachMood.brush}), CoachMood.brush);
    });

    test('it never drinks or eats while fasting', () {
      expect(move(day().copyWith(waterIntake: 1), fasting: true), isNull);
      expect(move(did('habit:x'), fasting: true, habits: {'habit:x': CoachMood.water}), isNull);
    });

    test('nothing new, nothing done', () {
      expect(actFor(day().copyWith(waterIntake: 2), day().copyWith(waterIntake: 1)), isNull);
    });
  });

  test('a prayer begins and ends standing, and goes down to the ground', () {
    expect(posePray(0).side!.hip, SideStance.stand.hip);
    expect(posePray(1).side!.head, SideStance.stand.head);
    expect(posePray(0.65).side!.head, SideStance.prostrate.head);
    expect(posePray(0.4).side!.shoulder, SideStance.bow.shoulder);
  });
}
