import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/friday.dart';
import 'package:muslim_leader/theme/app_tokens.dart';

/// Friday — the day the week turns on.
///
/// These are pure: no Hive, no widgets, no clock. Dates are passed in, so the
/// tests say exactly which day they mean.
void main() {
  // 2026-12-19 is a Saturday; 2026-12-25 is the Friday of that week.
  final sat = DateTime(2026, 12, 19);
  final sun = DateTime(2026, 12, 20);
  final wed = DateTime(2026, 12, 23);
  final thu = DateTime(2026, 12, 24);
  final fri = DateTime(2026, 12, 25);

  group('Friday is found correctly', () {
    test('isFriday knows the day, and only the day', () {
      expect(isFriday(fri), isTrue);
      expect(isFriday(sat), isFalse);
      expect(isFriday(sun), isFalse);
      expect(isFriday(wed), isFalse);
      expect(isFriday(thu), isFalse);
    });

    test('the app week runs Saturday → Friday, so fridayOf finds its LAST day', () {
      expect(fridayOf(sat), fri, reason: 'Saturday opens the week whose Friday is six days later');
      expect(fridayOf(sun), fri);
      expect(fridayOf(wed), fri);
      expect(fridayOf(thu), fri);
      expect(fridayOf(fri), fri, reason: 'Friday is its own Friday');
    });

    test('fridayOf ignores the time of day', () {
      expect(fridayOf(DateTime(2026, 12, 23, 23, 59)), fri);
      expect(fridayOf(DateTime(2026, 12, 23, 0, 1)), fri);
    });

    test('daysUntilFriday counts down, and is 0 on the day itself', () {
      expect(daysUntilFriday(fri), 0);
      expect(daysUntilFriday(thu), 1);
      expect(daysUntilFriday(wed), 2);
      expect(daysUntilFriday(sat), 6, reason: 'six days to the Friday of the week that just began');
    });

    test('Thursday evening already belongs to Friday (وقت الكهف يبدأ من مغرب الخميس)', () {
      expect(inFridayWindow(DateTime(2026, 12, 24, 17, 59)), isFalse);
      expect(inFridayWindow(DateTime(2026, 12, 24, 18, 0)), isTrue);
      expect(inFridayWindow(DateTime(2026, 12, 24, 22, 30)), isTrue);
      expect(inFridayWindow(DateTime(2026, 12, 25, 0, 5)), isTrue);
      expect(inFridayWindow(DateTime(2026, 12, 25, 23, 0)), isTrue);
      expect(inFridayWindow(DateTime(2026, 12, 23, 20, 0)), isFalse, reason: 'Wednesday night is not Thursday');
      expect(inFridayWindow(DateTime(2026, 12, 26, 10, 0)), isFalse, reason: 'Saturday morning is not Friday');
    });
  });

  group('the virtues are complete, sourced and translated', () {
    test('there are four, and every one names its source', () {
      expect(fridayVirtues.length, 4);
      for (final v in fridayVirtues) {
        expect(v.key, isNotEmpty);
        expect(v.sourceKey, isNotEmpty, reason: 'a virtue with no source is just a nice sentence');
        expect(v.emoji, isNotEmpty);
      }
    });

    test('each virtue and its source exists in BOTH languages', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      for (final v in fridayVirtues) {
        expect(en.get(v.key), isNot(v.key), reason: 'en ${v.key}');
        expect(ar.get(v.key), isNot(v.key), reason: 'ar ${v.key}');
        expect(en.get(v.sourceKey), isNot(v.sourceKey), reason: 'en ${v.sourceKey}');
        expect(ar.get(v.sourceKey), isNot(v.sourceKey), reason: 'ar ${v.sourceKey}');
      }
    });

    test('the Arabic sources actually name a narration', () {
      final ar = AppLocalizations(const Locale('ar'));
      for (final v in fridayVirtues) {
        final src = ar.get(v.sourceKey);
        expect(src.contains('رواه') || src.contains('متفق'), isTrue,
            reason: '${v.sourceKey} = "$src" should say where it comes from');
      }
    });

    test('every other Friday string the UI reads exists in both languages', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      const keys = [
        'friVirtuesTitle',
        'friStripNote',
        'friWeekTitle',
        'friWeekSub',
        'friTodayIs',
        'friTomorrow',
        'friDaysLeft',
        'friSunnahsOf',
        'friWindowNote',
        'friColumnMark',
        'fridayTitle',
        'fridaySub',
        'friday_kahf',
        'friday_ghusl',
        'friday_dua',
      ];
      for (final k in keys) {
        expect(en.get(k), isNot(k), reason: 'en $k');
        expect(ar.get(k), isNot(k), reason: 'ar $k');
      }
    });

    test('the countdown string keeps its {n} placeholder so the number lands', () {
      expect(AppLocalizations(const Locale('ar')).get('friDaysLeft'), contains('{n}'));
      expect(AppLocalizations(const Locale('en')).get('friDaysLeft'), contains('{n}'));
    });
  });

  group('the sunnahs', () {
    test('are the three the app already stored, so nothing is migrated', () {
      expect(fridaySunnahKeys, ['friday_kahf', 'friday_ghusl', 'friday_dua']);
      for (final k in fridaySunnahKeys) {
        expect(fridaySunnahEmoji.containsKey(k), isTrue, reason: k);
      }
    });

    test('fridayDone counts only Friday keys, and only true ones', () {
      expect(fridayDone(const {}), 0);
      expect(fridayDone(const {'friday_kahf': true}), 1);
      expect(fridayDone(const {'friday_kahf': false, 'friday_dua': true}), 1);
      expect(fridayDone(const {'friday_kahf': true, 'friday_ghusl': true, 'friday_dua': true}), 3);
      expect(fridayDone(const {'cleaning': true, 'callParents': true}), 0);
    });

    test('the closing line never scolds, in either language', () {
      for (final lang in ['ar', 'en']) {
        for (final done in [-1, 0, 1, 2, 3, 9]) {
          final line = fridayClosingLine(done, lang);
          expect(line, isNotEmpty);
          for (final bad in ['فاتك', 'فشل', 'قصّرت', 'missed', 'failed']) {
            expect(line.contains(bad), isFalse, reason: 'lang=$lang done=$done line="$line"');
          }
        }
      }
      expect(fridayClosingLine(3, 'ar'), contains('🤍'));
      expect(fridayClosingLine(0, 'ar'), contains('أجر'), reason: 'even the intention carries reward');
    });
  });

  group('Friday is readable (grandmother test)', () {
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

    Color over(Color fg, Color bg, double alpha) {
      final f = rgb(fg), b = rgb(bg);
      int mix(int i) => (f[i] * alpha + b[i] * (1 - alpha)).round().clamp(0, 255).toInt();
      return Color.fromARGB(255, mix(0), mix(1), mix(2));
    }

    // The exact papers the journal paints on (see app_themes.dart).
    const lightPaper = Color(0xFFFCF4EF);
    const darkPaper = Color(0xFF1E171A);
    const darkCard = Color(0xFF281F23);

    test('gold was the wrong choice — it is far too faint on light paper', () {
      // This is WHY Friday is green. If gold ever passes, the token split is
      // no longer justified and this test should be revisited.
      expect(ratio(CategoryColors.gold, lightPaper), lessThan(4.5));
    });

    test('the Friday ink clears WCAG AA on the light paper and on its own tint', () {
      final tint = over(CategoryColors.friday, lightPaper, 0.14);
      expect(ratio(CategoryColors.fridayInk, lightPaper), greaterThanOrEqualTo(4.5));
      expect(ratio(CategoryColors.fridayInk, tint), greaterThanOrEqualTo(4.5));
    });

    test('the Friday ink clears WCAG AA in the dark theme too', () {
      final tint = over(CategoryColors.friday, darkPaper, 0.22);
      expect(ratio(CategoryColors.fridayInkDark, darkPaper), greaterThanOrEqualTo(4.5));
      expect(ratio(CategoryColors.fridayInkDark, tint), greaterThanOrEqualTo(4.5));
      expect(ratio(CategoryColors.fridayInkDark, darkCard), greaterThanOrEqualTo(4.5));
    });

    test('Friday is not the same colour as any other category', () {
      // It has to be findable at a glance, so it must not collide.
      expect(CategoryColors.friday, isNot(CategoryColors.pamper));
      expect(CategoryColors.friday, isNot(CategoryColors.household));
      expect(CategoryColors.friday, isNot(CategoryColors.water));
    });
  });
}
