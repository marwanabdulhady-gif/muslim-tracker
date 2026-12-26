import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/prayer_anchors.dart';

void main() {
  test('every obligatory prayer offers two optional routines', () {
    expect(prayerAnchorSpecs, hasLength(5));
    expect(prayerAnchorSpecs.map((spec) => spec.prayerKey).toSet(), <String>{
      'fajr', 'dhuhr', 'asr', 'maghrib', 'isha',
    });
    for (final spec in prayerAnchorSpecs) {
      expect(spec.routines, hasLength(2));
      expect(spec.routines.map((routine) => routine.id).toSet(), hasLength(2));
      expect(prayerRoutineFor(spec.prayerKey, null)!.id, spec.defaultRoutineId);
    }
  });

  test('unknown prayers and routine ids never invent an anchor', () {
    expect(prayerAnchorSpec('invented'), isNull);
    expect(prayerRoutineFor('invented', 'quran'), isNull);
    expect(prayerRoutineFor('fajr', 'invented')!.id, 'intention');
    expect(prayerRoutineFor('fajr', 'quran')!.id, 'quran');
  });
}
