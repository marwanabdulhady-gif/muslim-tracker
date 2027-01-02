import 'dart:ui';

import '../data/docs/relatives.dart';
import 'coach_look.dart';

/// One calm colour each, so a person is known before their name is read.
const peopleInks = [
  Color(0xFFC8574B),
  Color(0xFF3E7CB1),
  Color(0xFF4F8A5B),
  Color(0xFFD08A1D),
  Color(0xFF8A63B5),
  Color(0xFF2F8F8B),
  Color(0xFFC25C8A),
  Color(0xFF7A6A52),
];

/// The colour chosen for [person], or the next one in line.
Color inkOf(RelativesDoc doc, Relative person) {
  if (person.ink >= 0) return peopleInks[person.ink % peopleInks.length];
  final i = doc.people.indexWhere((p) => p.id == person.id);
  return peopleInks[(i < 0 ? doc.people.length : i) % peopleInks.length];
}

/// Relations that don't say whether it's a man or a woman.
const eitherRelations = {'spouse', 'child', 'cousin', 'brotherChild', 'sisterChild', 'grandchild', 'otherRelative'};

bool isHer(Relative r) => eitherRelations.contains(r.relation)
    ? r.her
    : const {'mother', 'grandmother', 'sister', 'maternalAunt', 'paternalAunt'}.contains(r.relation);

/// How [r] is drawn: as the user dressed them, or the way that fits who they
/// are, with other clothes for each relation.
CoachLook lookOf(Relative r) {
  if (r.look.isNotEmpty) return CoachLook.decode(r.look);
  return switch (r.relation) {
    'mother' => const CoachLook(age: CoachAge.grown),
    'father' => const CoachLook(person: 1, age: CoachAge.grown, head: 5, clothes: 1, beard: CoachBeard.light),
    'grandmother' => const CoachLook(age: CoachAge.elder, head: 1, glasses: true, height: -1),
    'grandfather' => const CoachLook(age: CoachAge.elder, beard: CoachBeard.long, glasses: true),
    'sister' => const CoachLook(person: 4),
    'brother' => const CoachLook(person: 2, head: 5, beard: CoachBeard.light),
    'maternalAunt' => const CoachLook(person: 2, age: CoachAge.grown),
    'paternalAunt' => const CoachLook(person: 3, age: CoachAge.grown, build: 1),
    'maternalUncle' => const CoachLook(person: 0, age: CoachAge.grown),
    'paternalUncle' => const CoachLook(person: 1, age: CoachAge.grown, build: 1),
    'spouse' => const CoachLook(person: 1, age: CoachAge.grown, head: 5, beard: CoachBeard.light),
    'child' || 'brotherChild' || 'sisterChild' || 'grandchild' => const CoachLook(age: CoachAge.kid, head: -1),
    'cousin' => const CoachLook(person: 3, beard: CoachBeard.none),
    _ => const CoachLook(person: 4, beard: CoachBeard.light),
  };
}
