import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/prayer_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers/test_helper.dart';

/// Roadmap 17: PrayerSchedule.of memoisation.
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
    PrayerSchedule.debugClearCache();
  });

  test('same inputs return the identical instance', () {
    final city = cityById('cairo');
    final day = DateTime(2026, 6, 21, 15, 30); // time-of-day must not matter
    final a = PrayerSchedule.of(city, day);
    final b = PrayerSchedule.of(city, DateTime(2026, 6, 21));
    expect(identical(a, b), isTrue);
    expect(PrayerSchedule.debugCacheSize, 1);
  });

  test('changing a setting misses the cache (no stale times)', () {
    final city = cityById('cairo');
    final day = DateTime(2026, 6, 21);
    final shafi = PrayerSchedule.of(city, day);
    writeMadhab(AsrMadhab.hanafi);
    final hanafi = PrayerSchedule.of(city, day);
    expect(identical(shafi, hanafi), isFalse);
    expect(hanafi.asr.isAfter(shafi.asr), isTrue);
    writeCalculationMethod(CalculationMethodChoice.northAmerica);
    final isna = PrayerSchedule.of(city, day);
    expect(identical(hanafi, isna), isFalse);
    expect(isna.fajr.isAfter(hanafi.fajr), isTrue);
    // And switching back returns the original cached instance/values.
    writeMadhab(AsrMadhab.shafi);
    writeCalculationMethod(CalculationMethodChoice.automatic);
    expect(identical(PrayerSchedule.of(city, day), shafi), isTrue);
  });

  test('different city/day/coords are different entries', () {
    final day = DateTime(2026, 6, 21);
    PrayerSchedule.of(cityById('cairo'), day);
    PrayerSchedule.of(cityById('makkah'), day);
    PrayerSchedule.of(cityById('cairo'), day.add(const Duration(days: 1)));
    PrayerSchedule.of(City.custom(30.0444, 31.2357), day);
    expect(PrayerSchedule.debugCacheSize, 4);
  });

  test('cache is bounded', () {
    final city = cityById('cairo');
    for (var i = 0; i < 80; i++) {
      PrayerSchedule.of(city, DateTime(2026, 1, 1).add(Duration(days: i)));
    }
    expect(PrayerSchedule.debugCacheSize, lessThanOrEqualTo(32));
  });
}
