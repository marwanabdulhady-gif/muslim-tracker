import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/docs/synced_doc.dart' show putAt;
import '../logic/day_score.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../services/auth_service.dart';
import '../services/cloud_backup.dart';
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
    ready = _init();
  }

  /// The day has been read from the phone, and from the cloud if signed in.
  late final Future<void> ready;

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

    // Changes that never reached the cloud (made offline): this phone has the
    // latest version, so send it instead of replacing it with the old one.
    if (localEntry != null && UnsyncedDays.contains(id) && _client.auth.currentUser != null) {
      await _syncToSupabase();
      return;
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

        // changed here while we were asking: the page on the phone is newer
        if (!mounted || (localEntry != null && UnsyncedDays.contains(id))) return;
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

  /// Creates a fresh day. Unfinished work rolls over from yesterday:
  /// the task of the day (only if it wasn't completed) and unchecked to-dos,
  /// plus anything the user explicitly moved to this day.
  Future<void> _checkPreviousDay(String currentId) async {
    final prevDate = date.subtract(const Duration(days: 1));
    final prevEntry = _box.get(_generateId(prevDate, role, userId));

    final carryMain = (prevEntry != null && !prevEntry.mainTaskCompleted) ? prevEntry.mainTask : '';
    final todos = <String, bool>{};
    prevEntry?.roleSpecificTasks.forEach((k, done) {
      if (!done && isCustomTodoKey(k)) todos[k] = false;
    });

    // Items explicitly moved to this day ("move to tomorrow").
    final settings = Hive.box('settings');
    final moved = settings.get('carry_$currentId');
    var main = carryMain;
    if (moved is Map) {
      final mv = (moved['main'] as String?) ?? '';
      if (mv.isNotEmpty) {
        if (main.isEmpty) {
          main = mv;
        } else if (mv != main) {
          todos[mv] = false;
        }
      }
      for (final t in (moved['todos'] as List? ?? const [])) {
        todos[t as String] = false;
      }
      settings.delete('carry_$currentId');
    }

    final fresh = DailyEntry.createDefault(currentId, knowledgeTask: prevEntry?.knowledgeTask, mainTask: main);
    state = fresh.copyWith(roleSpecificTasks: {...fresh.roleSpecificTasks, ...todos});
    await _save(sync: false);
  }

  /// Moves today's task of the day to tomorrow (and clears it here). What
  /// comes back undoes it.
  Future<void Function()> moveMainTaskToTomorrow() async {
    final text = state.mainTask.trim();
    if (text.isEmpty) return () {};
    final back = await _sendToTomorrow(main: text);
    state = state.copyWith(mainTask: '', mainTaskCompleted: false);
    _save();
    return () {
      if (!mounted) return;
      back();
      // Something else was written meanwhile? Then the old one joins the list.
      if (state.mainTask.trim().isEmpty) {
        state = state.copyWith(mainTask: text);
      } else {
        state = state.copyWith(roleSpecificTasks: {...state.roleSpecificTasks, text: false});
      }
      _save();
    };
  }

  /// Moves a to-do to tomorrow (and removes it here). What comes back undoes it.
  Future<void Function()> moveTodoToTomorrow(String key) async {
    final back = await _sendToTomorrow(todos: [key]);
    final here = removeRoleTask(key);
    return () {
      if (!mounted) return;
      back();
      here();
    };
  }

  /// Puts a new to-do on tomorrow's page.
  Future<void> addTodoTomorrow(String text) => _sendToTomorrow(todos: [text]);

  /// Puts a new to-do on the page of a coming [day].
  Future<void> addTodoOn(DateTime day, String text) => _sendToTomorrow(todos: [text], day: day);

  /// What comes back leaves that page as it was. Only while today is open:
  /// tomorrow's page can't have changed until then.
  Future<void Function()> _sendToTomorrow({String main = '', List<String> todos = const [], DateTime? day}) async {
    final tomorrowId = _generateId(day ?? date.add(const Duration(days: 1)), role, userId);
    final existing = _box.get(tomorrowId);
    if (existing != null) {
      final t = Map<String, bool>.from(existing.roleSpecificTasks);
      var m = existing.mainTask;
      if (main.isNotEmpty) {
        if (m.trim().isEmpty) {
          m = main;
        } else {
          t[main] = false;
        }
      }
      for (final k in todos) {
        t[k] = false;
      }
      await _box.put(tomorrowId, existing.copyWith(mainTask: m, roleSpecificTasks: t));
      await UnsyncedDays.add(tomorrowId);
      return () {
        _box.put(tomorrowId, existing.copyWith());
        UnsyncedDays.add(tomorrowId);
      };
    }
    final settings = Hive.box('settings');
    final cur = settings.get('carry_$tomorrowId');
    final map = cur is Map ? Map<String, dynamic>.from(cur) : <String, dynamic>{};
    if (main.isNotEmpty) {
      final prev = (map['main'] as String?) ?? '';
      if (prev.isEmpty) {
        map['main'] = main;
      } else {
        map['todos'] = [...(map['todos'] as List? ?? const []), main];
      }
    }
    map['todos'] = {...(map['todos'] as List? ?? const []), ...todos}.toList();
    await settings.put('carry_$tomorrowId', map);
    return () => cur == null ? settings.delete('carry_$tomorrowId') : settings.put('carry_$tomorrowId', cur);
  }

  /// Another [day]'s page as this phone has it, if it has.
  DailyEntry? pageOf(DateTime day) => _box.get(_generateId(day, role, userId));

  /// Writes on the page of another [day] than the open one. False when it
  /// can't be told yet what that page already holds.
  Future<bool> writeOn(DateTime day, DailyEntry Function(DailyEntry page) change) async {
    final id = _generateId(day, role, userId);
    var page = _box.get(id);
    final user = _client.auth.currentUser;
    if (page == null && user != null) {
      try {
        final row = await _client.from('daily_entries').select().eq('user_id', user.id).eq('date', id).maybeSingle();
        if (row?['content'] != null) page = DailyEntry.fromJson(row!['content'])..id = id;
      } catch (e) {
        debugPrint('Error fetching $id: $e');
        return false;
      }
    }
    await _box.put(id, change(page ?? DailyEntry.createDefault(id)));
    await UnsyncedDays.add(id);
    return true;
  }

  Future<void> _save({bool sync = true}) async {
    final entry = state; // another day may be opened before this is written
    await _box.put(entry.id, entry);
    if (sync) await UnsyncedDays.add(entry.id);

    if (sync && mounted && _client.auth.currentUser != null) {
      if (_debounce?.isActive ?? false) _debounce!.cancel();
      _debounce = Timer(const Duration(seconds: 2), _syncToSupabase);
    }
  }

  Future<void> _syncToSupabase() async {
    final user = _client.auth.currentUser;
    if (user == null || CloudBackup.restorePending) return; // stays marked as unsynced

    final sent = state;
    try {
      await _client.from('daily_entries').upsert({
        'user_id': user.id,
        'date': sent.id,
        'content': sent.toJson(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id, date'); 
      // Edited again while sending? Then the next push clears it.
      if (identical(_box.get(sent.id), sent)) await UnsyncedDays.remove(sent.id);
    } catch (e) {
      debugPrint('Error syncing to Supabase: $e');
    }
  }

  void updateQuranRead(bool value) {
    if (value && !state.quranRead) {
      ref.read(gamificationProvider.notifier).awardQuranComplete();
    }
    state = state.copyWith(quranRead: value);
    _save();
  }

  void updateQuranPages(int pages) {
    if (pages > state.quranPages) {
      final diff = pages - state.quranPages;
      for (int i = 0; i < diff; i++) {
        ref.read(gamificationProvider.notifier).awardQuranPage();
      }
    }
    state = state.copyWith(quranPages: pages);
    _save();
  }

  void updatePrayer(String prayer, PrayerDetails details) {
    // Award XP when Fard is completed
    if (details.fard && !(state.prayerStatus[prayer]?.fard ?? false)) {
      ref.read(gamificationProvider.notifier).awardPrayer();
    }
    final newStatus = Map<String, PrayerDetails>.from(state.prayerStatus);
    newStatus[prayer] = details;
    state = state.copyWith(prayerStatus: newStatus);
    _save();
  }

  void updateAzkar(String type, bool value) {
    // Award XP when Azkar completed
    if (value && !(state.azkar[type] ?? false)) {
      ref.read(gamificationProvider.notifier).awardAzkar();
    }
    final newAzkar = Map<String, bool>.from(state.azkar);
    newAzkar[type] = value;
    state = state.copyWith(azkar: newAzkar);
    _save();
  }

  void updateKnowledgeTask(String task) {
    state = state.copyWith(knowledgeTask: task);
    _save();
  }

  void updateKnowledgeCompleted(bool value) {
    // Award XP when knowledge is completed
    if (value && !state.knowledgeCompleted) {
      ref.read(gamificationProvider.notifier).awardKnowledge();
    }
    state = state.copyWith(knowledgeCompleted: value);
    _save();
  }

  void updateFitnessDuration(int minutes) {
    state = state.copyWith(fitnessDuration: minutes);
    _save();
  }

  void updateSelfCareProgress(int progress) {
    state = state.copyWith(selfCareProgress: progress);
    _save();
  }

  void updateMainTask(String task) {
    state = state.copyWith(mainTask: task);
    _save();
  }

  void updateMainTaskCompleted(bool value) {
    // Award XP when main task is completed
    if (value && !state.mainTaskCompleted) {
      ref.read(gamificationProvider.notifier).awardMainTask();
    }
    state = state.copyWith(mainTaskCompleted: value);
    _save();
  }

  void updateSilatRahim(bool value) {
    state = state.copyWith(silatRahim: value);
    _save();
  }

  void updateRoleTask(String task, bool value) {
    final newTasks = Map<String, bool>.from(state.roleSpecificTasks);
    newTasks[task] = value;
    state = state.copyWith(roleSpecificTasks: newTasks);
    _save();
  }

  /// What comes back puts it back in its place.
  void Function() removeRoleTask(String task) {
    final newTasks = Map<String, bool>.from(state.roleSpecificTasks);
    final at = newTasks.keys.toList().indexOf(task), done = newTasks.remove(task);
    state = state.copyWith(roleSpecificTasks: newTasks);
    _save();
    return () {
      if (!mounted || done == null || state.roleSpecificTasks.containsKey(task)) return;
      state = state.copyWith(roleSpecificTasks: Map.fromEntries(putAt(state.roleSpecificTasks.entries, at, MapEntry(task, done))));
      _save();
    };
  }

  void updateWaterIntake(int cups) {
    state = state.copyWith(waterIntake: cups);
    _save();
  }

  void updateChildMood(String mood) {
    state = state.copyWith(childMood: mood);
    _save();
  }

  void updateQuranSurah(String surah) {
    state = state.copyWith(quranSurah: surah);
    _save();
  }

  void updateQuranJuz(int juz) {
    state = state.copyWith(quranJuz: juz);
    _save();
  }

  void updateFamilyTiesName(String name) {
    state = state.copyWith(familyTiesName: name);
    _save();
  }

  void updateSalawat(int count) {
    state = state.copyWith(salawatCount: count < 0 ? 0 : count);
    _save();
  }

  void updateReflection(String text) {
    state = state.copyWith(reflection: text);
    _save();
  }

  void updateFitnessActivity(String activity) {
    state = state.copyWith(fitnessActivity: activity);
    _save();
  }
}


