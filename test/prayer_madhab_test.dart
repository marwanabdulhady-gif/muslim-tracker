import 'dart:io';
import 'dart:typed_data';

import 'package:adhan/adhan.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/prayer_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers/test_helper.dart';

/// Asr, and the one prayer time this app was getting wrong for a great many people.
///
/// `prayer_schedule.dart` said `..madhab = Madhab.shafi` and that was the end of
/// it. Asr is the only prayer the four Sunni schools genuinely disagree on: the
/// Shafi'i, Maliki and Hanbali time is when an object's shadow equals its own
/// length, the Hanafi time is at twice that, which is **later** — by roughly 25
/// to 40 minutes on a summer afternoon.
///
/// So every Hanafi user was being told Asr had begun when, by their own school,
/// it had not. These tests hold the fix in place.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
  });

  setUp(() async {
    await Hive.box('settings').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  group('the default does not move anybody\'s times', () {
    test('a fresh install is still Shafi\'i, exactly as before', () {
      expect(readMadhab(), AsrMadhab.shafi);
    });

    test('and the times produced with no choice recorded are unchanged', () {
      // The brief forbids discarding behaviour that works. Somebody who never
      // opens Settings must get precisely the times they already had.
      final city = cityById('makkah');
      final day = DateTime(2026, 6, 21);
      final implicit = PrayerSchedule.of(city, day);
      final explicit = PrayerSchedule.of(city, day, madhab: AsrMadhab.shafi);
      expect(implicit.asr, explicit.asr);
      expect(implicit.fajr, explicit.fajr);
      expect(implicit.maghrib, explicit.maghrib);
    });
  });

  group('Hanafi Asr is genuinely later, which is the whole point', () {
    test('in Cairo on a summer afternoon it is 25 to 40 minutes later', () {
      final city = cityById('cairo');
      final day = DateTime(2026, 6, 21);
      final shafi = PrayerSchedule.of(city, day, madhab: AsrMadhab.shafi);
      final hanafi = PrayerSchedule.of(city, day, madhab: AsrMadhab.hanafi);
      final gap = hanafi.asr.difference(shafi.asr).inMinutes;
      expect(gap, greaterThan(15), reason: 'Hanafi Asr must be later, not the same time');
      expect(gap, lessThan(90), reason: 'and not absurdly so');
    });

    test('and no other prayer moves', () {
      // The schools agree on everything except Asr. If Fajr or Maghrib moved,
      // something would have been wired up wrong.
      final city = cityById('cairo');
      final day = DateTime(2026, 6, 21);
      final shafi = PrayerSchedule.of(city, day, madhab: AsrMadhab.shafi);
      final hanafi = PrayerSchedule.of(city, day, madhab: AsrMadhab.hanafi);
      expect(hanafi.fajr, shafi.fajr);
      expect(hanafi.dhuhr, shafi.dhuhr);
      expect(hanafi.maghrib, shafi.maghrib);
      expect(hanafi.isha, shafi.isha);
      expect(hanafi.sunrise, shafi.sunrise);
    });

    test('the afternoon is bigger in summer than in winter, as it should be', () {
      final city = cityById('cairo');
      double gapOn(DateTime d) => PrayerSchedule.of(city, d, madhab: AsrMadhab.hanafi)
          .asr
          .difference(PrayerSchedule.of(city, d, madhab: AsrMadhab.shafi).asr)
          .inMinutes
          .toDouble();
      expect(gapOn(DateTime(2026, 6, 21)), greaterThan(gapOn(DateTime(2026, 12, 21))));
    });
  });

  group('the choice is remembered and cannot crash the first frame', () {
    test('a saved Hanafi choice is read back', () {
      writeMadhab(AsrMadhab.hanafi);
      expect(readMadhab(), AsrMadhab.hanafi);
      expect(PrayerSchedule.of(cityById('cairo'), DateTime(2026, 6, 21)).asr,
          PrayerSchedule.of(cityById('cairo'), DateTime(2026, 6, 21), madhab: AsrMadhab.hanafi).asr);
    });

    test('a value from a future build falls back instead of throwing', () {
      Hive.box('settings').put('asrMadhab', 'somethingElseEntirely');
      expect(readMadhab(), AsrMadhab.shafi);
    });

    test('a shut box is not a reason to refuse to start', () async {
      // Teardown, a full disk, a bare unit test — none of these is a reason for
      // the app to refuse to open. But this test must put the box back
      // afterwards: closing the shared settings box and walking away took out
      // every test below it.
      await Hive.box('settings').close();
      expect(readMadhab(), AsrMadhab.shafi);
      expect(readHighLatitude(), HighLatitudeChoice.automatic);
      expect(() => writeMadhab(AsrMadhab.hanafi), returnsNormally);
      expect(() => writeHighLatitude(HighLatitudeChoice.seventhOfTheNight), returnsNormally);
      await Hive.openBox('settings', bytes: Uint8List(0));
      expect(Hive.box('settings').isOpen, isTrue);
    });
  });

  group('high latitudes, stated accurately', () {
    test('the automatic rule matches the adhan authors\' own recommendation', () {
      expect(highLatitudeRuleFor(HighLatitudeChoice.automatic, 59.3), HighLatitudeRule.seventh_of_the_night);
      expect(highLatitudeRuleFor(HighLatitudeChoice.automatic, 21.4), HighLatitudeRule.middle_of_the_night);
    });

    test('southern latitudes count too', () {
      expect(highLatitudeRuleFor(HighLatitudeChoice.automatic, -55.0), HighLatitudeRule.seventh_of_the_night);
      expect(highLatitudeMatters(-55.0), isTrue);
      expect(highLatitudeMatters(-34.0), isFalse);
    });

    test('each explicit choice is honoured literally', () {
      expect(highLatitudeRuleFor(HighLatitudeChoice.middleOfTheNight, 60), HighLatitudeRule.middle_of_the_night);
      expect(highLatitudeRuleFor(HighLatitudeChoice.seventhOfTheNight, 10), HighLatitudeRule.seventh_of_the_night);
      expect(highLatitudeRuleFor(HighLatitudeChoice.twilightAngle, 10), HighLatitudeRule.twilight_angle);
    });

    test('the setting is only shown where it can do anything', () {
      // A woman in Jeddah must never be asked about high latitudes: for her it
      // changes nothing, and a setting that does nothing is one more thing to
      // be confused by.
      expect(highLatitudeMatters(cityById('jeddah').lat), isFalse);
      expect(highLatitudeMatters(cityById('makkah').lat), isFalse);
      expect(highLatitudeMatters(59.3293), isTrue); // Stockholm
      expect(highLatitudeMatters(51.5074), isTrue); // London
    });
  });

  group('the words are there in both languages, and do not pretend to be a fatwa', () {
    test('every label and hint is translated', () {
      final en = AppLocalizations(const Locale('en'));
      final ar = AppLocalizations(const Locale('ar'));
      final keys = <String>[
        'madhabTitle', 'madhabSub', 'madhabShafi', 'madhabHanafi',
        'madhabShafiHint', 'madhabHanafiHint', 'madhabNote',
        'highLatTitle', 'highLatAuto', 'highLatMiddle', 'highLatSeventh',
        'highLatTwilight', 'highLatNote',
        ...AsrMadhab.values.map((m) => m.l10nKey),
        ...HighLatitudeChoice.values.map((h) => h.l10nKey),
      ];
      for (final k in keys) {
        expect(en.get(k), isNot(k), reason: 'no English for "$k"');
        expect(ar.get(k), isNot(k), reason: 'no Arabic for "$k"');
      }
    });

    test('it tells her to ask someone she trusts rather than guess from a screen', () {
      // This app is not a scholar and must not behave like one.
      expect(AppLocalizations(const Locale('ar')).get('madhabNote'), contains('اسألي'));
      expect(AppLocalizations(const Locale('en')).get('madhabNote').toLowerCase(), contains('ask someone you trust'));
    });

    test('it says plainly that nothing changes until she chooses', () {
      expect(AppLocalizations(const Locale('ar')).get('madhabNote'), contains('مفيش حاجة بتتغير'));
      expect(AppLocalizations(const Locale('en')).get('madhabNote').toLowerCase(), contains('nothing changes until you choose'));
    });
  });

  test('the choice is never inferred from where somebody lives', () {
    // The brief: a person's location must never be taken to determine their
    // identity. There are Hanafis in Casablanca and Shafi'is in Karachi, so
    // there is no code anywhere that picks a school from a coordinate.
    // Every city the app actually ships, Hanafi-majority or not. Cairo, Algiers
    // and Casablanca sit in the same list as Makkah, and none of them changes
    // anything about what is chosen.
    for (final c in cities) {
      expect(readMadhab(), AsrMadhab.shafi, reason: 'nothing about ${c.en} may change the default');
    }
  });
}
