import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/gamification_stats.dart';

/// Golden migration tests (release roadmap P0): payloads written by older
/// app versions must still load, with newer fields defaulting instead of
/// crashing or wiping the day.
void main() {
  group('DailyEntry golden payloads', () {
    test('v1 payload (pre salawat/reflection/family fields) loads', () {
      const v1 = '''
      {"id":"2025-01-05","quranRead":true,"quranPages":3,
       "prayerStatus":{"fajr":{"sunnahBefore":true,"fard":true,
       "sunnahAfter":false,"onTime":true}},
       "azkar":{"morning":true,"evening":false},
       "knowledgeTask":"hadith","knowledgeCompleted":true,
       "fitnessDuration":20,"selfCareProgress":2,"mainTask":"study",
       "mainTaskCompleted":false,"silatRahim":true,
       "roleSpecificTasks":{},"waterIntake":4}
      ''';
      final e = DailyEntry.fromJson(jsonDecode(v1) as Map<String, dynamic>);
      expect(e.id, '2025-01-05');
      expect(e.quranPages, 3);
      expect(e.prayerStatus['fajr']!.fard, isTrue);
      expect(e.salawatCount, 0);
      expect(e.reflection, '');
      expect(e.childMood, 'happy');
      expect(e.quranJuz, 0);
    });

    test('empty payload defaults everything, keeps seven prayer slots', () {
      final e = DailyEntry.fromJson({});
      expect(e.prayerStatus.length, 7);
      expect(e.azkar, {'morning': false, 'evening': false});
    });

    test('round-trip is lossless', () {
      final e = DailyEntry(id: '2026-12-25', quranPages: 5, salawatCount: 33,
          reflection: 'الحمد لله', waterIntake: 6);
      e.prayerStatus['isha']!.fard = true;
      final back = DailyEntry.fromJson(
          jsonDecode(jsonEncode(e.toJson())) as Map<String, dynamic>);
      expect(back.toJson(), e.toJson());
    });
  });

  group('GamificationStats golden payloads', () {
    test('level math boundaries', () {
      expect(GamificationStats(totalXP: 0).level, 1);
      expect(GamificationStats(totalXP: 199).level, 1);
      expect(GamificationStats(totalXP: 200).level, 2);
      expect(GamificationStats(totalXP: 250).levelProgress, 0.25);
      expect(GamificationStats(totalXP: 250).xpForNextLevel, 150);
    });

    test('consistency is a soft lower bound, clamped', () {
      expect(GamificationStats(currentStreak: 15).consistency(), 0.5);
      expect(GamificationStats(currentStreak: 90).consistency(), 1.0);
      expect(GamificationStats(currentStreak: 5).consistency(window: 0), 0);
    });
  });
}
