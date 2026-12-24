import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/dialect_profile.dart';

void main() {
  group('DialectProfile', () {
    test('Egyptian cities → egyptian', () {
      for (final id in ['cairo', 'giza', 'alexandria', 'benha', 'mansoura', 'assiut']) {
        final c = cityById(id);
        expect(DialectProfile.fromCity(c).dialect, Dialect.egyptian, reason: id);
      }
    });

    test('Hijazi cities → hijazi', () {
      for (final id in ['makkah', 'jeddah', 'madinah', 'taif']) {
        final c = cityById(id);
        expect(DialectProfile.fromCity(c).dialect, Dialect.hijazi, reason: id);
      }
    });

    test('Gulf cities → gulf', () {
      for (final id in ['riyadh', 'dammam', 'abha', 'kuwait', 'doha', 'manama', 'muscat', 'dubai', 'abudhabi']) {
        final c = cityById(id);
        expect(DialectProfile.fromCity(c).dialect, Dialect.gulf, reason: id);
      }
    });

    test('Amman → levantine', () {
      final c = cityById('amman');
      expect(DialectProfile.fromCity(c).dialect, Dialect.levantine);
    });

    test('GPS in Egypt box → egyptian', () {
      final c = City.custom(30.0444, 31.2357); // Cairo
      expect(DialectProfile.fromCity(c).dialect, Dialect.egyptian);
    });

    test('GPS in Makkah box → hijazi', () {
      final c = City.custom(21.3891, 39.8579);
      expect(DialectProfile.fromCity(c).dialect, Dialect.hijazi);
    });

    test('GPS in Dubai box → gulf', () {
      final c = City.custom(25.2048, 55.2708);
      expect(DialectProfile.fromCity(c).dialect, Dialect.gulf);
    });

    test('GPS in Levant box → levantine', () {
      // Damascus (33.51, 36.29): lat > 32.5 exits the Hejaz box first.
      final c = City.custom(33.51, 36.29);
      expect(DialectProfile.fromCity(c).dialect, Dialect.levantine);
    });

    test('GPS outside known boxes → formal', () {
      final c = City.custom(-33.8688, 151.2093); // Sydney
      expect(DialectProfile.fromCity(c).dialect, Dialect.formal);
    });

    test('coach voice mentions city for egyptian', () {
      final d = DialectProfile.fromCity(cityById('cairo'));
      final v = d.coachVoiceAr();
      expect(v, contains('المصرية'));
      expect(v, contains('القاهرة'));
      expect(d.code, 'egyptian');
    });

    test('coach voice for gulf mentions Gulf register', () {
      final d = DialectProfile.fromCity(cityById('dubai'));
      expect(d.coachVoiceAr(), contains('الخليجية'));
      expect(d.code, 'gulf');
    });

    test('UI labels are short and non-empty', () {
      expect(DialectProfile.fromCity(cityById('cairo')).label('ar'), 'مصرية');
      expect(DialectProfile.fromCity(cityById('dubai')).label('en'), 'gulf');
    });

    test('every city maps to a dialect (no throw)', () {
      for (final c in cities) {
        final d = DialectProfile.fromCity(c);
        expect(d.dialect, isNotNull);
        expect(d.cityLabelAr, isNotEmpty);
      }
    });
  });
}
