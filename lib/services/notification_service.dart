import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/cities.dart';
import '../l10n/app_localizations.dart';
import '../logic/day_score.dart';
import '../logic/nudge_governor.dart';
import '../logic/return_and_review.dart';
import '../logic/prayer_schedule.dart';
import '../logic/habit_reminders.dart';
import '../providers/preferences_provider.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Local reminders built from the offline prayer times:
///  • "Did you pray Asr?" 20 min after the adhan — only if not logged yet
///  • morning azkar 40 min after Fajr, evening azkar 30 min after Asr
/// Scheduled three days ahead and rebuilt whenever the day's log changes.
class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static Future<void>? _initializing;

  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Idempotent and safe to call concurrently: the deferred startup call
  /// and a user-triggered reschedule can race, and both must share one
  /// plugin initialization instead of running it twice.
  static Future<void> init() {
    if (!supported || _ready) return Future.value();
    return _initializing ??= _initOnce();
  }

  static Future<void> _initOnce() async {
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
      await _createChannels();
      _ready = true;
    } catch (e) {
      debugPrint('Notifications init failed: $e');
      _initializing = null; // a later call may retry instead of caching failure
    }
  }

  /// Android channels — sound lives on the channel (cannot change after
  /// creation). The lightest adhan setup: one short raw file per voice.
  ///
  /// To add a real adhan: drop `assets/audio/adhan_short.mp3` (first ~30s,
  /// mono 64 kbps ≈ 150 KB) into `android/app/src/main/res/raw/adhan_short.mp3`
  /// and set `sound: RawResourceAndroidNotificationSound('adhan_short')`.
  /// iOS needs a ≤30s .caf/.wav in Runner + DarwinNotificationDetails(sound:).
  /// Until then the channel is silent and only vibrates — zero size cost.
  static Future<void> _createChannels() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    const adhan = AndroidNotificationChannel(
      'adhan_channel',
      'الأذان',
      description: 'Adhan at prayer time',
      importance: Importance.max,
      playSound: false, // flip to true once a raw sound is bundled
      enableVibration: true,
    );
    const azkar = AndroidNotificationChannel(
      'azkar_reminders',
      'الأذكار',
      importance: Importance.defaultImportance,
    );
    const coach = AndroidNotificationChannel(
      'coach_nudges',
      'المرشد',
      importance: Importance.defaultImportance,
    );
    await android.createNotificationChannel(adhan);
    await android.createNotificationChannel(azkar);
    await android.createNotificationChannel(coach);
  }

  /// Whether notifications are currently allowed, without asking. Used to
  /// show honest on/off state instead of firing a cold OS prompt.
  static Future<bool> hasPermission() async {
    if (!supported) return true;
    await init();
    if (!_ready) return true;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.areNotificationsEnabled() ?? false;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) {
        final opts = await ios.checkPermissions();
        return opts?.isAlertEnabled ?? false;
      }
    } catch (_) {
      return false;
    }
    return true;
  }

  /// Asks the OS for permission; returns true when granted (or not needed).
  static Future<bool> requestPermission() async {
    if (!supported) return true;
    await init();
    if (!_ready) return true; // no plugin to ask (tests, unsupported device)
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) return await android.requestNotificationsPermission() ?? false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) return await ios.requestPermissions(alert: true, badge: false, sound: true) ?? false;
    return true;
  }

  /// Removes every planned reminder.
  static Future<void> cancelAll() async {
    if (!supported) return;
    await init();
    if (_ready) await _plugin.cancelAll();
  }

  static Future<void> reschedule({
    required City city,
    required ReminderPrefs prefs,
    required Set<String> loggedToday,
    required String lang,
    TodaySoFar today = const TodaySoFar(),
  }) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    final prayers = prefs.prayers, azkar = prefs.azkar;
    try {
      await _plugin.cancelAll();
      // Paused from "What's connected": silence until tomorrow, no exceptions.
      if (prefs.pausedUntil != null && prefs.pausedUntil!.isAfter(DateTime.now())) return;
      await _scheduleAiNudge();
      if (!prefs.any) return;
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

      // Prayer and azkar times are collected as they are scheduled, so the
      // governor below can treat them as already-claimed moments. One pass over
      // the three days rather than two — `PrayerSchedule.of` was about to be
      // called twice for every day, which is exactly the repeated calculation
      // the performance audit flagged.
      final reserved = <DateTime>[];
      for (var offset = 0; offset < 3; offset++) {
        final day = DateTime(now.year, now.month, now.day).add(Duration(days: offset));
        final s = PrayerSchedule.of(city, day);
        if (prayers) {
          for (final k in fardPrayers) {
            final when = s.timeOf(k)!.add(const Duration(minutes: 20));
            reserved.add(when);
            if (offset == 0 && loggedToday.contains(k)) {
              id++;
              continue;
            }
            await at(
              when,
              l10n.fmt('notifPrayerTitle', {'p': l10n.get(k)}),
              l10n.get('notifPrayerBody'),
              'prayer_reminders',
              l10n.get('prayerReminders'),
            );
          }
        }
        if (azkar) {
          final morning = s.fajr.add(const Duration(minutes: 40));
          final evening = s.asr.add(const Duration(minutes: 30));
          // Remind only about what is still missing: azkar already done
          // today gets no ping (prayer reminders already worked this way).
          if (azkarReminderNeeded(isToday: offset == 0, doneToday: today.morningAzkarDone)) {
            reserved.add(morning);
            await at(morning, l10n.get('notifMorning'), l10n.get('notifAzkarBody'), 'azkar_reminders', l10n.get('azkarReminders'));
          }
          if (azkarReminderNeeded(isToday: offset == 0, doneToday: today.eveningAzkarDone)) {
            reserved.add(evening);
            await at(evening, l10n.get('notifEvening'), l10n.get('notifAzkarBody'), 'azkar_reminders', l10n.get('azkarReminders'));
          }
        }
      }
      // Quiet hours and prioritisation, applied here rather than inside each
      // planner, so there is one place that decides whether this app is allowed
      // to speak. Both are off by default: a person who never turns quiet hours
      // on gets exactly the reminders she got before, in the same order.
      final governed = governNudges(
        planHabitNudges(prefs, now, today),
        quiet: readQuietHours(),
        reserved: reserved,
      );
      for (final n in governed.kept) {
        await _plugin.zonedSchedule(
          id: n.id,
          title: n.text.title(lang),
          body: n.text.body(lang),
          scheduledDate: tz.TZDateTime.from(n.when.toUtc(), tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: _details(n.kind, l10n),
        );
      }
    } catch (e) {
      debugPrint('Scheduling reminders failed: $e');
    }
  }

  static NotificationDetails _details(Nudge kind, AppLocalizations l10n) {
    final (channel, name) = switch (kind) {
      Nudge.water => ('water_nudges', l10n.get('waterNudge')),
      Nudge.exercise => ('exercise_nudges', l10n.get('exerciseNudge')),
      Nudge.silat => ('family_nudges', l10n.get('silatNudge')),
    };
    return NotificationDetails(
      android: AndroidNotificationDetails(channel, name, importance: Importance.defaultImportance),
      iOS: const DarwinNotificationDetails(),
    );
  }

  /// Today's message from the AI coach, if one is waiting (saved by the app).
  static Future<void> _scheduleAiNudge() async {
    try {
      final box = Hive.box('settings');
      final at = DateTime.tryParse(box.get('aiNudgeAt', defaultValue: '') as String);
      if (at == null || !at.isAfter(DateTime.now())) return;
      await _plugin.zonedSchedule(
        id: 1999,
        title: box.get('aiNudgeTitle', defaultValue: '') as String,
        body: box.get('aiNudgeBody', defaultValue: '') as String,
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails('coach_nudges', 'المرشد', importance: Importance.defaultImportance),
          iOS: DarwinNotificationDetails(),
        ),
      );
    } catch (e) {
      debugPrint('AI nudge scheduling failed: $e');
    }
  }

  /// Saves today's AI message and schedules it (survives later reschedules).
  static Future<void> setAiNudge(DateTime at, String title, String body) async {
    final box = Hive.box('settings');
    await box.putAll({'aiNudgeAt': at.toIso8601String(), 'aiNudgeTitle': title, 'aiNudgeBody': body});
    if (!supported) return;
    await init();
    if (_ready) await _scheduleAiNudge();
  }

  /// Shows one nudge right away ("try it").
  static Future<void> showNow(Nudge kind, NudgeText text, String lang) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    try {
      await _plugin.show(
        id: 999,
        title: text.title(lang),
        body: text.body(lang),
        notificationDetails: _details(kind, AppLocalizations(Locale(lang))),
      );
    } catch (e) {
      debugPrint('Test notification failed: $e');
    }
  }
}
