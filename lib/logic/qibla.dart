import 'dart:math' as math;

/// Qibla direction from a latitude/longitude, computed on-device.
///
/// Idea taken from the open-source Islamic companion repos surveyed for
/// this hill-climb (e.g. abdulwahed-s/Huda, MIT; salatukapp, MIT) — every
/// one of them shows the qibla, and this app, which already knows the
/// user's city coordinates for prayer times, did not. The maths here is
/// the standard great-circle initial bearing, written from scratch; no
/// code or assets were copied, and no compass sensor or new dependency
/// is involved: the card shows the bearing from true north and a needle
/// the user aligns with a compass app or a known north.
class Qibla {
  static const kaabaLat = 21.4225;
  static const kaabaLng = 39.8262;

  /// Initial bearing to the Kaaba in degrees clockwise from true north,
  /// in [0, 360).
  static double bearingDegrees(double lat, double lng) {
    final phi1 = _rad(lat);
    final phi2 = _rad(kaabaLat);
    final dLambda = _rad(kaabaLng - lng);
    final y = math.sin(dLambda) * math.cos(phi2);
    final x = math.cos(phi1) * math.sin(phi2) -
        math.sin(phi1) * math.cos(phi2) * math.cos(dLambda);
    return (_deg(math.atan2(y, x)) + 360) % 360;
  }

  /// Great-circle distance to the Kaaba in kilometres (haversine).
  static double distanceKm(double lat, double lng) {
    const earthKm = 6371.0;
    final dPhi = _rad(kaabaLat - lat);
    final dLambda = _rad(kaabaLng - lng);
    final a = math.sin(dPhi / 2) * math.sin(dPhi / 2) +
        math.cos(_rad(lat)) *
            math.cos(_rad(kaabaLat)) *
            math.sin(dLambda / 2) *
            math.sin(dLambda / 2);
    return earthKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
  }

  /// Eight-point compass key for a bearing, for the l10n table.
  static String cardinalKey(double bearing) {
    const keys = [
      'qiblaN', 'qiblaNE', 'qiblaE', 'qiblaSE',
      'qiblaS', 'qiblaSW', 'qiblaW', 'qiblaNW',
    ];
    return keys[(((bearing % 360) + 22.5) ~/ 45) % 8];
  }

  static double _rad(double deg) => deg * math.pi / 180;
  static double _deg(double rad) => rad * 180 / math.pi;
}
