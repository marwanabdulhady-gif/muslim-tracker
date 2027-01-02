import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/docs/kid_room.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/logic/family_tree.dart';

Relative _r(String id, String relation, {bool her = false, String side = '', String of = ''}) => Relative(id: id, name: id, relation: relation, her: her, side: side, of: of);

void main() {
  final people = [
    _r('abu', 'father'),
    _r('omm', 'mother'),
    _r('gedo', 'grandfather', side: 'father'),
    _r('teta', 'grandmother', side: 'mother'),
    _r('tarek', 'brother'),
    _r('hala', 'sister'),
    _r('amm', 'paternalUncle'),
    _r('amma', 'paternalAunt'),
    _r('khal', 'maternalUncle'),
    _r('khala', 'maternalAunt'),
    _r('sara', 'spouse', her: true),
    _r('layla', 'child', her: true),
    _r('ziad', 'child'),
    _r('malika', 'brotherChild', her: true),
    _r('karim', 'sisterChild'),
    _r('c1', 'cousin', side: 'paternalUncle'),
    _r('c2', 'cousin', side: 'paternalAunt', her: true),
    _r('c3', 'cousin', side: 'maternalUncle'),
    _r('c4', 'cousin', side: 'maternalAunt', her: true),
  ];
  FamilyTree father() => FamilyTree(people, her: false);
  Map<String, String?> words(FamilyTree t, String from, List<String> to) => {for (final x in to) x: t.tie(from, x)?.ar};

  test('from the one whose people they are', () {
    expect(words(father(), 'me', [for (final p in people) p.id]), {
      'abu': 'بابا', 'omm': 'ماما', 'gedo': 'جدو', 'teta': 'تيتة', 'tarek': 'أخويا', 'hala': 'أختي', //
      'amm': 'عمي', 'amma': 'عمتي', 'khal': 'خالي', 'khala': 'خالتي', 'sara': 'مراتي', 'layla': 'بنتي', 'ziad': 'ابني', //
      'malika': 'بنت أخويا', 'karim': 'ابن أختي', 'c1': 'ابن عمي', 'c2': 'بنت عمتي', 'c3': 'ابن خالي', 'c4': 'بنت خالتي',
    });
  });

  test('from his child: his sister\'s are of my aunt, his brother\'s of my uncle', () {
    expect(words(father(), 'layla', ['me', 'sara', 'ziad', 'abu', 'omm', 'tarek', 'hala', 'malika', 'karim', 'gedo', 'amm', 'khala', 'c2']), {
      'me': 'بابا', 'sara': 'ماما', 'ziad': 'أخويا', 'abu': 'جدو', 'omm': 'تيتة', 'tarek': 'عمي', 'hala': 'عمتي', //
      'malika': 'بنت عمي', 'karim': 'ابن عمتي', 'gedo': 'جدو بابا', 'amm': 'عم بابا', 'khala': 'خالة بابا', 'c2': 'بنت عمة بابا',
    });
  });

  test('from her child: the same people are on the mother\'s side', () {
    final t = FamilyTree([for (final p in people) if (p.id != 'sara') p], her: true);
    expect(words(t, 'layla', ['me', 'tarek', 'hala', 'malika', 'karim']), {'me': 'ماما', 'tarek': 'خالي', 'hala': 'خالتي', 'malika': 'بنت خالي', 'karim': 'ابن خالتي'});
    expect(t.tie('layla', 'v:spouse')!.ar, 'بابا');
  });

  test('one boy, called by each as theirs', () {
    final t = father();
    expect([for (final v in ['layla', 'me', 'omm', 'hala', 'tarek', 'malika', 'sara']) t.tie(v, 'karim')?.ar], ['ابن عمتي', 'ابن أختي', 'حفيدي', 'ابني', 'ابن أختي', 'ابن عمتي', null]);
    expect(t.tie('karim', 'layla')!.ar, 'بنت خالي');
    expect(t.tie('sara', 'hala')!.ar, 'أخت جوزي');
    expect(t.tie('sara', 'omm')!.ar, 'حماتي');
    expect(t.tie('hala', 'sara')!.ar, 'مرات أخويا');
    expect(t.tie('karim', 'sara')!.ar, 'مرات خالي');
  });

  test('a cousin saved before keeps their place, and is asked about once', () {
    final saved = RelativesDoc.fromJson({
      'people': [
        {'id': 'k', 'name': 'كريم', 'relation': 'cousin', 'passedAway': false},
        {'id': 'g', 'name': 'جدو', 'relation': 'grandfather', 'passedAway': true},
      ],
      'done': {'2027-01-01': {'k': 'call'}},
    });
    expect(saved.toJson()['people'], [
      {'id': 'k', 'name': 'كريم', 'relation': 'cousin', 'passedAway': false},
      {'id': 'g', 'name': 'جدو', 'relation': 'grandfather', 'passedAway': true},
    ], reason: 'nothing is rewritten until someone says');
    final t = FamilyTree(saved.people, her: false);
    expect([for (final p in t.loose) p.id], ['k', 'g']);
    expect(t.asks!.id, 'k');
    expect(t.tie('me', 'k'), isNull);
    final told = FamilyTree([saved.people[0].copyWith(side: 'paternalAunt'), saved.people[1].copyWith(side: 'mother')], her: false);
    expect(told.loose, isEmpty);
    expect(told.tie('me', 'k')!.ar, 'ابن عمتي');
    expect(told.tie('me', 'g')!.ar, 'جدو');
    expect(saved.lastContact('k'), '2027-01-01');
  });

  test('two aunts: a cousin stands under their own, and a new relation forgets the old place', () {
    final t = FamilyTree([_r('a', 'paternalAunt'), _r('b', 'paternalAunt'), _r('k', 'cousin', side: 'paternalAunt', of: 'b')], her: false);
    expect(t['k']!.mother, 'b');
    expect([for (final c in t.childrenOf('b')) c.id], ['k']);
    final moved = _r('k', 'cousin', side: 'paternalAunt', of: 'b').copyWith(relation: 'brother');
    expect((moved.side, moved.of), ('', ''));
  });

  test('the child of the house is the one picked, or one of their own', () {
    final girl = FamilyTree(people, her: false, kidRoom: const KidRoomDoc(girl: true));
    expect(FamilyTree.kidOf(girl, const KidRoomDoc(girl: true)), FamilyTree.kid);
    expect(girl.tie('kid', 'layla')!.ar, 'أختي');
    const picked = KidRoomDoc(girl: true, who: 'layla');
    final t = FamilyTree(people, her: false, kidRoom: picked);
    expect(FamilyTree.kidOf(t, picked), 'layla');
    expect(t.all.containsKey('kid'), isFalse);
  });

  test('everyone said about has a place or is waiting for one, and nobody is lost', () {
    final odd = [...people, _r('m2', 'mother'), _r('x', 'otherRelative'), _r('gc', 'grandchild', her: true), _r('g3', 'grandfather', side: 'father')];
    final t = FamilyTree(odd, her: false);
    for (final p in odd) {
      expect(t.loose.contains(p) || t.tie('me', p.id) != null, isTrue, reason: p.id);
    }
    expect(t.tie('me', 'gc')!.ar, 'حفيدتي');
    expect([for (final p in t.loose) p.id], ['m2', 'x', 'g3']);
  });

  test('every word has its English', () {
    final t = father();
    for (final a in t.all.keys) {
      for (final b in t.all.keys) {
        final s = t.tie(a, b);
        if (s != null) expect(s.en, isNot(matches('[\u0600-\u06FF]')));
      }
    }
  });
}
