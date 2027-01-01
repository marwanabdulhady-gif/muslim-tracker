import '../data/cities.dart';

/// Whose room it is: the window and what it looks out on, the rug, the seat
/// and the colours. Everything keeps its place in it.
///
/// The old houses of the atlas all have a look here, so the coach's room can
/// be dressed in any of the fifteen countries: Egypt's coloured-glass fan
/// over turned-wood lattice, minarets and the Nile outside; the Hijaz's green
/// wooden roshan with its crown, white houses outside, under the mountains
/// or, in Jeddah, by the sea; Najd's mud walls; Damascus' ablaq; Sana'a's
/// qamariyat; the machiya's paper shoji; and the rest.
enum RoomLook {
  korrasti,
  egypt,
  hijaz,
  jeddah,
  sa,
  sy,
  ma,
  iq,
  ye,
  ps,
  sd,
  tn,
  jp,
  kr,
  tr,
  it,
  ind,
  mx;

  static const _egypt = {'cairo', 'giza', 'alexandria', 'benha', 'mansoura', 'assiut'};
  static const _saudi = {'riyadh', 'dammam', 'dubai', 'abudhabi', 'kuwait', 'doha', 'manama', 'muscat'};
  static const _morocco = {'casablanca', 'rabat', 'marrakech', 'algiers', 'oran'};
  static const _tunisia = {'tunis', 'sfax'};
  static const _hijaz = {'makkah', 'madinah', 'taif'};

  /// The wooden bay is the window.
  bool get roshan => this == hijaz || this == jeddah;

  /// A hot old town that catches its wind in walls, not in glass.
  bool get clay => this == egypt || this == iq || this == sd || this == ye || this == sa;

  /// The look that goes with [city]; the journal's own where there is none
  /// yet. A chosen look ([RoomLookChoice]) always wins over this.
  static RoomLook of(City city) {
    if (_egypt.contains(city.id)) return egypt;
    if (city.id == 'jeddah') return jeddah;
    if (_hijaz.contains(city.id)) return hijaz;
    if (_saudi.contains(city.id)) return sa;
    if (_morocco.contains(city.id)) return ma;
    if (_tunisia.contains(city.id)) return tn;
    if (!city.isCustom) return korrasti;
    final (lat, lng) = (city.lat, city.lng);
    if (lat > 22 && lat < 31.7 && lng > 24.7 && lng < 34.3) return egypt;
    if (lat > 21.2 && lat < 22 && lng > 38.9 && lng < 39.4) return jeddah;
    if (lat > 20 && lat < 26 && lng > 37 && lng < 41) return hijaz;
    if (lat > 24.5 && lat < 30 && lng > 46 && lng < 56.5) return sa; // the Gulf
    if (lat > 27.5 && lat < 36.2 && lng > -13.4 && lng < -0.9) return ma; // Morocco
    if (lat > 30.2 && lat < 37.8 && lng > 7.4 && lng < 12.1) return tn; // Tunisia
    if (lat > 9 && lat < 22.2 && lng > 21.5 && lng < 38.6) return sd; // Sudan
    if (lat > 12.4 && lat < 18.8 && lng > 42.4 && lng < 54.1) return ye; // Yemen
    if (lat > 29 && lat < 37.6 && lng > 38.5 && lng < 48.6) return iq; // Iraq
    if (lat > 31.2 && lat < 33.4 && lng > 34.1 && lng < 36.1) return ps; // Palestine
    if (lat > 31.5 && lat < 37.3 && lng > 34.2 && lng < 42.4) return sy; // the Levant
    if (lat > 35.7 && lat < 42.2 && lng > 25.5 && lng < 45) return tr; // Turkey
    return korrasti;
  }
}
