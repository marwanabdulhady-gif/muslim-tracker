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

    test('Maghrebi cities → algerian / moroccan / tunisian / libyan', () {
      for (final id in ['algiers', 'oran']) {
        expect(DialectProfile.fromCity(cityById(id)).dialect, Dialect.algerian, reason: id);
      }
      for (final id in ['casablanca', 'rabat', 'marrakech']) {
        expect(DialectProfile.fromCity(cityById(id)).dialect, Dialect.moroccan, reason: id);
      }
      for (final id in ['tunis', 'sfax']) {
        expect(DialectProfile.fromCity(cityById(id)).dialect, Dialect.tunisian, reason: id);
      }
      for (final id in ['tripoli', 'benghazi']) {
        expect(DialectProfile.fromCity(cityById(id)).dialect, Dialect.libyan, reason: id);
      }
    });

    test('GPS in the Levant is levantine, not Hijazi or Egyptian', () {
      const places = {
        'Amman': (31.95, 35.93),
        'Jerusalem': (31.78, 35.22),
        'Gaza': (31.50, 34.47),
        'Beirut': (33.89, 35.50),
        'Damascus': (33.51, 36.29),
      };
      places.forEach((name, at) => expect(DialectProfile.fromCity(City.custom(at.$1, at.$2)).dialect, Dialect.levantine, reason: name));
      // Neighbours keep their own.
      expect(DialectProfile.fromCity(City.custom(28.38, 36.57)).dialect, Dialect.hijazi, reason: 'Tabuk');
      expect(DialectProfile.fromCity(City.custom(31.13, 33.80)).dialect, Dialect.egyptian, reason: 'Arish');
    });

    test('GPS in Maghreb boxes → matching dialect', () {
      // Algiers
      expect(DialectProfile.fromCity(City.custom(36.7538, 3.0588)).dialect, Dialect.algerian);
      // Casablanca
      expect(DialectProfile.fromCity(City.custom(33.5731, -7.5898)).dialect, Dialect.moroccan);
      // Tunis
      expect(DialectProfile.fromCity(City.custom(36.8065, 10.1815)).dialect, Dialect.tunisian);
      // Tripoli
      expect(DialectProfile.fromCity(City.custom(32.8872, 13.1913)).dialect, Dialect.libyan);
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

    test('coach voice speaks to a woman as a sister, and never names the city', () {
      final d = DialectProfile.fromCity(cityById('cairo'));
      final v = d.coachVoiceAr();
      expect(v, contains('المصرية'));
      expect(v, isNot(contains('القاهرة')));
      for (final dialect in Dialect.values) {
        final p = DialectProfile.of(dialect);
        expect(p.coachVoiceAr(her: true), allOf(contains('أخت كبيرة'), contains('المؤنث')));
        expect(p.coachVoiceAr(), allOf(contains('أخ كبير'), contains('المذكر')));
        expect(p.moodAsk('ar', her: true), contains('اختاري '), reason: dialect.name);
      }
      expect(const DialectProfile.of(Dialect.egyptian).moodAsk('ar', short: true, her: true), 'عاملة إيه النهارده؟');
      expect(const DialectProfile.of(Dialect.algerian).moodAsk('ar', short: true, her: true), startsWith('واش راكي'));
      expect(const DialectProfile.of(Dialect.moroccan).moodAsk('ar', short: true, her: true), startsWith('كيدايرة'));
      // «وش» is a face in Egypt only
      for (final dialect in Dialect.values.where((d) => d != Dialect.egyptian)) {
        expect(DialectProfile.of(dialect).moodAsk('ar'), isNot(contains(' وش ')), reason: dialect.name);
      }
      expect(d.code, 'egyptian');
    });

    test('coach voice for gulf mentions Gulf register', () {
      final d = DialectProfile.fromCity(cityById('dubai'));
      expect(d.coachVoiceAr(), contains('الخليجية'));
      expect(d.code, 'gulf');
    });

    test('Maghrebi coach voices and UI lines are local', () {
      final dz = DialectProfile.fromCity(cityById('algiers'));
      expect(dz.coachVoiceAr(), contains('الجزائرية'));
      expect(dz.label('ar'), 'جزائرية');
      expect(dz.greetingFor(DateTime(2026, 1, 1, 9), 'ar'), contains('لاباس'));
      expect(dz.moodAsk('ar'), contains('لاباس'));

      final ma = DialectProfile.fromCity(cityById('casablanca'));
      expect(ma.coachVoiceAr(), contains('المغربية'));
      expect(ma.label('ar'), 'مغربية');
      expect(ma.greetingFor(DateTime(2026, 1, 1, 9), 'ar'), contains('لاباس'));

      final tn = DialectProfile.fromCity(cityById('tunis'));
      expect(tn.coachVoiceAr(), contains('التونسية'));
      expect(tn.label('ar'), 'تونسية');
      expect(tn.moodAsk('ar'), contains('شنوة'));
      expect(tn.moodAsk('ar', short: true), contains('شنوة'));

      final ly = DialectProfile.fromCity(cityById('tripoli'));
      expect(ly.coachVoiceAr(), contains('الليبية'));
      expect(ly.label('ar'), 'ليبية');
      expect(ly.code, 'libyan');
    });

    test('every Maghrebi city has a pin on the map box', () {
      const lngMin = -13.5, lngMax = 62.0, latMin = 15.0, latMax = 40.0;
      for (final id in ['casablanca', 'rabat', 'marrakech', 'algiers', 'oran', 'tunis', 'sfax', 'tripoli', 'benghazi']) {
        final c = cityById(id);
        expect(c.lng >= lngMin && c.lng <= lngMax, isTrue, reason: id);
        expect(c.lat >= latMin && c.lat <= latMax, isTrue, reason: id);
      }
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
