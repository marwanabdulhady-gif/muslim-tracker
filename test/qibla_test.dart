import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/qibla.dart';

/// Known qibla bearings (great-circle initial bearing from true north),
/// as published by standard qibla calculators.
void main() {
  test('bearings match published values for the app cities', () {
    expect(Qibla.bearingDegrees(30.0444, 31.2357), closeTo(136.1, 0.5)); // Cairo
    expect(Qibla.bearingDegrees(24.7136, 46.6753), closeTo(243.8, 0.5)); // Riyadh
    expect(Qibla.bearingDegrees(21.5433, 39.1728), closeTo(101.1, 0.5)); // Jeddah
    expect(Qibla.bearingDegrees(24.4672, 39.6111), closeTo(176.2, 0.5)); // Madinah
    expect(Qibla.bearingDegrees(51.5074, -0.1278), closeTo(119.0, 0.5)); // London
  });

  test('bearing is always in [0, 360)', () {
    for (final (lat, lng) in [(0.0, 0.0), (-33.9, 18.4), (40.7, -74.0), (21.4225, 39.8262)]) {
      final b = Qibla.bearingDegrees(lat, lng);
      expect(b, inInclusiveRange(0, 360));
    }
  });

  test('distance is sane and zero at the Kaaba', () {
    expect(Qibla.distanceKm(21.4225, 39.8262), closeTo(0, 0.01));
    expect(Qibla.distanceKm(30.0444, 31.2357), closeTo(1287, 15)); // Cairo
    expect(Qibla.distanceKm(24.7136, 46.6753), closeTo(789, 15)); // Riyadh
  });

  test('cardinal keys follow the eight compass points', () {
    expect(Qibla.cardinalKey(0), 'qiblaN');
    expect(Qibla.cardinalKey(136), 'qiblaSE');
    expect(Qibla.cardinalKey(244), 'qiblaSW');
    expect(Qibla.cardinalKey(359), 'qiblaN');
  });
}
