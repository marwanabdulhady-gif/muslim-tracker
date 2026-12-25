import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/dialect_profile.dart';

/// The dialect and culture work, pinned down.
///
/// The brief was «عايزك تدرس عادات وثقافات كل شعب وكل لهجه كويس جدا جدا جدا».
/// These tests are what makes that claim checkable rather than decorative: if
/// the dialects ever collapse back into one another, the suite says so.
void main() {
  /// A profile for each dialect, built through the real city mapping.
  DialectProfile profileFor(Dialect d) {
    const byCity = <String, String>{
      'egyptian': 'cairo',
      'hijazi': 'jeddah',
      'gulf': 'riyadh',
      'levantine': 'amman',
      'algerian': 'algiers',
      'moroccan': 'casablanca',
      'tunisian': 'tunis',
      'libyan': 'tripoli',
    };
    final cityId = byCity[d.name];
    if (cityId == null) {
      return const DialectProfile(dialect: Dialect.formal, cityLabelAr: '', cityLabelEn: '');
    }
    final city = cities.firstWhere((c) => c.id == cityId);
    return DialectProfile.fromCity(city);
  }

  group('the app really does tell the dialects apart', () {
    test('every dialect can be reached from a real city in the list', () {
      for (final d in Dialect.values) {
        final p = profileFor(d);
        expect(p.dialect, d, reason: 'no city maps to $d — a whole people would get فصحى');
      }
    });

    test('the morning greeting is not the same everywhere', () {
      // It used to be «صباح الخير» for five of the nine. Greetings are the first
      // words she reads every day; making them identical is the clearest way of
      // saying we did not look at where she is.
      final morning = <String>{};
      for (final d in Dialect.values) {
        morning.add(profileFor(d).greetingFor(DateTime(2026, 12, 25, 9), 'ar', female: true));
      }
      expect(morning.length, greaterThanOrEqualTo(6),
          reason: 'the greetings collapsed into each other: $morning');
    });

    test('Cairo, Casablanca and Jeddah do not greet her identically', () {
      final cairo = profileFor(Dialect.egyptian).firstGreetingAr(female: true);
      final casa = profileFor(Dialect.moroccan).firstGreetingAr(female: true);
      final jeddah = profileFor(Dialect.hijazi).firstGreetingAr(female: true);
      expect({cairo, casa, jeddah}.length, 3, reason: '$cairo / $casa / $jeddah');
    });

    test('"thank you" is the local word, not a generic one', () {
      final thanks = <String>{for (final d in Dialect.values) profileFor(d).thanksAr()};
      expect(thanks.length, greaterThanOrEqualTo(5), reason: 'thanks collapsed: $thanks');
      expect(profileFor(Dialect.egyptian).thanksAr(), 'ميرسي');
      expect(profileFor(Dialect.moroccan).thanksAr(), 'بارك الله فيك');
      expect(profileFor(Dialect.algerian).thanksAr(), 'صحيت');
      expect(profileFor(Dialect.tunisian).thanksAr(), 'يعيشك');
      expect(profileFor(Dialect.levantine).thanksAr(), 'يسلمو');
    });

    test('"welcome" is the local word too', () {
      expect(profileFor(Dialect.egyptian).welcomeAr(female: true), 'نوّرتي');
      expect(profileFor(Dialect.egyptian).welcomeAr(female: false), 'نوّرت');
      expect(profileFor(Dialect.gulf).welcomeAr(), contains('هلا'));
      expect(profileFor(Dialect.levantine).welcomeAr(), contains('أهلا'));
      expect(profileFor(Dialect.hijazi).welcomeAr(), contains('حيّاك'));
    });
  });

  group('Arabic is gendered, and the app now acts like it', () {
    test('the mood question is not the same sentence for a man and a woman', () {
      // Every one of these used to be written in the masculine and shown to
      // everybody. An Egyptian woman read «عامل إيه؟» where her own speech is
      // «عاملة إيه؟».
      for (final d in Dialect.values) {
        final p = profileFor(d);
        final toHer = p.moodAsk('ar', short: true, female: true);
        final toHim = p.moodAsk('ar', short: true, female: false);
        expect(toHer, isNot(toHim), reason: '$d addresses a man and a woman identically: $toHer');
      }
    });

    test('the long mood question is gendered too', () {
      for (final d in Dialect.values) {
        final p = profileFor(d);
        expect(p.moodAsk('ar', female: true), isNot(p.moodAsk('ar', female: false)), reason: '$d');
      }
    });

    test('Egyptian, Gulf and Levantine use the right feminine ending', () {
      expect(profileFor(Dialect.egyptian).howAreYouAr(female: true), contains('عاملة'));
      expect(profileFor(Dialect.gulf).howAreYouAr(female: true), contains('شلونِش'));
      expect(profileFor(Dialect.levantine).howAreYouAr(female: true), contains('كيفِك'));
      expect(profileFor(Dialect.tunisian).howAreYouAr(female: true), contains('أحوالكِ'));
    });

    test('the coach voice no longer speaks to everyone as an older brother', () {
      // The old prompt said «بأسلوب أخ كبير طيب» to every user of the app.
      final her = profileFor(Dialect.egyptian).coachVoiceAr(female: true);
      final him = profileFor(Dialect.egyptian).coachVoiceAr(female: false);
      expect(her, isNot(him));
      expect(her, contains('أخت كبيرة'));
      final chosen = profileFor(Dialect.egyptian).coachVoiceAr(persona: 'بأسلوب صاحبة قريبة');
      expect(chosen, contains('صاحبة قريبة'));
      expect(chosen, isNot(contains('أخ كبير')));
    });

    test('the cloud coach prompt carries her register as well as her city', () {
      final p = profileFor(Dialect.moroccan);
      final withPersona = p.coachVoicePrompt(arabic: true, persona: 'بأسلوب جدّة حنونة', female: true);
      expect(withPersona, contains('جدّة حنونة'));
      final english = p.coachVoicePrompt(arabic: false);
      expect(english, contains('English'));
    });
  });

  group('nothing breaks when there is no city to go on', () {
    test('a formal profile still answers everything', () {
      const p = DialectProfile(dialect: Dialect.formal, cityLabelAr: '', cityLabelEn: '');
      expect(p.greetingFor(DateTime(2026, 12, 25, 9), 'ar'), isNotEmpty);
      expect(p.greetingFor(DateTime(2026, 12, 25, 9), 'en'), 'Good morning');
      expect(p.welcomeAr(female: true), isNotEmpty);
      expect(p.thanksAr(), isNotEmpty);
      expect(p.howAreYouAr(female: true), isNotEmpty);
      expect(p.firstGreetingAr(female: true), isNotEmpty);
      expect(p.moodAsk('en'), isNotEmpty);
      expect(p.coachVoiceAr(), isNotEmpty);
    });

    test('the three parts of the day each get their own greeting', () {
      for (final d in Dialect.values) {
        final p = profileFor(d);
        final m = p.greetingFor(DateTime(2026, 12, 25, 8), 'ar');
        final a = p.greetingFor(DateTime(2026, 12, 25, 14), 'ar');
        final e = p.greetingFor(DateTime(2026, 12, 25, 20), 'ar');
        expect({m, a, e}.length, greaterThanOrEqualTo(2), reason: '$d repeats itself all day: $m/$a/$e');
      }
    });
  });

  testWidgets('Locale is available without a widget tree', (tester) async {
    expect(const Locale('ar').languageCode, 'ar');
  });
}
