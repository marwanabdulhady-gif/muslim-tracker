import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';

/// A missing translation key is silent in this app.
///
/// `AppLocalizations.get` returns *the key itself* when it cannot find a
/// translation, and nothing in `flutter analyze` or any widget test complains —
/// the screen just quietly shows `rewardTermTitle` where a sentence should be.
/// That had actually happened: five settings strings existed in Arabic and were
/// simply absent from the English map, so an English user's settings page had
/// raw identifiers on it.
///
/// These tests make that class of bug impossible to ship again. They are pure:
/// `AppLocalizations` can be built directly from a Locale, so there is no
/// widget tree, no Hive and no pumping here.
void main() {
  final en = AppLocalizations(const Locale('en'));
  final ar = AppLocalizations(const Locale('ar'));

  test('a missing key really does come back as the key itself', () {
    // The premise of every other test in this file.
    expect(en.get('thisKeyDoesNotExist'), 'thisKeyDoesNotExist');
    expect(ar.get('thisKeyDoesNotExist'), 'thisKeyDoesNotExist');
  });

  group('every string this feature set needs exists in BOTH languages', () {
    const keys = <String>[
      // Friday
      'fridayTitle', 'fridaySub', 'friday_kahf', 'friday_ghusl', 'friday_dua',
      'friVirtuesTitle', 'friV_day', 'friV_daySrc', 'friV_salawat',
      'friV_salawatSrc', 'friV_kahf', 'friV_kahfSrc', 'friV_hour',
      'friV_hourSrc', 'friStripNote', 'friSunnahsOf', 'friWindowNote',
      'friWeekTitle', 'friWeekSub', 'friTodayIs', 'friTomorrow',
      'friDaysLeft', 'friColumnMark',
      // Coach button
      'coachTitle', 'coachOpenChat', 'coachQuickActions', 'coachLongPressHint',
      'coachDisclaimer',
      'exportTitle', 'exportSub', 'exportCopy', 'exportDone',
      'whiteDaysTitle', 'whiteDaysToday', 'whiteDaysIn',
      'logMode', 'urgeTitle',
      // Cycle care
      'cycleCareTitle', 'cycleMarkOn', 'cycleMarkedDone', 'cycleUnmarkedDone',
      'cycleGentleNoteTitle', 'cycleOpen', 'cycleBodyPure', 'cycleNoQada',
      'cycleReward', 'cycleNotMedical', 'cyclePrivate', 'cycleNeverLogged',
      'cycleWorshipTitle', 'cyclePartnerTitle', 'cycleLoadTitle',
      'cycleSay1', 'cycleHe1', 'cycleLoadBoth', 'cycleLoadPlain',
      // Balance, including the newly added engaged state
      'careTitle', 'balEngaged', 'cycleHeadsUpToggle',
      // Settings strings that were missing in English until this commit
      'seasonTitle', 'seasonSub', 'rewardTermTitle', 'rewardTermSub',
      'rewardTermNote', 'hijriOffset',
    ];

    for (final key in keys) {
      test(key, () {
        final e = en.get(key);
        final a = ar.get(key);
        expect(e, isNot(key), reason: 'no English string for "$key" — the UI would show the raw key');
        expect(a, isNot(key), reason: 'no Arabic string for "$key" — the UI would show the raw key');
        expect(e.trim(), isNotEmpty);
        expect(a.trim(), isNotEmpty);
      });
    }
  });

  test('English is English and Arabic is Arabic for the shared keys', () {
    // A cheap sanity check that the two maps are actually different maps and
    // not the same one wired up twice.
    expect(en.get('fridayTitle'), isNot(ar.get('fridayTitle')));
    expect(ar.get('fridayTitle'), contains('الجمعة'));
    expect(ar.get('cycleMarkOn'), contains('النهارده'));
    expect(en.get('cycleMarkOn'), isNot(contains('ال')));
  });

  test('the two language maps have exactly the same keys', () {
    // Read the source and diff the maps. Coarse, but it is the only way to see
    // the whole table from outside, and it catches the bug wherever it appears
    // — not just in the keys we happened to think of above.
    final source = File('lib/l10n/app_localizations.dart').readAsStringSync();

    final enStart = source.indexOf("'en': {");
    final arStart = source.indexOf("'ar': {");
    expect(enStart, greaterThan(-1), reason: "could not find the 'en' map — update this test");
    expect(arStart, greaterThan(enStart), reason: "could not find the 'ar' map — update this test");

    final enKeys = RegExp(r"^\s*'([^']+)'\s*:", multiLine: true)
        .allMatches(source.substring(enStart, arStart))
        .map((m) => m.group(1)!)
        .toSet()
      ..remove('en');
    final arKeys = RegExp(r"^\s*'([^']+)'\s*:", multiLine: true)
        .allMatches(source.substring(arStart))
        .map((m) => m.group(1)!)
        .toSet()
      ..remove('ar');

    // If either of these trips, the file format changed and this test needs
    // rewriting — that is a much cheaper failure than a screen full of keys.
    expect(enKeys.length, greaterThan(800));
    expect(arKeys.length, greaterThan(800));

    final missingInEnglish = arKeys.difference(enKeys).toList()..sort();
    final missingInArabic = enKeys.difference(arKeys).toList()..sort();

    expect(missingInEnglish, isEmpty,
        reason: 'Arabic has these keys and English does not, so English users '
            'see the raw key on screen: $missingInEnglish');
    expect(missingInArabic, isEmpty,
        reason: 'English has these keys and Arabic does not, so Arabic users '
            'see the raw key on screen: $missingInArabic');
  });

  test('the slur is nowhere in the app, in any language, ever', () {
    // The user of this app was explicit: «مبنقولش نجسة خالص — دي كلمة عيب في
    // العرف». Not even denied, not even to reassure her, because the word
    // itself is the insult and repeating it to deny it still puts it in front
    // of her. So this scans the WHOLE table, not just the women's section, and
    // it fails on an occurrence anywhere.
    final source = File('lib/l10n/app_localizations.dart').readAsStringSync();
    for (final word in const ['نجسة', 'نجس', 'نجاسة', 'قذرة', 'وسخة', 'رجسة']) {
      expect(source.contains(word), isFalse,
          reason: '«$word» must not appear anywhere in the app — say the positive instead');
    }
    for (final word in const ['impure', 'unclean', 'filthy']) {
      expect(source.toLowerCase().contains(word), isFalse,
          reason: '"$word" must not appear anywhere in the app');
    }
  });

  test('no shipped string is empty or just whitespace', () {
    final source = File('lib/l10n/app_localizations.dart').readAsStringSync();
    final empty = RegExp(r"^\s*'([^']+)'\s*:\s*''\s*,", multiLine: true)
        .allMatches(source)
        .map((m) => m.group(1)!)
        .toList();
    expect(empty, isEmpty, reason: 'empty strings render as a blank space: $empty');
  });
}
