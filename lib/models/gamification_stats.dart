import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

part 'gamification_stats.g.dart';

@HiveType(typeId: 3)
class GamificationStats extends HiveObject {
  @HiveField(0)
  int totalXP;
  
  @HiveField(1)
  int currentStreak;
  
  @HiveField(2)
  int longestStreak;
  
  @HiveField(3)
  Map<String, bool> badges;
  
  @HiveField(4)
  DateTime lastActiveDate;

  GamificationStats({
    this.totalXP = 0,
    this.currentStreak = 0,
    this.longestStreak = 0,
    Map<String, bool>? badges,
    DateTime? lastActiveDate,
  })  : badges = badges ?? {},
        lastActiveDate = lastActiveDate ?? DateTime.now();

  // Calculate level from XP (200 XP per level)
  int get level => (totalXP / 200).floor() + 1;

  // XP needed for next level
  int get xpForNextLevel => (level * 200) - totalXP;

  // Progress to next level (0.0 to 1.0)
  double get levelProgress {
    final currentLevelXP = (level - 1) * 200;
    final nextLevelXP = level * 200;
    final progress = (totalXP - currentLevelXP) / (nextLevelXP - currentLevelXP);
    return progress.clamp(0.0, 1.0);
  }

  // Add XP
  void addXP(int xp) {
    totalXP += xp;
    save();
  }

  /// Update streak logic — "Never miss twice" (James Clear) with research
  /// backing: a single missed day does not disrupt habit formation
  /// (Lally et al. 2010, median 66 days to automaticity). Two or more
  /// consecutive misses honestly reset. One miss keeps the count and shows
  /// a gentle grace message instead of a red "broken streak" screen —
  /// self-compassion after a slip raises motivation to improve
  /// (Breines & Chen 2012), while punitive resets feed the
  /// what-the-hell effect and app abandonment.
  ///
  /// Returns true when the open is the first after exactly one missed day
  /// (UI may show a soft "the streak is still in your hands" note).
  bool updateStreak() {
    final now = DateTime.now();
    final lastDate = DateTime(lastActiveDate.year, lastActiveDate.month, lastActiveDate.day);
    final today = DateTime(now.year, now.month, now.day);

    final daysDifference = today.difference(lastDate).inDays;

    var afterOneMiss = false;
    if (daysDifference == 0) {
      // Same day - no change
      return false;
    } else if (daysDifference == 1) {
      // Consecutive day - increment streak
      currentStreak++;
      if (currentStreak > longestStreak) {
        longestStreak = currentStreak;
      }
    } else if (daysDifference == 2) {
      // Exactly one missed day — Never Miss Twice: keep the streak alive,
      // do not increment (the miss is a pause, not a win).
      afterOneMiss = true;
      if (currentStreak > longestStreak) {
        longestStreak = currentStreak;
      }
    } else {
      // Two or more consecutive misses — honestly reset, without shame.
      currentStreak = 1;
    }

    lastActiveDate = now;
    save();
    return afterOneMiss;
  }

  /// Share of the last [window] days the user was active (0…1).
  /// A softer signal than a hard streak: 26/30 reads as consistency,
  /// not as a binary chain that snaps.
  double consistency({int window = 30}) {
    if (window <= 0) return 0;
    // We only store lastActiveDate + streak, so approximate from the
    // streak: every day of the current run counts as active. Callers with
    // full day history should prefer PeriodSummary.avgPercent instead.
    // Days before the current run inside the window are unknown here;
    // report the run's density over the window as a lower bound.
    final days = currentStreak.clamp(0, window).toInt();
    return (days / window).clamp(0.0, 1.0).toDouble();
  }

  // Unlock badge
  void unlockBadge(String badgeId) {
    if (!badges.containsKey(badgeId) || !badges[badgeId]!) {
      badges[badgeId] = true;
      save();
      debugPrint('🏆 Badge Unlocked: $badgeId');
    }
  }

  // Check if badge is unlocked
  bool hasBadge(String badgeId) {
    return badges[badgeId] ?? false;
  }

  // JSON serialization for Supabase
  Map<String, dynamic> toJson() {
    return {
      'total_xp': totalXP,
      'current_streak': currentStreak,
      'longest_streak': longestStreak,
      'badges': badges,
      'last_active_date': lastActiveDate.toIso8601String(),
    };
  }

  factory GamificationStats.fromJson(Map<String, dynamic> json) {
    return GamificationStats(
      totalXP: json['total_xp'] ?? 0,
      currentStreak: json['current_streak'] ?? 0,
      longestStreak: json['longest_streak'] ?? 0,
      badges: json['badges'] != null 
          ? Map<String, bool>.from(json['badges'])
          : {},
      lastActiveDate: json['last_active_date'] != null
          ? DateTime.parse(json['last_active_date'])
          : DateTime.now(),
    );
  }

}

// XP Awards Configuration
class XPAwards {
  static const int prayer = 10;
  static const int quranPage = 2;
  static const int quranComplete = 20;
  static const int mainTask = 15;
  static const int knowledge = 10;
  static const int fitness = 10;
  static const int fullDay = 50;
  static const int parentsTask = 8;
  static const int householdTask = 5;
  static const int azkar = 5;
}
