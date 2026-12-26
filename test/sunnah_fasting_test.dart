import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/sunnah_fasting.dart';

void main() {
  // 2026-12-25 is a Friday (verified: 2026-12-21 Monday).
  test('Monday and Thursday are fast days, neighbours are not', () {
    expect(DateTime(2026, 12, 21).weekday, DateTime.monday);
    expect(SunnahFasting.isFastDay(DateTime(2026, 12, 21)), isTrue);
    expect(SunnahFasting.isFastDay(DateTime(2026, 12, 24)), isTrue); // Thu
    for (final d in [22, 23, 25, 26, 27]) {
      expect(SunnahFasting.isFastDay(DateTime(2026, 12, d)), isFalse, reason: 'Dec $d');
    }
  });

  test('next fast day / days until, across a week boundary', () {
    expect(SunnahFasting.daysUntil(DateTime(2026, 12, 21)), 0); // Mon
    expect(SunnahFasting.daysUntil(DateTime(2026, 12, 25)), 3); // Fri -> Mon 28
    expect(SunnahFasting.nextFastDay(DateTime(2026, 12, 25)), DateTime(2026, 12, 28));
    expect(SunnahFasting.nextDayNameKey(DateTime(2026, 12, 25)), 'fastingMonday');
    expect(SunnahFasting.daysUntil(DateTime(2026, 12, 22)), 2); // Tue -> Thu
    expect(SunnahFasting.nextDayNameKey(DateTime(2026, 12, 22)), 'fastingThursday');
    for (var i = 0; i < 30; i++) {
      final from = DateTime(2026, 12, 1).add(Duration(days: i));
      expect(SunnahFasting.daysUntil(from), inInclusiveRange(0, 3));
      expect(SunnahFasting.isFastDay(SunnahFasting.nextFastDay(from)), isTrue);
    }
  });

  test('gentle ar+en wording, no guilt language', () {
    for (final loc in [const Locale('en'), const Locale('ar')]) {
      final l = AppLocalizations(loc);
      for (final k in ['sunnahFastingTitle', 'sunnahFastingToday', 'sunnahFastingIn', 'fastingMonday', 'fastingThursday']) {
        expect(l.get(k), isNot(k), reason: '${loc.languageCode} $k');
      }
    }
    final en = AppLocalizations(const Locale('en')).get('sunnahFastingIn').toLowerCase();
    expect(en, contains('only if you would like'));
  });
}
