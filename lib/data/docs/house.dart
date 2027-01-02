import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// What the house remembers of itself, in a document of its own so that an
/// older version of the app, which doesn't know it, leaves it alone.
class House {
  final int grown; // how far the library has grown: it never gets smaller
  final String mosque; // the mosque the circles were last in
  final int? khatmas; // finished by the family, as last seen on the wall
  final bool seen; // the family may see you in the sitting room; off until you say so
  final bool walked; // the whole house has been looked at once
  const House({this.grown = 0, this.mosque = '', this.khatmas, this.seen = false, this.walked = false});

  House copyWith({int? grown, String? mosque, int? khatmas, bool? seen, bool? walked}) => House(grown: grown ?? this.grown, mosque: mosque ?? this.mosque, khatmas: khatmas ?? this.khatmas, seen: seen ?? this.seen, walked: walked ?? this.walked);
}

class HouseNotifier extends SyncedDocNotifier<House> {
  HouseNotifier() : super('house', const House());

  @override
  House decode(Map<String, dynamic> j) => House(grown: ((j['grown'] as num?)?.toInt() ?? 0).clamp(0, 2), mosque: '${j['mosque'] ?? ''}', khatmas: (j['khatmas'] as num?)?.toInt(), seen: j['seen'] == true, walked: j['walked'] == true);

  @override
  Map<String, dynamic> encode(House h) => {'grown': h.grown, 'mosque': h.mosque, if (h.khatmas != null) 'khatmas': h.khatmas, 'seen': h.seen, 'walked': h.walked};

  void grow(int to) => to > state.grown ? save(state.copyWith(grown: to)) : null;
  void sitIn(String mosque) => mosque != state.mosque ? save(state.copyWith(mosque: mosque)) : null;
  void walk() => state.walked ? null : save(state.copyWith(walked: true));
  void beSeen(bool on) => save(state.copyWith(seen: on));
  void sawKhatmas(int n) => n != state.khatmas ? save(state.copyWith(khatmas: n)) : null;
}

final houseProvider = StateNotifierProvider<HouseNotifier, House>((ref) {
  ref.watch(authUserIdProvider);
  return HouseNotifier();
});
