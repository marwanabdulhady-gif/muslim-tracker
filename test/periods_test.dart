import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/logic/day_light.dart';
import 'package:muslim_leader/logic/day_score.dart';
import 'package:muslim_leader/logic/period_summary.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/room_look.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/services/journal_pdf.dart';
import 'package:flutter/widgets.dart';
import 'package:muslim_leader/data/docs/heart.dart';
import 'package:muslim_leader/widgets/print/print_pages.dart';
import 'helpers/test_helper.dart';

DailyEntry _day(DateTime d, {int fard = 5, bool quran = true, int water = 8, String task = '', bool taskDone = false, String note = ''}) {
  final id = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}_adultMale';
  return DailyEntry(
    id: id,
    quranRead: quran,
    quranPages: quran ? 4 : 0,
    prayerStatus: {for (var i = 0; i < 5; i++) fardPrayers[i]: PrayerDetails(fard: i < fard)},
    azkar: {'morning': true, 'evening': false},
    waterIntake: water,
    fitnessDuration: 20,
    mainTask: task,
    mainTaskCompleted: taskDone,
    reflection: note,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    HttpOverrides.global = TestHttpOverrides();
    await initializeDateFormatting();
  });

  test('weeks start on Saturday', () {
    // Thu 26 Nov 2026 → week Sat 21 … Fri 27
    final days = daysOf(Period.week, DateTime(2026, 11, 26, 15));
    expect(days.first, DateTime(2026, 11, 21));
    expect(days.last, DateTime(2026, 11, 27));
    expect(days.first.weekday, DateTime.saturday);
    expect(weekStart(DateTime(2026, 11, 28)), DateTime(2026, 11, 28)); // a Saturday
  });

  test('month days and shifting clamp to month length', () {
    expect(daysOf(Period.month, DateTime(2026, 2, 10)).length, 28);
    expect(shiftPeriod(Period.month, DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
    expect(shiftPeriod(Period.week, DateTime(2026, 11, 28), -1), DateTime(2026, 11, 21));
    expect(shiftPeriod(Period.month, DateTime(2026, 1, 15), -1), DateTime(2025, 12, 15));
  });

  test('period summary totals', () {
    final days = daysOf(Period.week, DateTime(2020, 3, 6)); // a past week
    final history = [
      _day(days[0], fard: 5, task: 'A', taskDone: true, note: 'good day'),
      _day(days[1], fard: 3, quran: false, water: 4, task: 'B'),
      _day(days[2], fard: 5),
    ];
    final s = PeriodSummary.of(days, history, UserRole.adultMale);
    expect(s.loggedDays, 3);
    expect(s.elapsedDays, 7);
    expect(s.fardDone, 13);
    expect(s.fardPossible, 35);
    expect(s.quranPages, 8);
    expect(s.quranDays, 2);
    expect(s.fitnessMinutes, 60);
    expect(s.tasksSet, 2);
    expect(s.tasksDone, 1);
    expect(s.fullPrayerStreak, 1);
    expect(s.reflections.single.value, 'good day');
    expect(s.bestDay, isNotNull);
    final prayers = habitRows(UserRole.adultMale).firstWhere((r) => r.key == 'prayers');
    expect(s.rowRate(prayers), closeTo(13 / 5 / 7, 1e-9));
  });

  test('habit rows follow the chosen habits', () {
    final rows = habitRows(UserRole.adultMale, habits: {'quran'}).map((r) => r.key).toList();
    expect(rows, ['prayers', 'quran', 'azkarShort']);
    expect(habitRows(UserRole.adultFemale).map((r) => r.key), contains('household'));
    expect(habitRows(UserRole.child).map((r) => r.key), contains('row_activities'));
  });

  group('printable journal pages', () {
    final anchor = DateTime(2026, 11, 26);
    final history = [
      for (var i = 0; i < 20; i++)
        _day(DateTime(2026, 11, 1 + i), fard: 2 + i % 4, quran: i.isEven, water: i % 9, task: 'مهمة $i', taskDone: i % 3 == 0, note: i == 19 ? 'الحمد لله' : ''),
      _day(anchor, fard: 4, task: 'مراجعة سورة الكهف', taskDone: true, note: 'يوم جميل'),
    ];
    final heart = HeartDoc(moods: {
      '2026-11-26': {'morning': '😄', 'noon': '🙂'},
    }, niyyah: {
      '2026-11-26': ['prayer', 'work'],
    });

    for (final role in UserRole.values) {
      for (final lang in ['ar', 'en']) {
        for (final period in Period.values) {
          for (final blank in [false, true]) {
            testWidgets('${role.name} $lang ${period.name} ${blank ? 'blank' : 'filled'} fits the sheet', (tester) async {
              final sun = PrayerSchedule.of(cityById(null), anchor);
              final room = role == UserRole.child ? null : Ambience(light: DayLight.at(sun, sun.dhuhr), look: RoomLook.values[period.index]);
              tester.view.physicalSize = printPageSize * 2;
              tester.view.devicePixelRatio = 2;
              addTearDown(tester.view.reset);
              final ctx = PrintContext(
                lang: lang,
                l10n: AppLocalizations(Locale(lang)),
                role: role,
                history: role == UserRole.adultMale ? history : const [],
                heart: heart,
                room: room,
              );
              final data = PrintData(
                l10n: ctx.l10n,
                lang: lang,
                role: role,
                history: ctx.history,
                heart: heart,
                anchor: anchor,
                blank: blank,
                room: ctx.room,
              );
              for (final page in printPages(period, data)) {
                await tester.pumpWidget(MediaQuery(
                  data: const MediaQueryData(size: printPageSize),
                  child: Center(child: SizedBox.fromSize(size: printPageSize, child: themedPrintPage(page, ctx))),
                ));
                await tester.pump();
                expect(tester.takeException(), isNull);
              }
              expect(printPages(period, data).length, period == Period.month ? 2 : 1);
              await tester.pumpWidget(const SizedBox());
            });
          }
        }
      }
    }
  });
}
