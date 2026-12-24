import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/tone_profile.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/widgets/ui/garden_plot.dart';

void main() {
  group('ToneProfile (دليل النبرة الحوارية)', () {
    test('child maps to teen band, short messages, high humor', () {
      final t = ToneProfile.fromRole(UserRole.child);
      expect(t.age, AgeGroup.teen);
      expect(t.maxLines, 1);
      expect(t.humorShare, greaterThan(0.3));
      expect(t.isFemale, isFalse);
    });

    test('adult male: moderate humor, firm warnings allowed', () {
      final t = ToneProfile.fromRole(UserRole.adultMale);
      expect(t.age, AgeGroup.adult);
      expect(t.maxLines, 2);
      expect(t.allowFirmWarning, isTrue);
      expect(t.humorShare, lessThan(0.2));
    });

    test('adult female: rukhsah reframes worship, no scare during rest', () {
      final t = ToneProfile.fromRole(UserRole.adultFemale, rukhsahActive: true);
      expect(t.isFemale, isTrue);
      expect(t.reframesWorshipDuringRukhsah, isTrue);
      expect(t.allows(ToneKind.wakingWarning), isFalse);
      expect(t.allows(ToneKind.warmth), isTrue);
    });

    test('mature: no humor, warnings softened, longer messages', () {
      const t = ToneProfile(age: AgeGroup.mature, isFemale: false);
      expect(t.maxLines, 3);
      expect(t.humorShare, lessThan(0.1));
      expect(t.allows(ToneKind.gentleHumor), isFalse);
      expect(t.allows(ToneKind.wakingWarning), isFalse); // allowFirmWarning false
    });

    test('tone rotation stays inside preferred list', () {
      final t = ToneProfile.fromRole(UserRole.adultMale);
      final prefs = t.preferredTones;
      for (var i = 0; i < 10; i++) {
        final day = DateTime(2026, 1, 1 + i * 17);
        expect(prefs.contains(t.toneForDay(day)), isTrue);
      }
    });
  });

  group('GardenPlot buildGarden', () {
    test('full/light/empty/future classification', () {
      final today = DateTime(2026, 12, 24);
      final progress = <DateTime, double>{
        DateTime(2026, 12, 24): 0.9, // full
        DateTime(2026, 12, 23): 0.3, // light
        DateTime(2026, 12, 22): 0.0, // empty
        DateTime(2026, 12, 20): 0.7, // full
      };
      final plots = buildGarden(today: today, progressByDay: progress, days: 7);
      expect(plots.length, 7);
      expect(plots[6].state, GardenPlotState.full); // today
      expect(plots[5].state, GardenPlotState.light);
      expect(plots[4].state, GardenPlotState.empty);
      expect(plots[2].state, GardenPlotState.full); // 12-20
      // The 28-day window always ends today — no future plots by design.
      expect(plots.any((p) => p.state == GardenPlotState.future), isFalse);
      // Future state is reserved for calendar grids that extend past today.
      final edge = buildGarden(today: today, progressByDay: progress, days: 3);
      expect(edge.length, 3);
      expect(edge.last.day, today);
    });

    test('missing days are empty, never "dead"', () {
      final today = DateTime(2026, 12, 24);
      final plots = buildGarden(today: today, progressByDay: const <DateTime, double>{}, days: 14);
      expect(plots.every((p) => p.state == GardenPlotState.empty || p.state == GardenPlotState.future), isTrue);
      expect(plots.any((p) => p.state == GardenPlotState.future), isFalse); // all past/today
    });
  });
}
