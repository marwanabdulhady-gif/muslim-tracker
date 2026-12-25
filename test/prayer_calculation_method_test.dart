import 'dart:io';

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

/// Roadmap 14: user-selectable calculation method, default unchanged.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
  });
  setUp(() async => Hive.box('settings').clear());

  test('fresh install defaults to automatic (city method)', () {
    expect(readCalculationMethod(), CalculationMethodChoice.automatic);
    final city = cityById('cairo');
    final day = DateTime(2026, 6, 21);
    final implicit = PrayerSchedule.of(city, day);
    final explicit = PrayerSchedule.of(city, day, method: CalculationMethodChoice.automatic);
    expect(implicit.fajr, explicit.fajr);
    expect(implicit.isha, explicit.isha);
  });

  test('override actually moves Fajr/Isha and is remembered', () {
    final city = cityById('cairo'); // egyptian by default
    final day = DateTime(2026, 6, 21);
    final auto = PrayerSchedule.of(city, day, method: CalculationMethodChoice.automatic);
    final isna = PrayerSchedule.of(city, day, method: CalculationMethodChoice.northAmerica);
    // ISNA uses shallower angles (15/15 vs 19.5/17.5): later Fajr, earlier Isha.
    expect(isna.fajr.isAfter(auto.fajr), isTrue);
    expect(isna.isha.isBefore(auto.isha), isTrue);
    writeCalculationMethod(CalculationMethodChoice.ummAlQura);
    expect(readCalculationMethod(), CalculationMethodChoice.ummAlQura);
    expect(PrayerSchedule.of(city, day).fajr,
        PrayerSchedule.of(city, day, method: CalculationMethodChoice.ummAlQura).fajr);
  });

  test('unknown saved value falls back to automatic', () {
    Hive.box('settings').put('calculationMethod', 'fromTheFuture');
    expect(readCalculationMethod(), CalculationMethodChoice.automatic);
  });

  test('every choice has ar+en labels', () {
    final en = AppLocalizations(const Locale('en'));
    final ar = AppLocalizations(const Locale('ar'));
    for (final k in ['calcMethodTitle', 'calcMethodSub', 'calcMethodNote',
        ...CalculationMethodChoice.values.map((c) => c.l10nKey)]) {
      expect(en.get(k), isNot(k), reason: 'en $k');
      expect(ar.get(k), isNot(k), reason: 'ar $k');
    }
  });
}
