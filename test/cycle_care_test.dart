import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/cycle_care.dart';
import 'package:muslim_leader/logic/self_care.dart';
import 'package:muslim_leader/services/cloud_backup.dart';

/// Cycle care — the gentle layer under the woman's month.
///
/// These tests guard the promises that were made to her, not the arithmetic:
///  * there is no "late" and no "abnormal", ever;
///  * the copy never pathologises her (and a denial like «إنتِ مش متأخرة» is
///    allowed, because the denial *is* the comfort);
///  * it is private and never leaves the phone;
///  * the partner block speaks to married **and engaged** women.
void main() {
  DateTime d(int m, int day, [int y = 2026]) => DateTime(y, m, day);

  /// Every string the cycle block can put on screen.
  List<String> allCopyKeys() => [
        'cycleTitle',
        'cycleSubtitle',
        'cycleTodayTitle',
        'cycleMarkOn',
        'cycleMarkedToday',
        'cycleMarkedDone',
        'cycleUnmarkedDone',
        'cycleLastLogged',
        'cycleLastLoggedToday',
        'cycleNeverLogged',
        'cycleDayN',
        'cycleHeadsUp',
        'cycleHeadsUpToggle',
        'cycleNotMedical',
        'cyclePrivate',
        'cycleGentleNoteTitle',
        'cycleOpen',
        'cycleCareTitle',
        'cycleWorshipTitle',
        'cycleBodyPure',
        'cycleNoQada',
        'cycleReward',
        'cyclePartnerTitle',
        'cyclePartnerSub',
        'cycleSayTitle',
        'cycleHeTitle',
        'cycleLoadTitle',
        'cycleLoadBoth',
        'cycleLoadKids',
        'cycleLoadWork',
        'cycleLoadPlain',
        ...cyclePeriodLines,
        ...cycleAfterLines,
        ...cycleUsualLines,
        ...cycleUntrackedLines,
        for (final s in cycleCareSteps) s.key,
        for (final w in cycleWorshipTiles) w.key,
        ...cycleSayLines,
        ...cycleHeLines,
      ];

  group('the day key is the same one the rest of the app uses', () {
    test('pads correctly', () {
      expect(cycleDayKey(DateTime(2026, 12, 25)), '2026-12-25');
      expect(cycleDayKey(DateTime(2026, 1, 5)), '2026-01-05');
    });

    test('round-trips, and rejects anything that is not a date', () {
      expect(parseCycleDay('2026-12-25'), DateTime(2026, 12, 25));
      expect(parseCycleDay('nope'), isNull);
      expect(parseCycleDay(''), isNull);
      expect(parseCycleDay('2026-13-01'), isNull, reason: 'month 13');
      expect(parseCycleDay('2026-12-32'), isNull, reason: 'day 32');
      expect(parseCycleDay('2026-00-10'), isNull, reason: 'month 0');
    });
  });

  group('the log', () {
    test('starts empty and is not an error state', () {
      expect(CycleLog.empty.isEmpty, isTrue);
      expect(CycleLog.empty.gentleHeadsUp, isTrue, reason: 'the gentle heads-up is on unless she turns it off');
    });

    test('toggling a day adds it and takes it away again', () {
      var log = CycleLog.empty;
      log = log.toggle(d(12, 25));
      expect(log.isPeriodDay(d(12, 25)), isTrue);
      expect(log.days.length, 1);
      log = log.toggle(d(12, 25));
      expect(log.isPeriodDay(d(12, 25)), isFalse);
      expect(log.isEmpty, isTrue);
    });

    test('setDay is explicit and idempotent', () {
      var log = CycleLog.empty.setDay(d(12, 25), true).setDay(d(12, 25), true);
      expect(log.days.length, 1);
      log = log.setDay(d(12, 25), false).setDay(d(12, 25), false);
      expect(log.days.length, 0);
    });

    test('survives a save-and-load round trip', () {
      final log = CycleLog.empty.setDay(d(12, 20), true).setDay(d(12, 21), true).copyWith(gentleHeadsUp: false);
      final back = CycleLog.fromJson(log.toJson());
      expect(back.days, log.days);
      expect(back.gentleHeadsUp, isFalse);
    });

    test('a damaged save never crashes and never invents days', () {
      final back = CycleLog.fromJson({
        'days': ['nope', 42, '2026-12-25', null, '2026-12-32'],
      });
      expect(back.days, {'2026-12-25'});
      expect(CycleLog.fromJson(const {}).days, isEmpty);
      expect(CycleLog.fromJson(const {'gentleHeadsUp': false}).gentleHeadsUp, isFalse);
    });
  });

  group('where she is today — from her own log only', () {
    final log = CycleLog.empty.setDay(d(11, 22), true).setDay(d(11, 23), true).setDay(d(12, 20), true).setDay(d(12, 21), true).setDay(d(12, 22), true);

    test('nothing logged is "untracked", not a problem', () {
      expect(cyclePhaseOn(CycleLog.empty, d(12, 25)), CyclePhase.untracked);
      expect(daysSinceLastPeriod(CycleLog.empty, d(12, 25)), isNull);
      expect(dayOfPeriod(CycleLog.empty, d(12, 25)), isNull);
    });

    test('a logged day is a period day', () {
      expect(cyclePhaseOn(log, d(12, 21)), CyclePhase.period);
      expect(dayOfPeriod(log, d(12, 20)), 1);
      expect(dayOfPeriod(log, d(12, 22)), 3);
      expect(dayOfPeriod(log, d(12, 25)), isNull, reason: 'not a logged day');
    });

    test('the days right after are recognised as recovery, up to a week', () {
      expect(cyclePhaseOn(log, d(12, 23)), CyclePhase.after);
      expect(cyclePhaseOn(log, d(12, 29)), CyclePhase.after, reason: 'seven days after');
      expect(cyclePhaseOn(log, d(12, 30)), CyclePhase.usual, reason: 'eight days after');
    });

    test('daysSinceLastPeriod counts from her own last mark', () {
      expect(daysSinceLastPeriod(log, d(12, 22)), 0);
      expect(daysSinceLastPeriod(log, d(12, 25)), 3);
      expect(daysSinceLastPeriod(log, d(1, 5, 2027)), 14);
    });

    test('a log made only of future days is simply an ordinary day, not an error', () {
      final future = CycleLog.empty.setDay(d(12, 28), true);
      expect(cyclePhaseOn(future, d(12, 25)), CyclePhase.usual);
    });

    test('periodStarts finds the beginnings, not every day', () {
      final starts = log.periodStarts();
      expect(starts, [d(11, 22), d(12, 20)]);
    });

    test('a gap of one logged day apart is treated as the same period', () {
      final touching = CycleLog.empty.setDay(d(12, 20), true).setDay(d(12, 21), true);
      expect(touching.periodStarts(), [d(12, 20)]);
    });
  });

  group('no "late", no "abnormal", ever', () {
    // Two starts 28 days apart: 22 Nov and 20 Dec, so the next is ~17 Jan 2027.
    final log = CycleLog.empty.setDay(d(11, 22), true).setDay(d(11, 23), true).setDay(d(12, 20), true).setDay(d(12, 21), true).setDay(d(12, 22), true);

    test('the usual gap is worked out only from her own marks', () {
      expect(usualGapDays(log), 28);
      expect(usualGapDays(CycleLog.empty), isNull);
      expect(usualGapDays(CycleLog.empty.setDay(d(12, 20), true)), isNull, reason: 'one start says nothing');
    });

    test('wildly spaced marks mean we stay quiet rather than call her irregular', () {
      final wild = CycleLog.empty.setDay(d(1, 1), true).setDay(d(12, 1), true);
      expect(usualGapDays(wild), isNull);
      expect(maybeNextStart(wild), isNull);
    });

    test('the heads-up only ever looks FORWARD, never backward', () {
      expect(maybeNextStart(log), d(1, 17, 2027));
      expect(maybeNearStart(log, d(1, 13, 2027)), isFalse, reason: 'four days out');
      expect(maybeNearStart(log, d(1, 15, 2027)), isTrue);
      expect(maybeNearStart(log, d(1, 17, 2027)), isTrue);
      // The important one: once the day has passed, the app says NOTHING.
      // This is exactly where other apps start saying "late".
      expect(maybeNearStart(log, d(1, 18, 2027)), isFalse);
      expect(maybeNearStart(log, d(1, 25, 2027)), isFalse);
      expect(maybeNearStart(log, d(3, 1, 2027)), isFalse);
    });

    test('she can switch the heads-up off, and then it never speaks', () {
      final off = log.copyWith(gentleHeadsUp: false);
      expect(maybeNearStart(off, d(1, 16, 2027)), isFalse);
    });

    test('an empty log never produces a prediction of any kind', () {
      expect(maybeNextStart(CycleLog.empty), isNull);
      expect(maybeNearStart(CycleLog.empty, d(1, 16, 2027)), isFalse);
    });

    test('the phase after a passed expected date is just "usual"', () {
      expect(cyclePhaseOn(log, d(1, 25, 2027)), CyclePhase.usual);
    });
  });

  group('the kind line', () {
    test('is the same all day and changes tomorrow', () {
      final a1 = cycleLineKeyFor(CyclePhase.period, d(12, 25));
      final a2 = cycleLineKeyFor(CyclePhase.period, d(12, 25, 2026).add(const Duration(hours: 23)));
      expect(a1, a2, reason: 'no flicker on rebuild');
      final week = List.generate(7, (i) => cycleLineKeyFor(CyclePhase.period, d(12, 20 + i)));
      expect(week.toSet().length, greaterThan(1), reason: 'a week should not repeat one sentence daily');
    });

    test('always comes from the right bucket', () {
      expect(cyclePeriodLines, contains(cycleLineKeyFor(CyclePhase.period, d(12, 25))));
      expect(cycleAfterLines, contains(cycleLineKeyFor(CyclePhase.after, d(12, 25))));
      expect(cycleUsualLines, contains(cycleLineKeyFor(CyclePhase.usual, d(12, 25))));
      expect(cycleUntrackedLines, contains(cycleLineKeyFor(CyclePhase.untracked, d(12, 25))));
    });

    test('stableIndex is bounded and safe on rubbish input', () {
      expect(stableIndex('x', 0), 0);
      expect(stableIndex('x', -3), 0);
      for (var i = 0; i < 50; i++) {
        final v = stableIndex('key$i', 4);
        expect(v, greaterThanOrEqualTo(0));
        expect(v, lessThan(4));
      }
    });
  });

  group('the copy never judges her', () {
    test('every string exists in BOTH languages', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      for (final k in allCopyKeys()) {
        expect(en.get(k), isNot(k), reason: 'en $k is missing');
        expect(ar.get(k), isNot(k), reason: 'ar $k is missing');
      }
    });

    test('no forbidden word reaches her screen — Arabic', () {
      final ar = AppLocalizations(const Locale('ar'));
      for (final k in allCopyKeys()) {
        final text = ar.get(k);
        expect(usesForbiddenWord(text), isFalse, reason: '$k = "$text"');
      }
    });

    test('no forbidden word reaches her screen — English', () {
      final en = AppLocalizations(const Locale('en'));
      for (final k in allCopyKeys()) {
        final text = en.get(k);
        expect(usesForbiddenWord(text, arabic: false), isFalse, reason: '$k = "$text"');
      }
    });

    test('the forbidden-word check actually catches something', () {
      expect(usesForbiddenWord('إنتِ متأخرة'), isTrue);
      expect(usesForbiddenWord('الهرمونات سبب كل حاجة'), isTrue);
      expect(usesForbiddenWord('انتي متعصبة النهارده'), isTrue);
      expect(usesForbiddenWord('you are late', arabic: false), isTrue);
      expect(usesForbiddenWord('so hormonal today', arabic: false), isTrue);
    });

    test('…but a denial is allowed, because the denial IS the comfort', () {
      // «نجسة» is a slur in Arabic custom and must never reach her screen at
      // all — not even denied. The denial still says the word to her, so it is
      // banned outright and the copy affirms the positive instead.
      expect(usesForbiddenWord('إنتِ مش نجسة — بدنك طاهر'), isTrue,
          reason: 'the word itself is the insult; denying it still says it');
      expect(usesForbiddenWord('بدنك طاهر — والحمد لله'), isFalse);
      expect(usesForbiddenWord('you are not impure', arabic: false), isTrue);
      expect(usesForbiddenWord('your body is pure', arabic: false), isFalse);
      expect(usesForbiddenWord('إنتِ مش متأخرة. إنتِ إنسانة مش ماكينة.'), isFalse);
      expect(usesForbiddenWord('you are not late', arabic: false), isFalse);
    });

    test('and the app really does say the two denials that matter most', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      // The purity line is affirmative only. The user of this app was clear
      // that the other word is عيب in custom and is not to be said at all.
      expect(ar.get('cycleBodyPure'), contains('طاهر'));
      expect(ar.get('cycleBodyPure'), isNot(contains('نجس')));
      expect(en.get('cycleBodyPure'), contains('pure'));
      expect(en.get('cycleBodyPure'), isNot(contains('impure')));
      expect(ar.get('cycleNoQada'), contains('قضاء'));
      expect(ar.get('cycleReward'), contains('أجر'));
      expect(ar.get('cycleP5'), contains('مش متأخرة'));
    });

    test('the counted strings keep their {n} so the number actually lands', () {
      final ar = AppLocalizations(const Locale('ar'));
      final en = AppLocalizations(const Locale('en'));
      for (final l in [ar, en]) {
        expect(l.get('cycleLastLogged'), contains('{n}'));
        expect(l.get('cycleDayN'), contains('{n}'));
      }
      expect(ar.get('cycleLastLogged').replaceAll('{n}', '3'), contains('3'));
    });

    test('nothing in the copy makes a medical claim', () {
      final ar = AppLocalizations(const Locale('ar'));
      expect(ar.get('cycleNotMedical'), contains('مش نصيحة طبية'));
      for (final k in allCopyKeys()) {
        final t = ar.get(k);
        for (final claim in ['يعالج', 'علاج', 'تشخيص', 'دواء']) {
          expect(t.contains(claim), isFalse, reason: '$k = "$t"');
        }
      }
    });
  });

  group('the partner block', () {
    test('speaks to married AND engaged women, and to nobody else', () {
      expect(showPartnerBlock(married: true, engaged: false), isTrue);
      expect(showPartnerBlock(married: false, engaged: true), isTrue);
      expect(showPartnerBlock(married: true, engaged: true), isTrue);
      expect(showPartnerBlock(married: false, engaged: false), isFalse);
    });

    test('CareContext carries "engaged" and keeps old saves working', () {
      const fresh = CareContext();
      expect(fresh.engaged, isFalse);
      expect(fresh.hasPartner, isFalse);
      // An old save written before "engaged" existed.
      final old = CareContext.fromJson(const {'married': true, 'hasKids': true, 'hasWork': false});
      expect(old.married, isTrue);
      expect(old.engaged, isFalse);
      expect(old.hasPartner, isTrue);
      expect(old.hasKids, isTrue);
    });

    test('engaged alone is enough to have a partner to talk about', () {
      const engagedOnly = CareContext(engaged: true);
      expect(engagedOnly.hasPartner, isTrue);
      expect(engagedOnly.anyRole, isTrue);
      expect(showPartnerBlock(married: engagedOnly.married, engaged: engagedOnly.engaged), isTrue);
    });

    test('engaged survives a save-and-load round trip', () {
      const c = CareContext(engaged: true, hasWork: true);
      final back = CareContext.fromJson(c.toJson());
      expect(back.engaged, isTrue);
      expect(back.hasWork, isTrue);
      expect(back.married, isFalse);
    });

    test('the load line matches her actual day, and never demands perfection', () {
      expect(cycleLoadKeyFor(hasKids: true, hasWork: true), 'cycleLoadBoth');
      expect(cycleLoadKeyFor(hasKids: true, hasWork: false), 'cycleLoadKids');
      expect(cycleLoadKeyFor(hasKids: false, hasWork: true), 'cycleLoadWork');
      expect(cycleLoadKeyFor(hasKids: false, hasWork: false), 'cycleLoadPlain');
      final ar = AppLocalizations(const Locale('ar'));
      expect(ar.get('cycleLoadBoth'), contains('إنتِ الأولى'));
      expect(ar.get('cycleLoadPlain'), contains('حكمة'));
    });

    test('the sentences are short enough to actually say out loud', () {
      final ar = AppLocalizations(const Locale('ar'));
      for (final k in cycleSayLines) {
        expect(ar.get(k).length, lessThan(90), reason: '$k should be one breath long');
      }
      for (final k in cycleHeLines) {
        expect(ar.get(k).length, lessThan(90), reason: '$k should be one small action');
      }
    });
  });

  group('it stays on the phone', () {
    test('the cycle log is NOT in the cloud backup allow-list', () {
      expect(CloudBackup.isBackedUp('cycleLog'), isFalse);
    });

    test('and neither are the other private keys of hers', () {
      expect(CloudBackup.isBackedUp('careContext'), isFalse);
      expect(CloudBackup.isBackedUp('careRhythm'), isFalse);
      expect(CloudBackup.isBackedUp('rukhsahActive'), isFalse);
    });

    test('the allow-list is still an allow-list, not a deny-list', () {
      // If this ever starts returning true for unknown keys, private data
      // begins leaking by default.
      expect(CloudBackup.isBackedUp('someBrandNewPrivateKey'), isFalse);
      expect(CloudBackup.isBackedUp(42), isFalse);
      expect(CloudBackup.isBackedUp(null), isFalse);
      expect(CloudBackup.isBackedUp('locale'), isTrue, reason: 'the harmless ones still sync');
    });
  });
}
