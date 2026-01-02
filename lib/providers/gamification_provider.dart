import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/gamification_stats.dart';
import 'package:flutter/material.dart';

// Gamification Provider
final gamificationProvider = StateNotifierProvider<GamificationNotifier, GamificationStats>((ref) {
  return GamificationNotifier();
});

class GamificationNotifier extends StateNotifier<GamificationStats> {
  Timer? _debounce;
  final _client = Supabase.instance.client;

  GamificationNotifier() : super(GamificationStats()) {
    _load();
  }

  Future<void> _load() async {
    final box = Hive.box<GamificationStats>('gamification_stats');
    final localStats = box.get('user_stats');
    
    // 1. Load local first
    if (localStats != null) {
      state = localStats;
    }

    // 2. Fetch from Supabase if logged in
    if (_client.auth.currentUser != null) {
      try {
        final userId = _client.auth.currentUser!.id;
        final response = await _client
            .from('gamification_stats')
            .select()
            .eq('user_id', userId)
            .maybeSingle();

        if (response != null) {
          // Cloud data exists - use it
          final remoteStats = GamificationStats.fromJson(response);
          state = remoteStats;
          _saveLocal(); // Cache it locally
          debugPrint('📊 Loaded gamification stats from cloud');
        } else if (localStats != null) {
          // No cloud data but we have local - sync it up
          await _syncToSupabase();
          debugPrint('☁️ Synced local gamification stats to cloud');
        } else {
          // Brand new user - create default stats in cloud
          state = GamificationStats();
          await _syncToSupabase();
          debugPrint('✨ Created new gamification stats in cloud');
        }
      } catch (e) {
        debugPrint('⚠️ Error fetching gamification stats: $e');
        // Fall back to local if available
        if (localStats != null) {
          state = localStats;
        }
      }
    }

    // Update streak on load
    state.updateStreak();
    _saveLocal();
  }

  void _saveLocal() {
    final box = Hive.box<GamificationStats>('gamification_stats');
    box.put('user_stats', state);
  }

  Future<void> _syncToSupabase() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    try {
      await _client.from('gamification_stats').upsert({
        'user_id': user.id,
        'total_xp': state.totalXP,
        'current_streak': state.currentStreak,
        'longest_streak': state.longestStreak,
        'badges': state.badges,
        'last_active_date': state.lastActiveDate.toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });
      debugPrint('☁️ Synced gamification stats to cloud');
    } catch (e) {
      debugPrint('⚠️ Error syncing gamification stats: $e');
    }
  }

  void _scheduledSync() {
    if (_client.auth.currentUser == null) return;
    
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(seconds: 3), _syncToSupabase);
  }

  // Add XP and return old/new level for celebration check
  Map<String, int> addXP(int xp, {String? reason}) {
    final oldLevel = state.level;
    state.addXP(xp);
    state = GamificationStats(
      totalXP: state.totalXP,
      currentStreak: state.currentStreak,
      longestStreak: state.longestStreak,
      badges: state.badges,
      lastActiveDate: state.lastActiveDate,
    );
    _saveLocal();
    _scheduledSync(); // Sync to cloud with debouncing
    
    if (reason != null) {
      debugPrint('✨ +$xp XP: $reason (Total: ${state.totalXP})');
    }
    
    return {'oldLevel': oldLevel, 'newLevel': state.level};
  }

  // Update streak (call daily)
  void updateStreak() {
    state.updateStreak();
    state = GamificationStats(
      totalXP: state.totalXP,
      currentStreak: state.currentStreak,
      longestStreak: state.longestStreak,
      badges: state.badges,
      lastActiveDate: state.lastActiveDate,
    );
    _saveLocal();
    _scheduledSync(); // Sync to cloud
  }

  // Unlock badge
  void unlockBadge(String badgeId) {
    if (!state.hasBadge(badgeId)) {
      state.unlockBadge(badgeId);
      state = GamificationStats(
        totalXP: state.totalXP,
        currentStreak: state.currentStreak,
        longestStreak: state.longestStreak,
        badges: state.badges,
        lastActiveDate: state.lastActiveDate,
      );
      _saveLocal();
      _scheduledSync(); // Sync to cloud
    }
  }

  // Quick helper to award XP from anywhere
  void awardPrayer() => addXP(XPAwards.prayer, reason: 'Prayer completed');
  void awardQuranPage() => addXP(XPAwards.quranPage, reason: 'Quran page');
  void awardQuranComplete() => addXP(XPAwards.quranComplete, reason: 'Quran complete');
  void awardMainTask() => addXP(XPAwards.mainTask, reason: 'Main task');
  void awardKnowledge() => addXP(XPAwards.knowledge, reason: 'Knowledge');
  void awardFitness() => addXP(XPAwards.fitness, reason: 'Fitness');
  void awardAzkar() => addXP(XPAwards.azkar, reason: 'Azkar');
  void awardParentsTask() => addXP(XPAwards.parentsTask, reason: 'Parents task');
  void awardHouseholdTask() => addXP(XPAwards.householdTask, reason: 'Household task');

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }
}

