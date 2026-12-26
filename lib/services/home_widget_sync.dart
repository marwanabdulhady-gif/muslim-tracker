import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../data/cities.dart';
import '../l10n/app_localizations.dart';
import '../logic/day_score.dart';
import '../logic/period_summary.dart' show westernDigits;
import '../logic/prayer_schedule.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../widgets/dashboard/hero_header.dart' show formatHijri;

/// What the home-screen widget shows, worked out from today's page.
class WidgetSnapshot {
  final String date, hijri, task, nextLabel, lang;
  final int percent, fard, water;
  final bool taskDone;
  final List<String> prayerNames; // today's five + tomorrow's Fajr
  final List<int> prayerTimes; // epoch millis, same order

  const WidgetSnapshot({
    required this.date,
    required this.hijri,
    required this.task,
    required this.taskDone,
    required this.nextLabel,
    required this.lang,
    required this.percent,
    required this.fard,
    required this.water,
    required this.prayerNames,
    required this.prayerTimes,
  });

  factory WidgetSnapshot.of({
    required DailyEntry data,
    required UserRole role,
    required City city,
    required String lang,
    Set<String>? habits,
    DateTime? now,
  }) {
    final l10n = AppLocalizations(Locale(lang));
    final day = DateUtils.dateOnly(now ?? DateTime.now());
    final score = DayScore.of(data, role, habits: role == UserRole.child ? null : habits);
    final s = PrayerSchedule.of(city, day);
    final tomorrow = PrayerSchedule.of(city, day.add(const Duration(days: 1)));
    return WidgetSnapshot(
      date: '☾ ${westernDigits(DateFormat(lang == 'ar' ? 'EEEE، d MMMM' : 'EEEE, d MMMM', lang).format(day))}',
      hijri: formatHijri(day, lang),
      task: data.mainTask.trim(),
      taskDone: data.mainTaskCompleted,
      nextLabel: l10n.get('nextPrayer'),
      lang: lang,
      percent: score.percent,
      fard: score.fardDone,
      water: data.waterIntake,
      prayerNames: [for (final k in fardPrayers) l10n.get(k), l10n.get('fajr')],
      prayerTimes: [for (final k in fardPrayers) s.timeOf(k)!.millisecondsSinceEpoch, tomorrow.fajr.millisecondsSinceEpoch],
    );
  }

  Map<String, Object> toData() => {
        'w_date': date,
        'w_hijri': hijri,
        'w_task': task,
        'w_task_done': taskDone,
        'w_next_label': nextLabel,
        'w_lang': lang,
        'w_percent': percent,
        'w_fard': fard,
        'w_water': water,
        'w_prayer_names': prayerNames.join('|'),
        'w_prayer_times': prayerTimes.join('|'),
      };
}

/// Keeps the Android home-screen widget up to date.
class HomeWidgetSync {
  /// Full class name (the Gradle namespace), so the widget is found even in a
  /// build whose application ID has a suffix, like the offline-coach one.
  static const androidClass = 'com.marwanabdulhady.korrasti.JournalWidget';
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static String? _last;
  static Iterable<String> _keys = const [];

  static Future<void> push(WidgetSnapshot snap) async {
    if (!supported) return;
    final data = snap.toData();
    final key = data.toString();
    if (key == _last) return; // nothing changed
    try {
      for (final e in data.entries) {
        await HomeWidget.saveWidgetData(e.key, e.value);
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: androidClass);
      _last = key;
      _keys = data.keys.toList();
    } catch (e) {
      debugPrint('Home widget update failed: $e');
    }
  }

  /// Empties the widget (after the account is deleted).
  static Future<void> clear() async {
    if (!supported) return;
    try {
      for (final k in _keys) {
        await HomeWidget.saveWidgetData<String>(k, null);
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: androidClass);
      _last = null;
    } catch (e) {
      debugPrint('Home widget clear failed: $e');
    }
  }

  /// Taps on the widget: "muslimleader://water" adds a glass, anything else just opens the app.
  static bool isAddWater(Uri? uri) => uri?.host == 'water';

  /// "muslimleader://expense" opens the quick-expense sheet from the widget.
  static bool isAddExpense(Uri? uri) => uri?.host == 'expense';

  /// Tapping today's task on the widget opens today (never completes it
  /// silently — a stray pocket tap must not check off the main task).
  static bool isOpenTask(Uri? uri) => uri?.host == 'task';
}
