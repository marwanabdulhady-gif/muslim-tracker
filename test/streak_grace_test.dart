import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/models/gamification_stats.dart';

/// Never Miss Twice (James Clear) + Lally et al. 2010: a single missed day
/// does not disrupt habit formation (median 66 days to automaticity). Two or
/// more consecutive misses reset honestly. Self-compassion after a slip
/// raises motivation to improve (Breines & Chen 2012) — punitive resets feed
/// the what-the-hell effect.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    if (!Hive.isAdapterRegistered(3)) Hive.registerAdapter(GamificationStatsAdapter());
    await Hive.openBox<GamificationStats>('gamification_stats', bytes: Uint8List(0));
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Future<GamificationStats> statsWith({required int streak, required DateTime last}) async {
    final s = GamificationStats(currentStreak: streak, longestStreak: streak, lastActiveDate: last);
    await Hive.box<GamificationStats>('gamification_stats').put('t', s);
    return Hive.box<GamificationStats>('gamification_stats').get('t')!;
  }

  DateTime day(int daysAgo) {
    final now = DateTime.now();
    return now.subtract(Duration(days: daysAgo));
  }

  test('same day: no change, no grace', () async {
    final s = await statsWith(streak: 5, last: DateTime.now());
    expect(s.updateStreak(), isFalse);
    expect(s.currentStreak, 5);
  });

  test('consecutive day: streak increments', () async {
    final s = await statsWith(streak: 5, last: day(1));
    expect(s.updateStreak(), isFalse);
    expect(s.currentStreak, 6);
    expect(s.longestStreak, 6);
  });

  test('exactly one missed day: streak kept, grace note shown', () async {
    final s = await statsWith(streak: 12, last: day(2));
    expect(s.updateStreak(), isTrue); // grace
    expect(s.currentStreak, 12); // kept, not reset to 1
    expect(s.longestStreak, 12);
  });

  test('two or more missed days: honest reset without shame', () async {
    final s = await statsWith(streak: 12, last: day(3));
    expect(s.updateStreak(), isFalse);
    expect(s.currentStreak, 1);

    final s2 = await statsWith(streak: 40, last: day(10));
    expect(s2.updateStreak(), isFalse);
    expect(s2.currentStreak, 1);
    expect(s2.longestStreak, 40); // history preserved
  });

  test('after grace, the next day continues the kept streak', () async {
    final s = await statsWith(streak: 7, last: day(2));
    expect(s.updateStreak(), isTrue);
    expect(s.currentStreak, 7);
    expect(s.lastActiveDate.day, DateTime.now().day); // grace marked today
    // Simulate opening the app the following calendar day:
    // grace set lastActiveDate to "yesterday" from that day's perspective.
    final tomorrowView = GamificationStats(
      currentStreak: s.currentStreak,
      longestStreak: s.longestStreak,
      lastActiveDate: DateTime.now().subtract(const Duration(days: 1)),
    );
    await Hive.box<GamificationStats>('gamification_stats').put('t2', tomorrowView);
    final next = Hive.box<GamificationStats>('gamification_stats').get('t2')!;
    expect(next.updateStreak(), isFalse);
    expect(next.currentStreak, 8); // continues from the kept 7
  });

  test('consistency is a lower-bound density over the window', () async {
    final s = await statsWith(streak: 26, last: day(1));
    expect(s.consistency(window: 30), closeTo(26 / 30, 0.001));
    expect(s.consistency(window: 0), 0);
    final s0 = await statsWith(streak: 0, last: day(1));
    expect(s0.consistency(window: 30), 0);
  });
}
