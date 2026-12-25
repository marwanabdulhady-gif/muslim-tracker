import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/generated/app_localizations_gen.dart';
import 'package:muslim_leader/logic/fatigue_mode.dart';

/// «اليوم صعب» — the excuse mode and the three effort tiers.
///
/// The brief asks for two things in §4 and attaches a prohibition to each, so
/// most of what is tested here is a **negative**: what the app must never do.
/// Those are the assertions worth having, because a promise nobody can check is
/// a promise that quietly stops being true.
void main() {
  final enL10n = lookupAppLocalizationsGen(const Locale('en'));
  final arL10n = lookupAppLocalizationsGen(const Locale('ar'));
  final hardDay = DateTime(2026, 12, 25, 14, 30);

  group('it is off unless she asks', () {
    test('a fresh install is not in an excuse', () {
      expect(FatigueMode.off.active, isFalse);
      expect(FatigueMode.off.isActiveOn(hardDay), isFalse);
    });

    test('and so nothing is held back for her', () {
      final plan = planFatigue(FatigueMode.off, hardDay);
      expect(plan.active, isFalse);
      expect(plan.simplifyInterface, isFalse);
      expect(plan.silenceOptionalNudges, isFalse);
    });

    test('every zone is visible when nothing was asked for', () {
      // The promise to somebody who never presses the button: the app is the
      // app it was yesterday, in every single particular.
      final plan = planFatigue(FatigueMode.off, hardDay);
      for (final z in [...kEssentialZones, ...kOptionalZones]) {
        expect(zoneVisible(z, plan), isTrue, reason: '$z must stay visible');
      }
      expect(zoneVisible('somethingAddedNextYear', plan), isTrue);
    });
  });

  group('when she says today is hard', () {
    final mode = FatigueMode.off.start(hardDay);
    final plan = planFatigue(mode, hardDay);

    test('the essentials stay and everything else steps back', () {
      expect(plan.active, isTrue);
      expect(zoneVisible('prayer', plan), isTrue);
      expect(zoneVisible('quran', plan), isTrue);
      expect(zoneVisible('money', plan), isFalse);
      expect(zoneVisible('fitness', plan), isFalse);
      expect(zoneVisible('tasks', plan), isFalse);
      expect(zoneVisible('reflection', plan), isFalse);
    });

    test('the five prayers are never among the things that step back', () {
      // The reference names them explicitly as what remains. If prayer could be
      // hidden by "I am tired", this app would be doing the opposite of its job.
      expect(kEssentialZones.contains('prayer'), isTrue);
      expect(kOptionalZones.contains('prayer'), isFalse);
    });

    test('an unknown zone is still shown, not hidden', () {
      // A new section silently vanishing during somebody's worst week is a bug
      // she would have no way to report.
      expect(zoneVisible('brandNewSection', plan), isTrue);
    });

    test('her progress is preserved — in every branch, without exception', () {
      expect(plan.preserveProgress, isTrue);
      expect(FatiguePlan.inactive.preserveProgress, isTrue);
      expect(planFatigue(FatigueMode.off, hardDay).preserveProgress, isTrue);
      expect(planFatigue(mode, hardDay.add(const Duration(days: 1))).preserveProgress, isTrue);
      expect(planFatigue(mode, hardDay.add(const Duration(days: 90))).preserveProgress, isTrue);
    });

    test('optional notifications stop and prayer reminders do not', () {
      expect(deliverDuringFatigue(isPrayerReminder: false, plan: plan), isFalse);
      expect(deliverDuringFatigue(isPrayerReminder: true, plan: plan), isTrue);
    });

    test('and when it is not active, nothing is stopped at all', () {
      final off = FatiguePlan.inactive;
      expect(deliverDuringFatigue(isPrayerReminder: false, plan: off), isTrue);
      expect(deliverDuringFatigue(isPrayerReminder: true, plan: off), isTrue);
    });
  });

  group('it lets go by itself', () {
    test('three days, then it is over without her doing anything', () {
      final m = FatigueMode.off.start(hardDay);
      expect(m.isActiveOn(hardDay), isTrue);
      expect(m.isActiveOn(hardDay.add(const Duration(days: 2))), isTrue);
      expect(m.isActiveOn(hardDay.add(const Duration(days: 3))), isFalse);
    });

    test('and it says how many days are left, so the end is never a surprise', () {
      final m = FatigueMode.off.start(hardDay);
      expect(m.daysLeft(hardDay), 3);
      expect(m.daysLeft(hardDay.add(const Duration(days: 2))), 1);
      expect(m.daysLeft(hardDay.add(const Duration(days: 3))), 0);
    });

    test('an absurd request is capped, not honoured', () {
      // A mode that runs for a year is not a mode, it is a setting somebody
      // forgot. The cap is what stops that.
      final m = FatigueMode.off.start(hardDay, days: 4000);
      expect(m.daysLeft(hardDay), kFatigueMaxDays);
      final zero = FatigueMode.off.start(hardDay, days: 0);
      expect(zero.daysLeft(hardDay), 1, reason: 'asking for at least one day is honoured as one day');
      final negative = FatigueMode.off.start(hardDay, days: -9);
      expect(negative.daysLeft(hardDay), 1);
    });

    test('turning it off by hand works immediately', () {
      final m = FatigueMode.off.start(hardDay).stop();
      expect(m.isActiveOn(hardDay), isFalse);
      expect(m.daysLeft(hardDay), 0);
    });

    test('an excuse with no end date stays on until she ends it', () {
      const open = FatigueMode(active: true);
      expect(open.isActiveOn(hardDay), isTrue);
      expect(open.daysLeft(hardDay), 0, reason: 'no end means no countdown to show');
    });

    test('it is judged by the calendar day, not the clock', () {
      // Turning it on at 11pm must not make it expire at 11pm three days later,
      // which would be a strange and invisible rule.
      final late = FatigueMode.off.start(DateTime(2026, 12, 25, 23, 50));
      expect(late.isActiveOn(DateTime(2026, 12, 27, 0, 5)), isTrue);
      expect(late.isActiveOn(DateTime(2026, 12, 28, 0, 5)), isFalse);
    });
  });

  group('a corrupt saved value can never switch it on', () {
    test('garbage means off', () {
      expect(FatigueMode.fromMap(null), FatigueMode.off);
      expect(FatigueMode.fromMap('nope'), FatigueMode.off);
      expect(FatigueMode.fromMap(42), FatigueMode.off);
      expect(FatigueMode.fromMap(const {}), FatigueMode.off);
      expect(FatigueMode.fromMap(const {'active': 'yes'}), FatigueMode.off);
      expect(FatigueMode.fromMap(const {'active': 1}), FatigueMode.off);
      expect(FatigueMode.fromMap(const {'active': true, 'until': 'not a date'}).until, isNull);
    });

    test('and a real value survives the round trip', () {
      final m = FatigueMode.off.start(hardDay, days: 5, reason: FatigueReason.unwell);
      final back = FatigueMode.fromMap(m.toMap());
      expect(back, m);
      expect(back.reason, FatigueReason.unwell);
      expect(back.isActiveOn(hardDay), isTrue);
    });

    test('an unknown reason falls back to not saying, rather than throwing', () {
      final m = FatigueMode.fromMap(const {'active': true, 'reason': 'inventedLater'});
      expect(m.reason, FatigueReason.unsaid);
      expect(m.active, isTrue);
    });
  });

  group('rukhsah and fatigue are different things and stay different', () {
    test('fatigue never hides prayer — rukhsah is the case that lifts it', () {
      // If these two were ever merged, "I am tired" would stop showing the five
      // prayers, and that would be a religious error, not a UI bug.
      final plan = planFatigue(FatigueMode.off.start(hardDay), hardDay);
      expect(zoneVisible('prayer', plan), isTrue);
    });

    test('and the two have separate storage, so one cannot turn the other on', () {
      // Rukhsah keeps its own Hive key; this mode has its own map. The test is
      // here so that merging them later has to delete an assertion first.
      expect(FatigueMode.off.toMap().keys,
          unorderedEquals(['active', 'from', 'until', 'reason']));
    });
  });

  group('the three tiers', () {
    const habit = TieredHabit(
      id: 'quran',
      titleAr: 'الورد',
      titleEn: 'Daily reading',
      minimumAr: 'آيتين بتدبر',
      minimumEn: 'Two verses, slowly',
      standardAr: 'نصف صفحة',
      standardEn: 'Half a page',
      growthAr: 'صفحة كاملة',
      growthEn: 'A full page',
    );
    const noGrowth = TieredHabit(
      id: 'witr',
      titleAr: 'الوتر',
      titleEn: 'Witr',
      minimumAr: 'ركعة واحدة',
      minimumEn: 'One rak\u2019ah',
      standardAr: 'ثلاث ركعات',
      standardEn: 'Three rak\u2019ahs',
    );

    test('each level has its own words, in both languages', () {
      expect(habit.labelFor(EffortTier.minimum, ar: true), 'آيتين بتدبر');
      expect(habit.labelFor(EffortTier.standard, ar: false), 'Half a page');
      expect(habit.labelFor(EffortTier.growth, ar: true), 'صفحة كاملة');
    });

    test('a habit with no bigger version never pretends to have one', () {
      expect(noGrowth.hasGrowth, isFalse);
      expect(noGrowth.labelFor(EffortTier.growth, ar: true), noGrowth.standardAr);
      expect(noGrowth.labelFor(EffortTier.growth, ar: false), noGrowth.standardEn);
    });

    test('a hard day drops every habit to its smallest version', () {
      final plan = planFatigue(FatigueMode.off.start(hardDay), hardDay);
      expect(effectiveTier(EffortTier.growth, plan: plan), EffortTier.minimum);
      expect(effectiveTier(EffortTier.standard, plan: plan), EffortTier.minimum);
      expect(effectiveTier(EffortTier.minimum, plan: plan), EffortTier.minimum);
    });

    test('and an ordinary day changes nothing about what she chose', () {
      const plan = FatiguePlan.inactive;
      expect(effectiveTier(EffortTier.growth, plan: plan), EffortTier.growth);
      expect(effectiveTier(EffortTier.standard, plan: plan), EffortTier.standard);
      expect(effectiveTier(EffortTier.minimum, plan: plan), EffortTier.minimum);
    });
  });

  group('the app never escalates anything by itself', () {
    // This is the prohibition the brief states outright: "Do not automatically
    // escalate habits because the user completed several tasks in a short
    // period." So the tests are about what cannot happen.
    const off = FatiguePlan.inactive;

    test('a brilliant week produces no advice at all', () {
      expect(
        adviseTier(
          current: EffortTier.standard,
          steadyDays: 6,
          heavyDaysLately: 0,
          habitHasGrowth: true,
          plan: off,
        ),
        TierAdvice.none,
      );
    });

    test('a whole month of steadiness still produces none', () {
      // The reference's floor is three to four months. A month is not close.
      expect(
        adviseTier(current: EffortTier.standard, steadyDays: 30, heavyDaysLately: 0, habitHasGrowth: true, plan: off),
        TierAdvice.none,
      );
      expect(
        adviseTier(current: EffortTier.standard, steadyDays: 89, heavyDaysLately: 0, habitHasGrowth: true, plan: off),
        TierAdvice.none,
      );
    });

    test('only after the documented floor may it even be mentioned', () {
      expect(kGrowthOfferFloorDays, 90);
      expect(
        adviseTier(current: EffortTier.standard, steadyDays: 90, heavyDaysLately: 0, habitHasGrowth: true, plan: off),
        TierAdvice.offerGrowth,
      );
    });

    test('never for a habit that has no bigger version', () {
      expect(
        adviseTier(current: EffortTier.standard, steadyDays: 900, heavyDaysLately: 0, habitHasGrowth: false, plan: off),
        TierAdvice.none,
      );
    });

    test('never when she is already there', () {
      expect(
        adviseTier(current: EffortTier.growth, steadyDays: 900, heavyDaysLately: 0, habitHasGrowth: true, plan: off),
        TierAdvice.none,
      );
    });

    test('never during an excuse — she already answered the question', () {
      final plan = planFatigue(FatigueMode.off.start(hardDay), hardDay);
      expect(
        adviseTier(current: EffortTier.standard, steadyDays: 900, heavyDaysLately: 0, habitHasGrowth: true, plan: plan),
        TierAdvice.none,
      );
      expect(
        adviseTier(current: EffortTier.growth, steadyDays: 900, heavyDaysLately: 9, habitHasGrowth: true, plan: plan),
        TierAdvice.none,
      );
    });

    test('the only automatic direction is downwards', () {
      // Three heavy days in a row may offer the smaller version. That is the
      // whole of the app's initiative in this area.
      expect(
        adviseTier(current: EffortTier.standard, steadyDays: 0, heavyDaysLately: 3, habitHasGrowth: true, plan: off),
        TierAdvice.offerMinimum,
      );
      expect(
        adviseTier(current: EffortTier.standard, steadyDays: 0, heavyDaysLately: 2, habitHasGrowth: true, plan: off),
        TierAdvice.none,
        reason: 'two hard days is not a pattern',
      );
      expect(
        adviseTier(current: EffortTier.minimum, steadyDays: 0, heavyDaysLately: 30, habitHasGrowth: true, plan: off),
        TierAdvice.none,
        reason: 'she is already at the smallest version',
      );
    });

    test('and no return value of this function means "change it for her"', () {
      // There are three answers and every one of them is either silence or an
      // offer. Applying a change is not among the things this library can say,
      // which is the only reliable way to keep the rule.
      expect(TierAdvice.values.length, 3);
      expect(TierAdvice.values, containsAll([TierAdvice.none, TierAdvice.offerMinimum, TierAdvice.offerGrowth]));
    });
  });

  group('the words', () {
    test('every reason has its own line in both languages', () {
      for (final r in FatigueReason.values) {
        final arabic = FatigueCopy.headline(r, l10n: arL10n);
        final english = FatigueCopy.headline(r, l10n: enL10n);
        expect(arabic, isNotEmpty);
        expect(english, isNotEmpty);
        expect(arabic, isNot(contains('fatigueHeadline')), reason: 'a missing Arabic key must not render as its identifier');
        expect(english, isNot(contains('fatigueHeadline')), reason: 'a missing English key must not render as its identifier');
      }
    });

    test('and each one is actually different, so her answer changes what she reads', () {
      final arabicLines = {for (final r in FatigueReason.values) FatigueCopy.headline(r, l10n: arL10n)};
      final englishLines = {for (final r in FatigueReason.values) FatigueCopy.headline(r, l10n: enL10n)};
      expect(arabicLines.length, FatigueReason.values.length);
      expect(englishLines.length, FatigueReason.values.length);
    });

    test('it never calls this a holiday from worship', () {
      final body = FatigueCopy.body(l10n: arL10n);
      expect(body, isNot(contains('إجازة')));
      expect(body, isNot(contains('راحة من الصلاة')));
      expect(body, isNot(contains('انقطاع')));
    });

    test('it says out loud that nothing was deleted and no counter reset', () {
      // The two fears a person actually has. So they are answered in words,
      // not only in code.
      expect(FatigueCopy.body(l10n: arL10n), contains('ولا حاجة اتمسحت'));
      expect(FatigueCopy.body(l10n: arL10n), contains('ولا عداد رجع للصفر'));
      expect(FatigueCopy.body(l10n: enL10n).toLowerCase(), contains('nothing was deleted'));
      expect(FatigueCopy.body(l10n: enL10n).toLowerCase(), contains('no counter went back to zero'));
    });

    test('it names what stays, using the three the reference names', () {
      final body = FatigueCopy.body(l10n: arL10n);
      expect(body, contains('الصلاة'));
      expect(body, contains('ذكر'));
      expect(body, contains('الوتر'));
    });

    test('and when it ends there is no guilt in either direction', () {
      expect(FatigueCopy.ended(l10n: arL10n), contains('مفيش حاجة فاتتك'));
      expect(FatigueCopy.ended(l10n: arL10n), isNot(contains('رجوع')));
      expect(FatigueCopy.ended(l10n: enL10n).toLowerCase(), isNot(contains('welcome back')));
    });
  });
}
