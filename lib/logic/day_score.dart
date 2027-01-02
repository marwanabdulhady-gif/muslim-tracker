import 'dart:ui' show Color;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'light_day.dart';
import 'rest_days.dart';

/// The five obligatory prayers, in order.
const fardPrayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

const _parentsKeys = {'callParents', 'visitParents', 'duaaParents', 'helpParents', 'remindParents'};
const householdKeys = ['cleaning', 'cooking', 'laundry', 'childcare', 'groceries', 'organizing'];
const kidActivityKeys = ['nap', 'food', 'play', 'homework', 'reading', 'helping'];

/// True for keys of the user's own to-do items (not built-in habit keys).
/// A small habit the user picked, ticked once a day. See data/habit_pack.dart.
bool isHabitKey(String key) => key.startsWith('habit:');

bool isCustomTodoKey(String key) =>
    !isHabitKey(key) &&
    !key.startsWith('kid:') &&
    !_parentsKeys.contains(key) &&
    !householdKeys.contains(key) &&
    !kidActivityKeys.contains(key) &&
    !key.startsWith('knowledge_') &&
    !key.startsWith('fitness_') &&
    !key.startsWith('friday_') &&
    key != 'usefulVideo';

/// One summary of a day, computed the same way everywhere in the app.
class DayScore {
  final int completed;
  final int total;
  /// Only tells whether the day grew or shrank. Never shown: reward is God's
  /// to count.
  final int hasanat;
  final int fardDone;
  final int stars; // kids

  const DayScore({
    required this.completed,
    required this.total,
    required this.hasanat,
    required this.fardDone,
    required this.stars,
  });

  double get progress => total == 0 ? 0 : (completed / total).clamp(0.0, 1.0);
  int get percent => (progress * 100).round();

  /// A good day: 60 percent is enough, and the day turns green. A whole day is
  /// a rare treat, never the bar.
  bool get green => greenDay(progress);
  bool get whole => progress >= 1;

  static const empty = DayScore(completed: 0, total: 1, hasanat: 0, fardDone: 0, stars: 0);

  /// [habits] limits the adult score to the areas the user chose to track
  /// (null = everything).
  factory DayScore.of(DailyEntry d, UserRole role, {Set<String>? habits}) {
    final fardDone = fardPrayers.where((k) => d.prayerStatus[k]?.fard == true).length;

    if (role == UserRole.child) {
      var stars = fardDone;
      if (d.quranRead) stars++;
      if (d.azkar['morning'] == true) stars++;
      if (d.azkar['evening'] == true) stars++;
      for (final k in kidActivityKeys) {
        if (d.roleSpecificTasks[k] == true) stars++;
      }
      final total = fardPrayers.length + 3 + kidActivityKeys.length;
      return DayScore(completed: stars, total: total, hasanat: stars * 10, fardDone: fardDone, stars: stars);
    }

    bool on(String h) => habits == null || habits.contains(h);
    var hasanat = 0;
    var completed = 0;
    var total = 0;
    void item(bool done, int points) {
      total++;
      if (done) {
        completed++;
        hasanat += points;
      }
    }

    // prayer (always tracked), but nothing is missing from a day of rest
    final rested = role == UserRole.adultFemale && HistoryRepo.rested(d);
    for (final p in d.prayerStatus.values) {
      if (rested && !p.fard) continue;
      item(p.fard, 10);
      if (p.sunnahBefore) hasanat += 5;
      if (p.sunnahAfter) hasanat += 5;
      if (p.fard && p.onTime) hasanat += 5;
    }
    if (on('quran')) {
      if (d.quranRead || !rested) item(d.quranRead, 20);
      item(d.azkar['morning'] == true, 10);
      item(d.azkar['evening'] == true, 10);
    }
    if (on('quran')) hasanat += d.salawatCount ~/ 10;
    if (on('fitness')) {
      item(d.fitnessDuration > 0, (d.fitnessDuration / 10).floor());
    }
    if (on('water')) {
      hasanat += d.waterIntake;
      item(d.waterIntake >= 8, 0);
    }
    if (on('tasks')) item(d.mainTaskCompleted, 15);
    if (on('parents')) item(d.silatRahim, 15);
    if (on('knowledge')) item(d.knowledgeCompleted, 10);

    d.roleSpecificTasks.forEach((key, done) {
      // a good deed nobody saw is never counted: its reward is God's to know
      if (key.startsWith('hidden_')) return;
      if (isHabitKey(key)) {
        // helps the day when it's done, and never holds it back
        if (done) item(true, 5);
        return;
      }
      final String area;
      if (_parentsKeys.contains(key)) {
        area = 'parents';
      } else if (householdKeys.contains(key)) {
        if (role != UserRole.adultFemale) return;
        area = 'household';
      } else if (kidActivityKeys.contains(key)) {
        return;
      } else if (key.startsWith('knowledge_') || key == 'usefulVideo') {
        area = 'knowledge';
      } else if (key.startsWith('fitness_')) {
        area = 'fitness';
      } else if (key.startsWith('friday_')) {
        area = 'quran';
      } else {
        area = 'tasks';
      }
      if (on(area)) item(done, 5);
    });

    // a light day asks for the five and two small things; whatever else was
    // done still brings its hasanat
    if (LightDays.covers(d)) {
      return DayScore(
        completed: fardDone + (LightDays.azkarDone(d) ? 1 : 0) + (LightDays.secondDone(d) ? 1 : 0),
        total: fardPrayers.length + 2,
        hasanat: hasanat,
        fardDone: fardDone,
        stars: 0,
      );
    }
    return DayScore(completed: completed, total: total, hasanat: hasanat, fardDone: fardDone, stars: 0);
  }
}

/// Reads saved days from Hive for the current role.
class HistoryRepo {
  static Box<DailyEntry> get box => Hive.box<DailyEntry>('daily_entries');

  static bool belongsTo(DailyEntry e, UserRole role) {
    final parts = e.id.split('_');
    if (parts.length == 1) return role == UserRole.adultMale; // legacy id
    return parts[1] == role.name;
  }

  static List<DailyEntry> forRole(UserRole role) {
    final list = box.values.where((e) => belongsTo(e, role)).toList();
    list.sort((a, b) => b.id.compareTo(a.id));
    return list;
  }

  /// Latest entry for a calendar day (any user id), or null.
  static DailyEntry? onDay(List<DailyEntry> history, DateTime day) {
    final key = DateFormat('yyyy-MM-dd').format(day);
    for (final e in history) {
      if (e.id.startsWith(key)) return e;
    }
    return null;
  }

  /// Whether [e] is the page of a day of rest from prayer.
  static bool rested(DailyEntry e) {
    final day = dateOf(e);
    return day != null && belongsTo(e, UserRole.adultFemale) && RestDays.saved().touches(day);
  }

  static DateTime? dateOf(DailyEntry e) {
    try {
      return DateTime.parse(e.id.split('_').first);
    } catch (_) {
      return null;
    }
  }
}

/// 60 percent of a day is a good day.
bool greenDay(double progress) => progress >= 0.6;

/// The colour a day is drawn in: its ink, green from 60 percent, gold when
/// whole. Never red.
Color dayColor(double progress, Color ink) => progress >= 1 ? const Color(0xFFD9A441) : (greenDay(progress) ? const Color(0xFF4F8F6E) : ink);
