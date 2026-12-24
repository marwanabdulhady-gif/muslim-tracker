import 'dart:async';
import 'dart:math' show max;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/gamification_stats.dart';
import '../services/cloud_backup.dart' show CloudBackup;
import 'package:flutter/material.dart';

// Gamification Provider
final gamificationProvider = StateNotifierProvider<GamificationNotifier, GamificationStats>((ref) {
  return GamificationNotifier();
});

/// The points saved in the cloud plus what was earned on this phone since it
/// opened with [startXP] points, without having seen the saved ones.
GamificationStats addToSavedStats(GamificationStats saved, GamificationStats phone, {required int startXP}) {
  if (saved.totalXP <= startXP) return phone;
  return GamificationStats(
    totalXP: saved.totalXP + phone.totalXP - startXP,
    currentStreak: max(saved.currentStreak, phone.currentStreak),
    longestStreak: max(saved.longestStreak, phone.longestStreak),
    badges: {...saved.badges, ...phone.badges},
    lastActiveDate: phone.lastActiveDate,
  );
}

class GamificationNotifier extends StateNotifier<GamificationStats> {
  Timer? _debounce;
  final _client = Supabase.instance.client;

  /// Points on this phone when the app opened.
  int _startXP = 0;

  /// Whether the saved points have been read. Until then this phone may be
  /// behind, so it must not overwrite them.
  bool _cloudRead = false;

  /// True when this open follows exactly one missed day (or a rukhsah /
  /// legal-excuse day): the streak was kept alive (Never Miss Twice) and
  /// the UI may show a soft grace note instead of a broken-streak screen.
  /// Ephemeral — not persisted.
  bool streakGrace = false;

  GamificationNotifier() : super(GamificationStats()) {
    _load();
  }

  Future<void> _load() async {
    final box = Hive.box<GamificationStats>('gamification_stats');
    final localStats = box.get('user_stats');
    
    // 1. Load local first
    if (localStats != null) {
      state = localStats;
      _startXP = localStats.totalXP;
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
        _cloudRead = true;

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

    // Update streak on load (Never Miss Twice — one miss keeps the count).
    // Rukhsah (legal excuse) days also count as grace, never as a break.
    streakGrace = state.updateStreak();
    try {
      if (Hive.box('settings').get('rukhsahActive', defaultValue: false) == true) {
        streakGrace = true;
      }
    } catch (_) {}
    // Reassign so listeners re-render and can show the soft grace note.
    state = GamificationStats(
      totalXP: state.totalXP,
      currentStreak: state.currentStreak,
      longestStreak: state.longestStreak,
      badges: state.badges,
      lastActiveDate: state.lastActiveDate,
    );
    _saveLocal();
  }

  void _saveLocal() {
    final box = Hive.box<GamificationStats>('gamification_stats');
    box.put('user_stats', state);
  }

  Future<void> _syncToSupabase() async {
    final user = _client.auth.currentUser;
    if (user == null || CloudBackup.restorePending) return;

    try {
      if (!_cloudRead) {
        final row = await _client.from('gamification_stats').select().eq('user_id', user.id).maybeSingle();
        if (row != null) {
          state = addToSavedStats(GamificationStats.fromJson(row), state, startXP: _startXP);
          _saveLocal();
        }
        _cloudRead = true;
      }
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

  // Update streak (call daily) — Never Miss Twice: one miss keeps the
  // count, two or more reset honestly.
  void updateStreak() {
    streakGrace = state.updateStreak();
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

  /// Dismiss the one-miss grace note after the user has seen it.
  void acknowledgeStreakGrace() {
    if (streakGrace) {
      streakGrace = false;
      // Nudge listeners (state itself unchanged) so the note disappears.
      state = GamificationStats(
        totalXP: state.totalXP,
        currentStreak: state.currentStreak,
        longestStreak: state.longestStreak,
        badges: state.badges,
        lastActiveDate: state.lastActiveDate,
      );
    }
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

