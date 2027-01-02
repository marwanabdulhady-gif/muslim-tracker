import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/gentle_words.dart';
import 'package:muslim_leader/data/habit_pack.dart';
import 'package:muslim_leader/logic/coach_tone.dart';
import 'package:muslim_leader/logic/day_score.dart';
import 'package:muslim_leader/logic/next_step.dart';
import 'package:muslim_leader/logic/period_summary.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';

void main() {
  final day = DateTime(2026, 12, 23);
  DailyEntry page(Map<String, bool> ticks) => DailyEntry.createDefault('x').copyWith(quranRead: true, roleSpecificTasks: ticks);

  test('nothing in the pack is on by itself, and each has its drawing', () {
    final icons = habitIcons(her: false);
    expect(habitPack.map((h) => h.id).toSet().length, habitPack.length);
    for (final h in habitPack) {
      expect(isHabitKey(h.id), isTrue);
      expect(Habit.all, isNot(contains(h.id)));
      expect(icons, contains(h.icon));
    }
  });

  test('a tick is not a to-do, so it never rolls over to the next day', () {
    expect(isCustomTodoKey('habit:teeth'), isFalse);
    expect(isCustomTodoKey('Call the bank'), isTrue);
  });

  test('the coach brings a habit up from its hour until it is done', () {
    List<String> at(int hour, Map<String, bool> ticks) => [
          for (final s in findNextSteps(
            today: page(ticks),
            role: UserRole.adultMale,
            schedule: PrayerSchedule.of(cityById(null), day),
            now: day.add(Duration(hours: hour)),
            mine: const [(id: 'habit:teeth', emoji: '', call: 'Brush', from: 21 * 60 + 30)],
          ))
            s.id
        ];
    expect(at(20, {}), isNot(contains('habit:teeth')));
    expect(at(22, {}), contains('habit:teeth'));
    expect(at(22, {'habit:teeth': true}), isNot(contains('habit:teeth')));
  });

  test('the coach grows firmer only about a habit that was once kept', () {
    int misses(List<DailyEntry> before) => missesBefore('habit:teeth', day, (d) {
          final i = day.difference(d).inDays - 1;
          return i < before.length ? before[i] : null;
        });
    expect(misses([page({}), page({}), page({})]), 0, reason: 'it may have been picked today');
    expect(misses([page({}), page({}), page({'habit:teeth': true})]), 2);
    expect(misses([page({'habit:teeth': true})]), 0);
  });

  test('the week has one row for them all, when there are any', () {
    double? row(Set<String> habits) =>
        habitRows(UserRole.adultMale, habits: habits).where((r) => r.key == 'myPack').firstOrNull?.value(page({'habit:teeth': true}));
    expect(row({'quran'}), isNull);
    expect(row({'habit:teeth', 'habit:bed'}), 0.5);
  });

  test('every verse and hadith says where it is from', () {
    for (final q in [...hijabWords, ...gazeWords, ...marriageWords, ...intentionWords]) {
      expect(q.text.trim(), isNotEmpty);
      expect(q.from, isNotEmpty);
      expect(q.fromEn.startsWith('Quran '), q.quran);
    }
  });
}
