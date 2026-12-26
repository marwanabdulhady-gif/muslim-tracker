import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/coach_tone.dart';
import 'package:muslim_leader/logic/companion.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';

const ids = ['prayer_asr', 'azkar_am', 'azkar_pm', 'azkar_sleep', 'quran', 'task_set', 'task_done', 'water'];

void main() {
  final today = DateTime(2026, 3, 10);
  final blank = DailyEntry.createDefault('');
  final opened = blank.copyWith(waterIntake: 5);

  /// Pages for the days before today, yesterday first; null for a closed one.
  DailyEntry? Function(DateTime) pages(List<DailyEntry?> before, {DailyEntry? now}) => (d) {
        final ago = DateTime.utc(2026, 3, 10).difference(DateTime.utc(d.year, d.month, d.day)).inDays;
        return ago == 0 ? now : (ago > 0 && ago <= before.length ? before[ago - 1] : null);
      };

  test('it starts gently and grows firmer only when the same thing is left again and again', () {
    expect([for (var i = 0; i < 5; i++) toneAfter(i)],
        [CoachTone.tender, CoachTone.sympathetic, CoachTone.playful, CoachTone.firm, CoachTone.firm]);
    expect(toneFor('azkar_pm', 6, gentle: true), CoachTone.sympathetic, reason: 'no pushing after a hard day');
    expect(toneFor('prayer_asr', 6, her: true), CoachTone.sympathetic, reason: 'she may have a reason the journal does not know');
    expect(toneFor('azkar_pm', 6, her: true), CoachTone.firm);
  });

  test('counts days in a row, and only days it knows about', () {
    final done = opened.copyWith(azkar: {'morning': false, 'evening': true});
    int misses(List<DailyEntry?> before, [String id = 'azkar_pm']) => missesBefore(id, today, pages(before));
    expect(misses([]), 0);
    expect(misses([opened, opened, opened]), 3);
    expect(misses([opened, done, opened]), 1);
    expect(misses([done, opened]), 0);
    expect(misses([opened, null, opened]), 1, reason: 'the journal was closed that day');
    expect(misses([blank, opened]), 0, reason: 'nothing was written, so nothing is known');
    expect(misses([opened, opened], 'azkar_sleep'), 0, reason: 'never said yet: still a gentle invitation');
    expect(misses([opened, opened, opened.copyWith(azkar: {'sleep': true})], 'azkar_sleep'), 2);
    expect(misses([opened, opened], 'task_done'), 0, reason: 'there was no task');
  });

  test('doing it today makes the coming days gentle again', () {
    final tomorrow = DateTime(2026, 3, 11), before = [opened, opened, opened];
    expect(missesAhead('quran', tomorrow, today, pages(before, now: opened)), 3);
    expect(missesAhead('quran', tomorrow, today, pages(before, now: opened.copyWith(quranRead: true))), 0);
  });

  test('every line is there in every tone, for a man and a woman, and blames nobody', () {
    final all = [
      for (final id in ids)
        for (final t in CoachTone.values.skip(1)) nudgeFor(id, t)!,
      lastCall(CoachTone.playful)!,
      lastCall(CoachTone.firm)!,
    ];
    for (final n in all) {
      for (final her in [false, true]) {
        final ar = inOneLine(n, 'ar', her: her, name: 'سارة'), en = inOneLine(n, 'en', name: 'Sara');
        for (final s in [ar, en]) {
          expect(s, isNot(contains('{n}')));
          expect(s, isNot(contains('..')));
        }
        expect(ar, isNot(matches('[A-Za-z]{2}')));
        if (her) expect(ar, isNot(contains('يا وحش')));
        for (final harsh in ['نار', 'عذاب', 'ذنب', 'عيب', 'كسلان', 'فاشل']) {
          expect(ar, isNot(contains(harsh)));
        }
      }
    }
    expect(lastCall(CoachTone.tender), isNull);
    expect(lastCall(CoachTone.sympathetic), isNull);
  });

  test('messages take the tone, and greetings are only kind after a hard day', () {
    final s = PrayerSchedule.of(cityById('cairo'), today);
    List<Touch> plan({CoachTone tone = CoachTone.tender, bool gentle = false}) => planTouches(
        schedule: s, wakeAt: 7 * 60, level: TalkLevel.lots, today: blank, role: UserRole.adultMale, name: 'مروان', toneOf: (_) => tone, gentle: gentle);
    Touch azkar(List<Touch> t) => t.firstWhere((x) => x.opens == 'step:azkar_am');
    expect(azkar(plan()).title.ar, contains('لسه وقت'));
    expect(azkar(plan(tone: CoachTone.playful)).title.ar, contains('يا وحش'));
    expect(azkar(plan(tone: CoachTone.firm)).body.ar, contains('وقتها بيخلص'));
    final light = {for (var d = 0; d < 3; d++) opening(Visit.noon, day: DateTime(2026, 3, 1 + d)).ar};
    expect(light.where((x) => x.contains('يا وحش')).length, 1, reason: 'a joke now and then, not every day');
    for (var d = 0; d < 6; d++) {
      expect(opening(Visit.noon, day: DateTime(2026, 3, 1 + d), gentle: true).ar, contains('أنا جنبك'));
    }
  });
}
