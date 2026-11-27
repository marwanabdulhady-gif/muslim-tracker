import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/cities.dart';
import '../l10n/app_localizations.dart';
import '../logic/day_score.dart';
import '../logic/prayer_schedule.dart';

/// Local reminders built from the offline prayer times:
///  • "Did you pray Asr?" 20 min after the adhan — only if not logged yet
///  • morning azkar 40 min after Fajr, evening azkar 30 min after Asr
/// Scheduled three days ahead and rebuilt whenever the day's log changes.
class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  static Future<void> init() async {
    if (!supported || _ready) return;
    try {
      tzdata.initializeTimeZones();
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _ready = true;
    } catch (e) {
      debugPrint('Notifications init failed: $e');
    }
  }

  /// Asks the OS for permission; returns true when granted (or not needed).
  static Future<bool> requestPermission() async {
    if (!supported) return true;
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, badge: false, sound: true) ?? false;
    return true;
  }

  static Future<void> reschedule({
    required City city,
    required bool prayers,
    required bool azkar,
    required Set<String> loggedToday,
    required String lang,
  }) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      if (!prayers && !azkar) return;
      final l10n = AppLocalizations(Locale(lang));
      final now = DateTime.now();
      var id = 100;

      Future<void> at(DateTime when, String title, String body, String channel, String channelName) async {
        id++;
        if (!when.isAfter(now)) return;
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(when.toUtc(), tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(channel, channelName, importance: Importance.high, priority: Priority.high),
            iOS: const DarwinNotificationDetails(),
          ),
        );
      }

      for (var offset = 0; offset < 3; offset++) {
        final day = DateTime(now.year, now.month, now.day).add(Duration(days: offset));
        final s = PrayerSchedule.of(city, day);
        if (prayers) {
          for (final k in fardPrayers) {
            if (offset == 0 && loggedToday.contains(k)) {
              id++;
              continue;
            }
            await at(
              s.timeOf(k)!.add(const Duration(minutes: 20)),
              l10n.fmt('notifPrayerTitle', {'p': l10n.get(k)}),
              l10n.get('notifPrayerBody'),
              'prayer_reminders',
              l10n.get('prayerReminders'),
            );
          }
        }
        if (azkar) {
          await at(s.fajr.add(const Duration(minutes: 40)), l10n.get('notifMorning'), l10n.get('notifAzkarBody'),
              'azkar_reminders', l10n.get('azkarReminders'));
          await at(s.asr.add(const Duration(minutes: 30)), l10n.get('notifEvening'), l10n.get('notifAzkarBody'),
              'azkar_reminders', l10n.get('azkarReminders'));
        }
      }
    } catch (e) {
      debugPrint('Scheduling reminders failed: $e');
    }
  }
}
