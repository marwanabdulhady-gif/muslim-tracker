import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/daily_entry.dart';
import '../models/gamification_stats.dart';
import '../models/user_role.dart';
import 'adhan.dart';
import 'notification_service.dart';
import 'start_times.dart';

/// What has to be ready when the app opens, in two steps, so that something is
/// on the screen while the rest is read:
///
///  1. [settings]: the one box the first picture needs (language, whose
///     notebook it is, the light on its paper).
///  2. [rest]: everything the pages read without asking. No page is built
///     before it is done, so no box is read before it is open, and what a
///     tapped notification was about is known before the home asks for it.
///
/// What no page waits for (the notification channels, the time zones) is done
/// by [NotificationService] itself, when it plans the first reminder.
abstract class AppStart {
  static Future<void> settings() async {
    await Hive.initFlutter();
    await Hive.openBox('settings');
  }

  /// [settings] must be done. Its steps don't need one another, so they go
  /// side by side. Fails only if the data itself can't be opened; may be
  /// called again then.
  static Future<void> rest() async {
    _adapters();
    await Future.wait([
      Supabase.initialize(url: SupabaseConfig.url, anonKey: SupabaseConfig.anonKey),
      Hive.openBox<DailyEntry>('daily_entries'),
      Hive.openBox('user_docs'),
      Hive.openBox('journal'),
      Hive.openBox<GamificationStats>('gamification_stats'),
      _opener(),
    ]);
    StartTimes.mark('data');
  }

  static void _adapters() {
    if (Hive.isAdapterRegistered(DailyEntryAdapter().typeId)) return;
    Hive
      ..registerAdapter(DailyEntryAdapter())
      ..registerAdapter(PrayerDetailsAdapter())
      ..registerAdapter(UserRoleAdapter())
      ..registerAdapter(GamificationStatsAdapter());
  }

  /// What the app was opened by: a reminder, or the adhan's note, whose word is
  /// the last, as it always was. Neither keeps the app from opening.
  static Future<void> _opener() async {
    try {
      await NotificationService.init(); // no-op on web / desktop
      await Adhan.init();
    } catch (e) {
      debugPrint('opener: $e');
    }
  }
}
