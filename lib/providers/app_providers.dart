import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../services/auth_service.dart';
import 'gamification_provider.dart';

// Auth Service Provider
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService();
});

// Current User ID Provider
final currentUserIdProvider = Provider<String>((ref) {
  final authService = ref.watch(authServiceProvider);
  return authService.currentUser?.id ?? 'guest';
});

// Locale Provider
final localeProvider = StateNotifierProvider<LocaleNotifier, Locale>((ref) {
  return LocaleNotifier();
});

class LocaleNotifier extends StateNotifier<Locale> {
  LocaleNotifier() : super(const Locale('en')) {
    _loadLocale();
  }

  void _loadLocale() {
    final box = Hive.box('settings');
    final savedLocale = box.get('locale', defaultValue: 'en');
    state = Locale(savedLocale);
  }

  void toggleLocale() {
    final newLocale = state.languageCode == 'en' ? 'ar' : 'en';
    state = Locale(newLocale);
    Hive.box('settings').put('locale', newLocale);
  }

  void setLocale(String languageCode) {
    state = Locale(languageCode);
    Hive.box('settings').put('locale', languageCode);
  }
}

// User Role Provider
final userRoleProvider = StateNotifierProvider<UserRoleNotifier, UserRole>((ref) {
  return UserRoleNotifier();
});

class UserRoleNotifier extends StateNotifier<UserRole> {
  UserRoleNotifier() : super(UserRole.adultMale) {
    _loadRole();
  }

  void _loadRole() {
    final box = Hive.box('settings');
    final savedRole = box.get('userRole', defaultValue: 0);
    state = UserRole.values[savedRole];
  }

  void setRole(UserRole role) {
    state = role;
    Hive.box('settings').put('userRole', role.index);
  }
}

// Current Date Provider
final currentDateProvider = StateProvider<DateTime>((ref) => DateTime.now());

// Daily Entry Provider
final dailyEntryProvider = StateNotifierProvider<DailyEntryNotifier, DailyEntry>((ref) {
  final date = ref.watch(currentDateProvider);
  final role = ref.watch(userRoleProvider);
  final authService = ref.watch(authServiceProvider);
  final userId = authService.currentUser?.id ?? 'guest';
  return DailyEntryNotifier(date, role, userId, ref);
});

class DailyEntryNotifier extends StateNotifier<DailyEntry> {
  final DateTime date;
  final UserRole role; // Add role dependency
  final String userId; 
  final Ref ref; // Add ref for gamification
  late Box<DailyEntry> _box;
  Timer? _debounce;
  final _client = Supabase.instance.client;

  DailyEntryNotifier(this.date, this.role, this.userId, this.ref) : super(DailyEntry.createDefault(_generateId(date, role, userId))) {
    _init();
  }

  static String _generateId(DateTime date, UserRole role, String userId) {
    final dateStr = DateFormat('yyyy-MM-dd').format(date);
    return '${dateStr}_${role.name}_$userId';
  }

  Future<void> _init() async {
    _box = Hive.box<DailyEntry>('daily_entries');
    final id = _generateId(date, role, userId);
    
    // 1. Load Local
    var localEntry = _box.get(id);

    // MIGRATION LOGIC:
    // If no entry exists for this specific UserID, check for a "guest" entry or legacy entry
    // and MIGRATE it to this user. This solves the "lost progress" issue.
    if (localEntry == null && userId != 'guest') {
       // Check for legacy ID (format: "yyyy-MM-dd_role") which was used before 
       // OR check for 'guest' ID if we just logged in.
       final dateStr = DateFormat('yyyy-MM-dd').format(date);
       final legacyId = '${dateStr}_${role.name}'; 
       final guestId = '${dateStr}_${role.name}_guest';

       final legacyEntry = _box.get(legacyId) ?? _box.get(guestId);
       
       if (legacyEntry != null) {
          // Copy legacy data to new User Entry
          localEntry = legacyEntry; 
          localEntry.id = id; // Update ID to new format
          await _box.put(id, localEntry);
          // Optional: Delete legacy? Better to keep as backup for now.
       }
    }

    if (localEntry != null) {
      state = localEntry;
    } 

    // 2. Fetch Remote (only if logged in)
    if (_client.auth.currentUser != null) {
      try {
        final currentId = _client.auth.currentUser!.id;
        final response = await _client
            .from('daily_entries')
            .select()
            .eq('user_id', currentId)
            .eq('date', id) // Ensure DB also uses the new ID format
            .maybeSingle();

        if (response != null && response['content'] != null) {
          final remoteEntry = DailyEntry.fromJson(response['content']);
          remoteEntry.id = id; 
          state = remoteEntry;
          await _box.put(id, state); 
        } else if (localEntry == null) {
           _checkPreviousDay(id);
        }
      } catch (e) {
        debugPrint('Error fetching daily entry: $e');
        if (localEntry == null) _checkPreviousDay(id);
      }
    } else {
       if (localEntry == null) _checkPreviousDay(id);
    }
  }

  Future<void> _checkPreviousDay(String currentId) async {
      final prevDate = date.subtract(const Duration(days: 1));
      final prevId = _generateId(prevDate, role, userId); // Check previous day for THIS user
      final prevEntry = _box.get(prevId);
      
      // If no prev entry for user, maybe check legacy? For now keep simple.

      state = DailyEntry.createDefault(
        currentId,
        knowledgeTask: prevEntry?.knowledgeTask,
        mainTask: prevEntry?.mainTask,
      );
      await _save(sync: false); 
  }

  Future<void> _save({bool sync = true}) async {
    await _box.put(state.id, state);
    
    if (sync && _client.auth.currentUser != null) {
      if (_debounce?.isActive ?? false) _debounce!.cancel();
      _debounce = Timer(const Duration(seconds: 2), _syncToSupabase);
    }
  }

  Future<void> _syncToSupabase() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    try {
      await _client.from('daily_entries').upsert({
        'user_id': user.id,
        'date': state.id,
        'content': state.toJson(),
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id, date'); 
    } catch (e) {
      debugPrint('Error syncing to Supabase: $e');
    }
  }

  void updateQuranRead(bool value) {
    if (value && !state.quranRead) {
      ref.read(gamificationProvider.notifier).awardQuranComplete();
    }
    state = DailyEntry(
      id: state.id,
      quranRead: value,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateQuranPages(int pages) {
    if (pages > state.quranPages) {
      final diff = pages - state.quranPages;
      for (int i = 0; i < diff; i++) {
        ref.read(gamificationProvider.notifier).awardQuranPage();
      }
    }
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: pages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updatePrayer(String prayer, PrayerDetails details) {
    // Award XP when Fard is completed
    if (details.fard && !(state.prayerStatus[prayer]?.fard ?? false)) {
      ref.read(gamificationProvider.notifier).awardPrayer();
    }
    final newStatus = Map<String, PrayerDetails>.from(state.prayerStatus);
    newStatus[prayer] = details;
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: newStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateAzkar(String type, bool value) {
    // Award XP when Azkar completed
    if (value && !(state.azkar[type] ?? false)) {
      ref.read(gamificationProvider.notifier).awardAzkar();
    }
    final newAzkar = Map<String, bool>.from(state.azkar);
    newAzkar[type] = value;
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: newAzkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateKnowledgeTask(String task) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: task,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateKnowledgeCompleted(bool value) {
    // Award XP when knowledge is completed
    if (value && !state.knowledgeCompleted) {
      ref.read(gamificationProvider.notifier).awardKnowledge();
    }
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: value,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateFitnessDuration(int minutes) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: minutes,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateSelfCareProgress(int progress) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: progress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateMainTask(String task) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: task,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateMainTaskCompleted(bool value) {
    // Award XP when main task is completed
    if (value && !state.mainTaskCompleted) {
      ref.read(gamificationProvider.notifier).awardMainTask();
    }
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: value,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateSilatRahim(bool value) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: value,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateRoleTask(String task, bool value) {
    final newTasks = Map<String, bool>.from(state.roleSpecificTasks);
    newTasks[task] = value;
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: newTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void removeRoleTask(String task) {
    final newTasks = Map<String, bool>.from(state.roleSpecificTasks);
    newTasks.remove(task);
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: newTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateWaterIntake(int cups) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: cups,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateChildMood(String mood) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: mood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
    );
    _save();
  }

  void updateQuranSurah(String surah) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: surah,
      quranJuz: state.quranJuz,
    );
    _save();
  }

  void updateQuranJuz(int juz) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: juz,
      familyTiesName: state.familyTiesName,
    );
    _save();
  }

  void updateFamilyTiesName(String name) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: name,
      fitnessActivity: state.fitnessActivity,
    );
    _save();
  }

  void updateFitnessActivity(String activity) {
    state = DailyEntry(
      id: state.id,
      quranRead: state.quranRead,
      quranPages: state.quranPages,
      prayerStatus: state.prayerStatus,
      azkar: state.azkar,
      knowledgeTask: state.knowledgeTask,
      knowledgeCompleted: state.knowledgeCompleted,
      fitnessDuration: state.fitnessDuration,
      selfCareProgress: state.selfCareProgress,
      mainTask: state.mainTask,
      mainTaskCompleted: state.mainTaskCompleted,
      silatRahim: state.silatRahim,
      roleSpecificTasks: state.roleSpecificTasks,
      waterIntake: state.waterIntake,
      childMood: state.childMood,
      quranSurah: state.quranSurah,
      quranJuz: state.quranJuz,
      familyTiesName: state.familyTiesName,
      fitnessActivity: activity,
    );
    _save();
  }
}


