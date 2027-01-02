enum CoachAge { kid, young, grown, elder }

enum CoachBeard { none, light, full, long }

/// How the user's coach looks: a person in clothes from home, five for a man
/// and five for a woman, and what the user changed about them. Kept as a short
/// string.
class CoachLook {
  final int person; // 0 to 15: clothes, headwear and skin that go together
  final int head; // headwear; -1 keeps the person's own, [plaits] is a girl's own hair
  final int headColor; // -1 keeps its own
  final int clothes; // colour; -1 keeps its own
  final int skin; // -1 keeps their own
  final int hair; // colour of hair and beard; -1 goes with the age
  final int height, build; // -1, 0 or 1: short to tall, slim to full
  final CoachAge age;
  final CoachBeard beard; // grown men only
  final bool glasses;

  const CoachLook({
    this.person = 1,
    this.head = -1,
    this.headColor = -1,
    this.clothes = -1,
    this.skin = -1,
    this.hair = -1,
    this.height = 0,
    this.build = 0,
    this.age = CoachAge.young,
    this.beard = CoachBeard.full,
    this.glasses = false,
  });

  /// [home] are the first five, the ones drawn on the welcome clothesline.
  static const people = 16, home = 5, heads = 6, herHeads = 2, colours = 8, skins = 6, hairs = 6;

  /// A girl's own hair, in two plaits. Never a default: her family picks it.
  static const plaits = 6;

  CoachLook copyWith({
    int? person,
    int? head,
    int? headColor,
    int? clothes,
    int? skin,
    int? hair,
    int? height,
    int? build,
    CoachAge? age,
    CoachBeard? beard,
    bool? glasses,
  }) =>
      CoachLook(
        person: person ?? this.person,
        head: head ?? this.head,
        headColor: headColor ?? this.headColor,
        clothes: clothes ?? this.clothes,
        skin: skin ?? this.skin,
        hair: hair ?? this.hair,
        height: height ?? this.height,
        build: build ?? this.build,
        age: age ?? this.age,
        beard: beard ?? this.beard,
        glasses: glasses ?? this.glasses,
      );

  String encode() =>
      [person, head, headColor, clothes, skin, hair, height, build, age.index, beard.index, glasses ? 1 : 0].join(',');

  static CoachLook decode(String saved) {
    final n = [for (final s in saved.split(',')) int.tryParse(s)].whereType<int>().toList();
    if (n.length != 11) return const CoachLook();
    return CoachLook(
      person: n[0].clamp(0, people - 1),
      head: n[1] == plaits ? plaits : n[1].clamp(-1, plaits - 1),
      headColor: n[2].clamp(-1, colours - 1),
      clothes: n[3].clamp(-1, colours - 1),
      skin: n[4].clamp(-1, skins - 1),
      hair: n[5].clamp(-1, hairs - 1),
      height: n[6].clamp(-1, 1),
      build: n[7].clamp(-1, 1),
      age: CoachAge.values[n[8].clamp(0, CoachAge.values.length - 1)],
      beard: CoachBeard.values[n[9].clamp(0, CoachBeard.values.length - 1)],
      glasses: n[10] == 1,
    );
  }

  @override
  bool operator ==(Object other) => other is CoachLook && other.encode() == encode();

  @override
  int get hashCode => encode().hashCode;
}
