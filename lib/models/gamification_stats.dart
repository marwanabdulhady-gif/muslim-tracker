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

  // Update streak logic
  void updateStreak() {
    final now = DateTime.now();
    final lastDate = DateTime(lastActiveDate.year, lastActiveDate.month, lastActiveDate.day);
    final today = DateTime(now.year, now.month, now.day);
    
    final daysDifference = today.difference(lastDate).inDays;
    
    if (daysDifference == 0) {
      // Same day - no change
      return;
    } else if (daysDifference == 1) {
      // Next day - increment streak
      currentStreak++;
      if (currentStreak > longestStreak) {
        longestStreak = currentStreak;
      }
    } else {
      // Streak broken
      currentStreak = 1;
    }
    
    lastActiveDate = now;
    save();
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
