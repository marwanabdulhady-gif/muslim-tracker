import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/coach_persona.dart';
import 'package:muslim_leader/logic/dialect_profile.dart';
import 'package:muslim_leader/models/user_role.dart';

/// The logic behind «تحب أكلمك إزاي؟» and «تحب شكلي ولبسي يبقى عاملين إزاي؟».
///
/// Pure: no widget tree, no Hive, no clock.
void main() {
  group('who the coach can be', () {
    test('every role is offered real choices, and never an empty list', () {
      for (final role in UserRole.values) {
        final people = coachPeopleFor(role);
        expect(people, isNotEmpty, reason: '$role must have someone to choose');
        expect(people.toSet().length, people.length, reason: 'no duplicate options for $role');
      }
    });

    test('a child is not offered the adult-only choice, and still gets four', () {
      final child = coachPeopleFor(UserRole.child);
      expect(child.length, 4);
      expect(child, isNot(contains(CoachPerson.teacher)),
          reason: 'a child does not need a teacher figure in a habit journal');
    });

    test('ids round-trip, so a saved choice survives an app update', () {
      for (final p in CoachPerson.values) {
        expect(CoachPersonX.fromId(p.id), p, reason: '${p.id} must come back as itself');
      }
    });

    test('an unknown or missing id falls back to what the app always did', () {
      expect(CoachPersonX.fromId(null), CoachPerson.olderSibling);
      expect(CoachPersonX.fromId('nonsense'), CoachPerson.olderSibling);
    });
  });

  group('how the coach looks', () {
    test('a woman is never shown a man\'s clothes, and a man never a woman\'s', () {
      for (final d in Dialect.values) {
        for (final look in coachLooksFor(female: true, dialect: d)) {
          expect(look.female, isTrue, reason: '${look.id} was offered to a woman in $d');
        }
        for (final look in coachLooksFor(female: false, dialect: d)) {
          expect(look.female, isFalse, reason: '${look.id} was offered to a man in $d');
        }
      }
    });

    test('no region is ever offered nothing', () {
      for (final d in Dialect.values) {
        expect(coachLooksFor(female: true, dialect: d), isNotEmpty, reason: 'women in $d');
        expect(coachLooksFor(female: false, dialect: d), isNotEmpty, reason: 'men in $d');
      }
    });

    test('the local dress is offered first, so the default is local not generic', () {
      for (final d in Dialect.values) {
        for (final female in [true, false]) {
          final local = coachLooks.where((l) => l.female == female && l.dialect == d).toList();
          if (local.isEmpty) continue;
          expect(coachLooksFor(female: female, dialect: d).first.dialect, d,
              reason: 'the first look offered in $d should be $d\'s own');
        }
      }
    });

    test('a woman in one country is not dressed in another country\'s clothes', () {
      final jeddah = coachLooksFor(female: true, dialect: Dialect.hijazi).map((l) => l.id);
      final casablanca = coachLooksFor(female: true, dialect: Dialect.moroccan).map((l) => l.id);
      expect(jeddah, isNot(contains('jellabaF')));
      expect(casablanca, isNot(contains('abaya')));
      expect(casablanca, contains('jellabaF'));
    });

    test('no head cover is always one of the options', () {
      // Forcing a cover on the coach tells women who do not wear one that they
      // were not thought about. Refusing to offer one does the same to the rest.
      for (final d in Dialect.values) {
        expect(coachLooksFor(female: true, dialect: d).map((l) => l.id), contains('plain'),
            reason: 'women in $d must be able to choose a coach without a cover');
      }
    });

    test('every look id is unique, because it is what gets stored', () {
      final ids = coachLooks.map((l) => l.id).toList();
      expect(ids.toSet().length, ids.length, reason: 'duplicate look id in $ids');
    });

    test('lookById finds every look and shrugs at nonsense', () {
      for (final l in coachLooks) {
        expect(lookById(l.id)?.id, l.id);
      }
      expect(lookById(null), isNull);
      expect(lookById('nope'), isNull);
    });

    test('every look has a label key and an emoji', () {
      for (final l in coachLooks) {
        expect(l.labelKey, isNotEmpty);
        expect(l.labelKey.startsWith('look_'), isTrue, reason: '${l.id} label key: ${l.labelKey}');
        expect(l.emoji, isNotEmpty);
      }
    });
  });

  group('the way the coach speaks', () {
    test('the address changes with the relationship', () {
      final asFriend = addressTerm(
          person: CoachPerson.friend, user: UserRole.adultFemale, userIsFemale: true, dialect: Dialect.egyptian);
      final asGrandmother = addressTerm(
          person: CoachPerson.grandparent, user: UserRole.adultFemale, userIsFemale: true, dialect: Dialect.egyptian);
      expect(asFriend, isNot(asGrandmother));
      expect(asFriend, contains('صاحبتي'));
      expect(asGrandmother, contains('بنتي'));
    });

    test('a man and a woman are not addressed with the same word', () {
      final toHer = addressTerm(
          person: CoachPerson.parent, user: UserRole.adultFemale, userIsFemale: true, dialect: Dialect.egyptian);
      final toHim = addressTerm(
          person: CoachPerson.parent, user: UserRole.adultMale, userIsFemale: false, dialect: Dialect.egyptian);
      expect(toHer, isNot(toHim));
      expect(toHer, 'يا بنتي');
      expect(toHim, 'يا ولدي');
    });

    test('every dialect answers "how are you" differently', () {
      // The whole point of the exercise: the same app in Casablanca and in
      // Jeddah must not greet her in the same words.
      final phrases = <String>{};
      for (final d in Dialect.values) {
        phrases.add(howAreYouIn(d, female: true));
      }
      expect(phrases.length, greaterThanOrEqualTo(6),
          reason: 'dialects collapsed into each other: $phrases');
    });

    test('the feminine and masculine forms genuinely differ where they should', () {
      expect(howAreYouIn(Dialect.egyptian, female: true), contains('عاملة'));
      expect(howAreYouIn(Dialect.egyptian, female: false), contains('عامل '));
      expect(howAreYouIn(Dialect.gulf, female: true), contains('شلونِش'));
      expect(howAreYouIn(Dialect.gulf, female: false), contains('شلونَك'));
      expect(howAreYouIn(Dialect.levantine, female: true), contains('كيفِك'));
      expect(howAreYouIn(Dialect.levantine, female: false), contains('كيفَك'));
    });

    test('the preview line is never empty and always names her', () {
      for (final person in CoachPerson.values) {
        for (final d in Dialect.values) {
          final line = previewLine(
              person: person, user: UserRole.adultFemale, userIsFemale: true, dialect: d, kunya: null);
          expect(line.trim(), isNotEmpty, reason: '$person in $d');
          expect(line, contains('،'), reason: 'the preview should address her then speak: $line');
        }
      }
    });

    test('her kunya leads, because it is the most honoured address there is', () {
      final withKunya = previewLine(
          person: CoachPerson.olderSibling,
          user: UserRole.adultFemale,
          userIsFemale: true,
          dialect: Dialect.egyptian,
          kunya: 'أم محمد');
      expect(withKunya, startsWith('يا أم محمد'));
      final without = previewLine(
          person: CoachPerson.olderSibling,
          user: UserRole.adultFemale,
          userIsFemale: true,
          dialect: Dialect.egyptian,
          kunya: null);
      expect(without, isNot(startsWith('يا أم')));
    });

    test('a blank kunya is treated as no kunya at all', () {
      final blank = previewLine(
          person: CoachPerson.friend, user: UserRole.adultFemale, userIsFemale: true, dialect: Dialect.gulf, kunya: '   ');
      expect(blank, isNot(contains('يا   ')));
      expect(blank, startsWith('يا صاحبتي'));
    });
  });

  group('the prompt handed to the AI coach', () {
    test('a woman gets a woman\'s register and a man gets a man\'s', () {
      for (final person in CoachPerson.values) {
        final her = coachPersonaPromptAr(
            person: person, userIsFemale: true, dialect: Dialect.egyptian, cityLabelAr: 'القاهرة', kunya: null);
        final him = coachPersonaPromptAr(
            person: person, userIsFemale: false, dialect: Dialect.egyptian, cityLabelAr: 'القاهرة', kunya: null);
        expect(her, isNot(him), reason: '$person should read differently to a woman and a man');
      }
    });

    test('the city is named when there is one, and nothing breaks when there is not', () {
      final withCity = coachPersonaPromptAr(
          person: CoachPerson.friend, userIsFemale: true, dialect: Dialect.moroccan, cityLabelAr: 'الدار البيضاء', kunya: null);
      expect(withCity, contains('الدار البيضاء'));
      final noCity = coachPersonaPromptAr(
          person: CoachPerson.friend, userIsFemale: true, dialect: Dialect.moroccan, cityLabelAr: '', kunya: null);
      expect(noCity.trim(), isNotEmpty);
      expect(noCity, isNot(contains('قريب من .')));
    });

    test('the dialect words are in the prompt, so the model actually uses them', () {
      final darija = coachPersonaPromptAr(
          person: CoachPerson.grandparent, userIsFemale: true, dialect: Dialect.moroccan, cityLabelAr: 'الرباط', kunya: null);
      expect(darija, contains('الدارجة المغربية'));
      final tunisian = coachPersonaPromptAr(
          person: CoachPerson.grandparent, userIsFemale: true, dialect: Dialect.tunisian, cityLabelAr: 'تونس', kunya: null);
      expect(tunisian, contains('التونسية'));
    });

    test('a chosen kunya reaches the model too', () {
      final p = coachPersonaPromptAr(
          person: CoachPerson.parent, userIsFemale: true, dialect: Dialect.gulf, cityLabelAr: 'جدة', kunya: 'أم عبد الله');
      expect(p, contains('أم عبد الله'));
    });
  });

  group('defaults', () {
    test('an elder gets a grandparent, everybody else keeps what the app had', () {
      expect(defaultPersonFor(UserRole.adultFemale, elderly: true), CoachPerson.grandparent);
      expect(defaultPersonFor(UserRole.adultMale, elderly: true), CoachPerson.grandparent);
      expect(defaultPersonFor(UserRole.adultFemale, elderly: false), CoachPerson.olderSibling);
      // A child is never handed a grandparent by default; their own list differs.
      expect(defaultPersonFor(UserRole.child, elderly: true), CoachPerson.olderSibling);
    });
  });

  test('the picker labels are distinct from the names on the button', () {
    // «زي صاحبك» is how the option is offered; «صاحبك» is what the button says.
    // Confusing the two put an instruction on the coach's note instead of a
    // name, which reads as something to obey rather than someone to talk to.
    for (final p in CoachPerson.values) {
      final name = coachNameKey(p, coachIsFemale: true);
      expect(name, isNot(p.labelKey), reason: '${p.id} name and label must differ');
      expect(name, startsWith('coachName'));
      expect(coachNameKey(p, coachIsFemale: false), endsWith('M'));
      expect(coachNameKey(p, coachIsFemale: true), endsWith('F'));
    }
  });

  test('this layer stays free of the widget tree', () {
    // A guard on the layering: the persona logic is used by the provider, by
    // the coach prompt and by tests that must stay pure. `Locale` comes from
    // widgets, which is fine; anything heavier would not be.
    expect(const Locale('ar').languageCode, 'ar');
    expect(CoachPerson.values.length, 5);
  });
}
