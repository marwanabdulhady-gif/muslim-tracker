import 'package:hive/hive.dart';

part 'gamification_stats.g.dart';

/// Points, streaks and badges from when the app had them. Nothing adds to them
/// or shows them now; they're only kept, so no one's history is deleted.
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

