import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_score.dart';
import 'package:muslim_leader/logic/self_care.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/theme/app_tokens.dart';
import 'package:muslim_leader/widgets/habit_meta.dart';

DailyEntry _woman({Map<String, bool> tasks = const {}, int fard = 5}) => DailyEntry(
      id: '2026-12-25_adultFemale',
      quranRead: false,
      quranPages: 0,
      prayerStatus: {for (var i = 0; i < 5; i++) fardPrayers[i]: PrayerDetails(fard: i < fard)},
      azkar: const {},
      waterIntake: 0,
      fitnessDuration: 0,
      mainTask: '',
      mainTaskCompleted: false,
      reflection: '',
      roleSpecificTasks: tasks,
    );

void main() {
  group('self-care keys never leak into to-dos or the score', () {
    test('care_ and bal_ keys are recognised', () {
      expect(isSelfCareKey(CareDaily.skinAm), isTrue);
      expect(isSelfCareKey(CareDaily.skinPm), isTrue);
      expect(isSelfCareKey(CareDaily.pamper), isTrue);
      expect(isSelfCareKey(CareDaily.rest), isTrue);
      for (final a in BalanceArea.values) {
        expect(isSelfCareKey(a.id), isTrue, reason: a.id);
      }
      expect(isSelfCareKey('cleaning'), isFalse);
      expect(isSelfCareKey('callParents'), isFalse);
      expect(isSelfCareKey('myOwnTodo'), isFalse);
    });

    test('a pamper tick is NOT one of the user\'s own to-do items', () {
      expect(isCustomTodoKey(CareDaily.pamper), isFalse);
      expect(isCustomTodoKey(BalanceArea.me.id), isFalse);
      expect(isCustomTodoKey('myOwnTodo'), isTrue);
    });

    test('ticking care and balance does not change the day score at all', () {
      const habits = {'prayer', 'quran', 'tasks', 'care'};
      final plain = DayScore.of(_woman(), UserRole.adultFemale, habits: habits);
      final cared = DayScore.of(
        _woman(tasks: {
          CareDaily.skinAm: true,
          CareDaily.pamper: true,
          BalanceArea.me.id: true,
          BalanceArea.home.id: true,
        }),
        UserRole.adultFemale,
        habits: habits,
      );
      expect(cared.completed, plain.completed, reason: 'care is never scored');
      expect(cared.total, plain.total, reason: 'care adds no extra required items');
      expect(cared.hasanat, plain.hasanat, reason: 'care earns no hasanat either');
    });

    test('an unticked care item never rolls over as an unfinished to-do', () {
      // _checkPreviousDay carries over keys where isCustomTodoKey is true.
      // A day she simply did not pamper herself must NOT start with a
      // pile of "you failed" to-dos — that is the whole point of this area.
      final unticked = [
        CareDaily.skinAm,
        CareDaily.skinPm,
        CareDaily.pamper,
        CareDaily.rest,
        ...BalanceArea.values.map((a) => a.id),
      ];
      for (final k in unticked) {
        expect(isCustomTodoKey(k), isFalse, reason: '$k would be carried over as a to-do');
      }
      // her real to-dos still carry over as before
      expect(isCustomTodoKey('call the tailor'), isTrue);
    });
  });

  group('pamper rhythm (not a streak)', () {
    final now = DateTime(2026, 12, 25);

    test('never logged reads as due, kindly', () {
      final r = TreatmentRhythm.empty;
      for (final k in TreatmentKind.values) {
        expect(r.daysSince(k, now), isNull);
        expect(r.isDue(k, now), isTrue);
        expect(treatmentStatusLine(k, r, now, 'ar'), contains('اضغطي'));
        expect(treatmentStatusLine(k, r, now, 'en'), contains('Not logged yet'));
      }
    });

    test('manicure: done today → not due, due soon in the last 3 days', () {
      final done = TreatmentRhythm.empty.markDone(TreatmentKind.manicure, now);
      expect(done.daysSince(TreatmentKind.manicure, now), 0);
      expect(done.isDue(TreatmentKind.manicure, now), isFalse);
      expect(done.isDueSoon(TreatmentKind.manicure, now), isFalse);

      final in15 = now.add(const Duration(days: 15)); // interval 18 → 3 days left
      expect(done.isDueSoon(TreatmentKind.manicure, in15), isTrue);
      expect(done.isDue(TreatmentKind.manicure, in15), isFalse);

      final in18 = now.add(const Duration(days: 18));
      expect(done.isDue(TreatmentKind.manicure, in18), isTrue);
    });

    test('intervals follow the usual salon/home rhythm', () {
      expect(TreatmentKind.manicure.intervalDays, inInclusiveRange(14, 21));
      expect(TreatmentKind.pedicure.intervalDays, inInclusiveRange(28, 42));
      expect(TreatmentKind.hairMask.intervalDays, 14);
      expect(TreatmentKind.faceMask.intervalDays, 7);
    });

    test('overdue is never worded as a failure', () {
      final old = TreatmentRhythm.empty
          .markDone(TreatmentKind.pedicure, now.subtract(const Duration(days: 200)));
      final ar = treatmentStatusLine(TreatmentKind.pedicure, old, now, 'ar');
      final en = treatmentStatusLine(TreatmentKind.pedicure, old, now, 'en');
      expect(ar, 'ممكن دلع خفيف النهارده؟');
      expect(en, 'Maybe a little pamper today?');
      for (final bad in ['فاتك', 'قصّرتي', 'فشل', 'broken', 'failed', 'missed', 'overdue']) {
        expect(ar.contains(bad), isFalse, reason: bad);
        expect(en.contains(bad), isFalse, reason: bad);
      }
    });

    test('a good rhythm reads as all good in both languages', () {
      final fresh = TreatmentRhythm.empty.markDone(TreatmentKind.faceMask, now);
      expect(treatmentStatusLine(TreatmentKind.faceMask, fresh, now, 'ar'), contains('تمام'));
      expect(treatmentStatusLine(TreatmentKind.faceMask, fresh, now, 'en'), contains('all good'));
    });

    test('JSON round-trip keeps every treatment', () {
      var r = TreatmentRhythm.empty;
      for (var i = 0; i < TreatmentKind.values.length; i++) {
        r = r.markDone(TreatmentKind.values[i], DateTime(2026, 12, 1 + i));
      }
      final back = TreatmentRhythm.fromJson(r.toJson());
      expect(back.lastDone.length, TreatmentKind.values.length);
      expect(back.last(TreatmentKind.manicure), DateTime(2026, 12, 1));
      expect(back.last(TreatmentKind.faceMask), DateTime(2026, 12, 4));
    });

    test('bad JSON is ignored, never throws', () {
      final r = TreatmentRhythm.fromJson({'manicure': 42, 'pedicure': 'not-a-date'});
      expect(r.lastDone, isEmpty);
    });
  });

  group('balance areas follow her life', () {
    test('single woman who does not work sees only herself and her home', () {
      const c = CareContext();
      expect(c.anyRole, isFalse);
      expect(balanceAreasFor(c), [BalanceArea.me, BalanceArea.home]);
    });

    test('married + kids + work shows all five, herself first', () {
      const c = CareContext(married: true, hasKids: true, hasWork: true);
      expect(c.anyRole, isTrue);
      final areas = balanceAreasFor(c);
      expect(areas.first, BalanceArea.me);
      expect(areas.length, 5);
      expect(areas, containsAll([BalanceArea.husband, BalanceArea.kids, BalanceArea.work]));
    });

    test('working mother without a husband shown sees me/home/kids/work', () {
      const c = CareContext(hasKids: true, hasWork: true);
      final areas = balanceAreasFor(c);
      expect(areas, [BalanceArea.me, BalanceArea.home, BalanceArea.kids, BalanceArea.work]);
      expect(areas.contains(BalanceArea.husband), isFalse);
    });

    test('context JSON round-trip + copyWith', () {
      const c = CareContext(married: true, hasWork: true);
      final back = CareContext.fromJson(c.toJson());
      expect(back.married, isTrue);
      expect(back.hasWork, isTrue);
      expect(back.hasKids, isFalse);
      expect(c.copyWith(hasKids: true).hasKids, isTrue);
      expect(c.copyWith(hasKids: true).married, isTrue, reason: 'other flags kept');
    });

    test('counting ticked areas only counts visible ones', () {
      const c = CareContext(married: true);
      final ticked = [BalanceArea.me.id, BalanceArea.husband.id, BalanceArea.kids.id];
      // kids is not visible for her → ignored
      expect(balanceDone(ticked, c), 2);
    });
  });

  group('balance wording is kind, never a ranking', () {
    test('nothing ticked → encouragement, not guilt', () {
      expect(balanceSummary(0, 2, 'ar'), contains('التوازن مش كمال'));
      expect(balanceSummary(0, 2, 'en'), contains('not perfection'));
    });

    test('one step is already enough', () {
      expect(balanceSummary(1, 4, 'ar'), contains('كفاية'));
      expect(balanceSummary(1, 4, 'en'), contains('enough for today'));
    });

    test('several steps → praise, and the same praise whatever the total', () {
      expect(balanceSummary(3, 5, 'ar'), balanceSummary(2, 2, 'ar'));
      expect(balanceSummary(3, 5, 'en'), balanceSummary(2, 2, 'en'));
    });

    test('no wording shames her for any number', () {
      for (var done = 0; done <= 5; done++) {
        for (final lang in ['ar', 'en']) {
          final s = balanceSummary(done, 5, lang);
          expect(s, isNot(contains('فشل')));
          expect(s, isNot(contains('failed')));
          expect(s, isNot(contains('ناقص')));
          expect(s, isNot(contains('behind')));
        }
      }
    });
  });

  group('l10n for the care section', () {
    const keys = [
      'habit_care',
      'careTitle',
      'careSubtitle',
      'careSummaryDefault',
      'careDailyTitle',
      'careBodyRight',
      'careSkinAm',
      'careSkinPm',
      'carePamper',
      'careRest',
      'careSkipOk',
      'careRhythmTitle',
      'careRhythmSub',
      'careDidIt',
      'careLoggedToday',
      'careNotMedical',
      'balTitle',
      'balSub',
      'balMarried',
      'balHasKids',
      'balHasWork',
      'balWhoToday',
    ];

    test('every key exists in both Arabic and English', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      for (final k in keys) {
        expect(en.get(k), isNot(k), reason: 'en missing $k');
        expect(ar.get(k), isNot(k), reason: 'ar missing $k');
        expect(ar.get(k), isNot(en.get(k)), reason: '$k not translated');
      }
    });

    test('every treatment and balance area has a label in both languages', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      for (final k in TreatmentKind.values.map((t) => t.l10nKey)) {
        expect(en.get(k), isNot(k), reason: 'en missing $k');
        expect(ar.get(k), isNot(k), reason: 'ar missing $k');
      }
      for (final k in BalanceArea.values.map((a) => a.l10nKey)) {
        expect(en.get(k), isNot(k), reason: 'en missing $k');
        expect(ar.get(k), isNot(k), reason: 'ar missing $k');
      }
    });

    test('the body-rights hadith and the verse are quoted in Arabic', () {
      final ar = AppLocalizations(const Locale('ar'));
      expect(ar.get('careBodyRight'), contains('وإن لجسدك عليك حقًا'));
    });
  });

  group('the care area is offered to women only', () {
    test('HabitMeta lists it for a woman and never for a man', () {
      final female = HabitMeta.forRole(female: true).map((m) => m.id);
      final male = HabitMeta.forRole(female: false).map((m) => m.id);
      expect(female, contains(Habit.care));
      expect(male.contains(Habit.care), isFalse);
      // and it does not disturb the areas that were already there
      expect(female, containsAll([Habit.prayer, Habit.household, Habit.water, Habit.selfCare]));
      expect(male, containsAll([Habit.prayer, Habit.water, Habit.selfCare]));
    });

    test('it is one of the choosable areas and can always be switched off', () {
      expect(Habit.all, contains(Habit.care));
      expect(Habit.starter.contains(Habit.care), isFalse, reason: 'never forced on a man');
    });

    test('every habit area still has a label in both languages', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      for (final m in HabitMeta.forRole(female: true)) {
        expect(en.get(m.labelKey()), isNot(m.labelKey()), reason: 'en ${m.id}');
        expect(ar.get(m.labelKey()), isNot(m.labelKey()), reason: 'ar ${m.id}');
      }
    });
  });

  group('care tiles stay readable (grandmother test)', () {
    // Colour maths done through toARGB32(): Color.red/green/blue are
    // deprecated in current Flutter and this repo stays clean of them.
    List<int> rgb(Color c) {
      final v = c.toARGB32();
      return [(v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF];
    }

    double lum(Color c) {
      double ch(int v) {
        final x = v / 255.0;
        return x <= 0.04045 ? x / 12.92 : math.pow((x + 0.055) / 1.055, 2.4).toDouble();
      }

      final p = rgb(c).map(ch).toList();
      return 0.2126 * p[0] + 0.7152 * p[1] + 0.0722 * p[2];
    }

    double ratio(Color a, Color b) {
      final la = lum(a), lb = lum(b);
      final hi = la > lb ? la : lb;
      final lo = la > lb ? lb : la;
      return (hi + 0.05) / (lo + 0.05);
    }

    /// [fg] painted over [bg] at [alpha] — the tile's "active" background.
    Color over(Color fg, Color bg, double alpha) {
      final f = rgb(fg), b = rgb(bg);
      int mix(int i) => (f[i] * alpha + b[i] * (1 - alpha)).round().clamp(0, 255).toInt();
      return Color.fromARGB(255, mix(0), mix(1), mix(2));
    }

    // The exact papers the female journal uses (see app_themes.dart).
    const lightPaper = Color(0xFFFCF4EF);
    const darkPaper = Color(0xFF1E171A);
    const darkCard = Color(0xFF281F23);

    test('the plain accent is NOT good enough as text — too faint for 14px', () {
      final tint = over(CategoryColors.pamper, lightPaper, 0.16);
      expect(ratio(CategoryColors.pamper, tint), lessThan(4.5),
          reason: 'if this ever passes, the light/dark ink split is unnecessary');
    });

    test('active tile label clears WCAG AA in light mode', () {
      final tint = over(CategoryColors.pamper, lightPaper, 0.16);
      expect(ratio(CategoryColors.pamperInk, tint), greaterThanOrEqualTo(4.5));
      expect(ratio(CategoryColors.pamperInk, lightPaper), greaterThanOrEqualTo(4.5));
    });

    test('active tile label clears WCAG AA in dark mode', () {
      final tint = over(CategoryColors.pamper, darkPaper, 0.16);
      final cardTint = over(CategoryColors.pamper, darkCard, 0.16);
      expect(ratio(CategoryColors.pamperInkDark, tint), greaterThanOrEqualTo(4.5));
      expect(ratio(CategoryColors.pamperInkDark, cardTint), greaterThanOrEqualTo(4.5));
    });

    test('the kind closing line is near-maximum contrast', () {
      // "التوازن مش كمال…" is the sentence that must never be hard to read.
      final lightTint = over(CategoryColors.pamper, lightPaper, 0.10);
      expect(ratio(const Color(0xFF3B2233), lightTint), greaterThanOrEqualTo(7.0));
    });
  });
}
