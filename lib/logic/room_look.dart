import '../data/cities.dart';

/// Whose room it is: the window and what it looks out on, the rug, the seat
/// and the colours. Everything keeps its place in it.
///
/// Egypt: a coloured-glass fan over turned-wood lattice, minarets and the Nile
/// outside, appliqué on the cushions. The Hijaz: a green wooden roshan with its
/// crown, white houses outside, under the mountains or, in
/// Jeddah, by the sea.
enum RoomLook {
  korrasti,
  egypt,
  hijaz,
  jeddah,

  /// The country house of Egypt: mud walls, blue shutters, fields outside.
  reef;

  static const _egypt = {'cairo', 'giza', 'alexandria', 'benha', 'mansoura', 'assiut'}, _hijaz = {'makkah', 'madinah', 'taif'};

  /// The wooden bay is the window.
  bool get roshan => this == hijaz || this == jeddah;

  /// The look that goes with [city]; the journal's own where there is none yet.
  static RoomLook of(City city) {
    if (_egypt.contains(city.id)) return egypt;
    if (city.id == 'jeddah') return jeddah;
    if (_hijaz.contains(city.id)) return hijaz;
    if (!city.isCustom) return korrasti;
    final (lat, lng) = (city.lat, city.lng);
    if (lat > 22 && lat < 31.7 && lng > 24.7 && lng < 34.3) return egypt;
    if (lat > 21.2 && lat < 22 && lng > 38.9 && lng < 39.4) return jeddah;
    if (lat > 20 && lat < 26 && lng > 37 && lng < 41) return hijaz;
    return korrasti;
  }
}
