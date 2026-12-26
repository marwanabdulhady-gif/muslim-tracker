import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/deed_metaphor.dart';

void main() {
  group('DeedMetaphor texts', () {
    test('catalog has seed through palm and unique ids', () {
      final ids = deedMetaphors.map((m) => m.id).toSet();
      expect(ids.length, deedMetaphors.length);
      final stages = deedMetaphors.map((m) => m.stage).toSet();
      expect(stages, containsAll(GrowthStage.values));
    });

    test('every metaphor has non-empty AR/EN and a source line', () {
      for (final m in deedMetaphors) {
        expect(m.ar, isNotEmpty, reason: m.id);
        expect(m.en, isNotEmpty, reason: m.id);
        expect(m.sourceAr, isNotEmpty, reason: m.id);
        expect(m.sourceEn, isNotEmpty, reason: m.id);
      }
    });

    test('famous lines are present (Baqara 261 + fasilah + sunbulah)', () {
      expect(deedMetaphors.any((m) => m.sourceAr.contains('٢٦١')), isTrue);
      expect(deedMetaphors.any((m) => m.id == 'fasilah' && m.ar.contains('فسيلة')), isTrue);
      expect(deedMetaphors.any((m) => m.id == 'sunbulah' && m.ar.contains('السنبلة')), isTrue);
    });

    test('metaphorById finds and misses correctly', () {
      expect(metaphorById('fasilah'), isNotNull);
      expect(metaphorById('nope'), isNull);
    });
  });

  group('Growth stages from levels', () {
    test('slow plant: seed → shoot → sprout → ear → palm', () {
      expect(stageForLevel(1), GrowthStage.seed);
      expect(stageForLevel(2), GrowthStage.shoot);
      expect(stageForLevel(4), GrowthStage.sprout);
      expect(stageForLevel(7), GrowthStage.ear);
      expect(stageForLevel(20), GrowthStage.palm);
      expect(stageForLevel(99), GrowthStage.palm);
    });

    test('captions exist in both languages for every stage', () {
      for (final s in GrowthStage.values) {
        expect(stageCaption(s, 'ar'), isNotEmpty);
        expect(stageCaption(s, 'en'), isNotEmpty);
      }
    });

    test('empty day caption never shames', () {
      expect(emptyDayCaption('ar'), contains('مش يوم ضايع'));
      expect(emptyDayCaption('en'), isNotEmpty);
      expect(emptyDayCaption('ar').toLowerCase(), isNot(contains('فاشل')));
    });

    test('deed toast scales with count without promising scores', () {
      final t0 = deedToast(lang: 'ar', deeds: 0);
      final t7 = deedToast(lang: 'ar', deeds: 7);
      final t700 = deedToast(lang: 'ar', deeds: 700);
      expect(t7, contains('سبع سنابل'));
      expect(t700, contains('٢٦١'));
      expect(t0, isNotEmpty);
      // No numeric XP promises in the toast.
      expect(t700.toLowerCase(), isNot(contains('xp')));
    });

    test('stage badges are prefixed and progress stays in 0..1', () {
      expect(stageBadgeId(GrowthStage.palm), 'stage_palm');
      expect(isStageBadge('stage_ear'), isTrue);
      expect(isStageBadge('level_3'), isFalse);
      for (var l = 1; l <= 30; l++) {
        final p = stageProgress(l, 0.5);
        expect(p, greaterThanOrEqualTo(0.0));
        expect(p, lessThanOrEqualTo(1.0));
      }
      expect(stageProgress(1, 0.0), 0.0);
      expect(stageProgress(20, 1.0), 1.0);
    });
  });
}
