import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';

/// The five obligatory prayers, in order.
const fardPrayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

const _parentsKeys = {'callParents', 'visitParents', 'duaaParents', 'helpParents', 'remindParents'};
const householdKeys = ['cleaning', 'cooking', 'laundry', 'childcare', 'groceries', 'organizing'];
const kidActivityKeys = ['nap', 'food', 'play', 'homework', 'reading', 'helping'];

/// One summary of a day, computed the same way everywhere in the app.
class DayScore {
  final int completed;
  final int total;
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

  static const empty = DayScore(completed: 0, total: 1, hasanat: 0, fardDone: 0, stars: 0);

  factory DayScore.of(DailyEntry d, UserRole role) {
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
      return DayScore(
        completed: stars,
        total: total,
        hasanat: stars * 10,
        fardDone: fardDone,
        stars: stars,
      );
    }

    var hasanat = 0;
    var completed = 0;
    var total = 0;

    for (final p in d.prayerStatus.values) {
      if (p.fard) {
        hasanat += 10;
        completed++;
      }
      if (p.sunnahBefore) hasanat += 5;
      if (p.sunnahAfter) hasanat += 5;
      total++;
    }

    if (d.quranRead) {
      hasanat += 20;
      completed++;
    }
    if (d.azkar['morning'] == true) {
      hasanat += 10;
      completed++;
    }
    if (d.azkar['evening'] == true) {
      hasanat += 10;
      completed++;
    }
    total += 3;

    hasanat += (d.fitnessDuration / 10).floor();
    if (d.fitnessDuration > 0) completed++;
    total++;

    hasanat += d.waterIntake;
    if (d.waterIntake >= 8) completed++;
    total++;

    if (d.mainTaskCompleted) {
      hasanat += 15;
      completed++;
    }
    if (d.silatRahim) {
      hasanat += 15;
      completed++;
    }
    total += 2;

    // Only count role tasks relevant to this role.
    d.roleSpecificTasks.forEach((key, done) {
      final relevant = _parentsKeys.contains(key) ||
          (role == UserRole.adultFemale && householdKeys.contains(key)) ||
          (!householdKeys.contains(key) && !kidActivityKeys.contains(key));
      if (!relevant) return;
      total++;
      if (done) {
        hasanat += 5;
        completed++;
      }
    });

    return DayScore(
      completed: completed,
      total: total,
      hasanat: hasanat,
      fardDone: fardDone,
      stars: 0,
    );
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

  static DateTime? dateOf(DailyEntry e) {
    try {
      return DateTime.parse(e.id.split('_').first);
    } catch (_) {
      return null;
    }
  }
}
