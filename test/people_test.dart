import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/meetings.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/data/ideas.dart';
import 'package:muslim_leader/logic/coach_look.dart';
import 'package:muslim_leader/logic/day_line.dart';
import 'package:muslim_leader/logic/family_look.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';

void main() {
  test('a relative keeps how they were dressed, their colour, and who they are', () {
    const r = Relative(id: 'a', name: 'Noor', relation: 'cousin', her: true, ink: 3);
    final dressed = r.copyWith(look: const CoachLook(person: 4, glasses: true).encode());
    final back = Relative.fromJson(dressed.toJson());
    expect(lookOf(back), const CoachLook(person: 4, glasses: true));
    expect((back.ink, isHer(back)), (3, true));
  });

  test('relatives saved before still open, and each gets a colour of their own', () {
    final doc = RelativesDoc.fromJson({
      'people': [
        {'id': 'a', 'name': 'Mum', 'relation': 'mother'},
        {'id': 'b', 'name': 'Dad', 'relation': 'father'},
      ],
    });
    expect([for (final p in doc.people) isHer(p)], [true, false]);
    expect(inkOf(doc, doc.people[0]), isNot(inkOf(doc, doc.people[1])));
  });

  test('someone misses you after two weeks, and never if you have not begun', () {
    const doc = RelativesDoc(done: {
      '2026-12-01': {'a': 'call'},
      '2026-12-20': {'b': 'visit'},
    });
    expect([for (final id in ['a', 'b', 'c']) doc.misses(id, '2026-12-23')], [true, false, false]);
  });

  test('an idea stays away for more than a week, and no two are the same', () {
    expect(ideas.map((i) => i.id).toSet().length, ideas.length);
    expect(ideas.map((i) => i.text.ar).toSet().length, ideas.length);
    for (final someone in [true, false]) {
      final seen = <String>{};
      for (var d = 0; d < 9; d++) {
        for (final i in ideasFor(DateTime(2026, 12, 23 + d), someone: someone)) {
          expect(seen.add(i.id), isTrue, reason: '${i.id} came back on day $d');
        }
      }
    }
  });

  test('the ideas change with the day, and leave relatives out when there are none', () {
    final day = DateTime(2026, 12, 23);
    final a = ideasFor(day, someone: true), b = ideasFor(day.add(const Duration(days: 1)), someone: true);
    expect(a.map((i) => i.id).toSet().length, 7);
    expect(a.map((i) => i.id).toSet().intersection(b.map((i) => i.id).toSet()), isEmpty);
    for (var d = 0; d < 20; d++) {
      expect(ideasFor(day.add(Duration(days: d)), someone: false).where((i) => i.kind == IdeaKind.person), isEmpty);
    }
  });

  test('a meeting is on its own day only, behind once its time has come', () {
    final day = DateTime(2026, 12, 21), s = PrayerSchedule.of(cityById(null), day);
    final m = Meeting(id: 'm', at: DateTime(2026, 12, 21, 17), who: 'Mona');
    expect(Meeting.fromJson(m.toJson())!.at, m.at);
    DayLine at(DateTime now, PrayerSchedule s) => layDay(entry: DailyEntry.createDefault('x'), schedule: s, now: now, habits: {}, meetings: [m]);
    bool has(List<DayStop> l) => l.any((x) => x.kind == StopKind.meeting);
    expect(has(at(DateTime(2026, 12, 21, 12), s).ahead), true);
    expect(has(at(DateTime(2026, 12, 21, 18), s).before), true);
    final next = at(DateTime(2026, 12, 22, 9), PrayerSchedule.of(cityById(null), DateTime(2026, 12, 22)));
    expect(has(next.before) || has(next.ahead), false);
    expect(comingUp([m], DateTime(2026, 12, 21, 18)), isEmpty);
  });
}
