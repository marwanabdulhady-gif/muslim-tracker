/// How the user dressed their coach. Indexes into the drawing's own lists,
/// kept as a short string.
class CoachLook {
  final int clothes; // colour of the thobe or the dress
  final int head; // what is on the head: see [heads]
  final int headColor;
  final bool glasses;
  final bool beard; // men only

  const CoachLook({this.clothes = 0, this.head = 0, this.headColor = 0, this.glasses = false, this.beard = true});

  static const colours = 8;

  /// Man: kufi, ghutra, bare head. Woman: hijab, long khimar, hijab with a band.
  static const heads = 3;

  CoachLook copyWith({int? clothes, int? head, int? headColor, bool? glasses, bool? beard}) => CoachLook(
        clothes: clothes ?? this.clothes,
        head: head ?? this.head,
        headColor: headColor ?? this.headColor,
        glasses: glasses ?? this.glasses,
        beard: beard ?? this.beard,
      );

  String encode() => '$clothes,$head,$headColor,${glasses ? 1 : 0},${beard ? 1 : 0}';

  static CoachLook decode(String saved) {
    final n = saved.split(',').map(int.tryParse).toList();
    if (n.length != 5 || n.contains(null)) return const CoachLook();
    return CoachLook(
      clothes: n[0]!.clamp(0, colours - 1),
      head: n[1]!.clamp(0, heads - 1),
      headColor: n[2]!.clamp(0, colours - 1),
      glasses: n[3] == 1,
      beard: n[4] == 1,
    );
  }

  @override
  bool operator ==(Object other) => other is CoachLook && other.encode() == encode();

  @override
  int get hashCode => encode().hashCode;
}
