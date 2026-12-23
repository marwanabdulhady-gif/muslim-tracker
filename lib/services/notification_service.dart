import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/cities.dart';
import '../l10n/app_localizations.dart';
import '../logic/companion.dart';
import '../logic/day_score.dart';
import '../logic/prayer_schedule.dart';
import '../logic/habit_reminders.dart';
import '../providers/preferences_provider.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Local reminders built from the offline prayer times:
///  • "Did you pray Asr?" 20 min after the adhan — only if not logged yet
///  • morning azkar 40 min after Fajr, evening azkar 30 min after Asr, until
///    they're ticked; tapping one opens the adhkar
///  • the coach's good morning and two check-ins, until answered
/// Scheduled three days ahead and rebuilt whenever the day's log changes.
class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// What the tapped notification is about: 'morning', 'talk',
  /// 'azkar_morning' or 'azkar_evening'. Whoever handles it clears it.
  static final opened = ValueNotifier<String?>(null);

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
        onDidReceiveNotificationResponse: (r) => opened.value = r.payload,
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) opened.value = launch!.notificationResponse?.payload;
      _ready = true;
    } catch (e) {
      debugPrint('Notifications init failed: $e');
    }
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
    String name = '',
    Set<Visit> metToday = const {},
    bool visits = true,
    Set<String> azkarToday = const {},
  }) async {
    if (!supported) return;
    await init();
    if (!_ready) return;
    final prayers = prefs.prayers, azkar = prefs.azkar;
    try {
      await _plugin.cancelAll();
      await _scheduleAiNudge();
      await _scheduleOnce();
      if (!prefs.any) return;
      final l10n = AppLocalizations(Locale(lang));
      final now = DateTime.now();
      var id = 100;

      Future<void> at(DateTime when, String title, String body, String channel, String channelName, [String? payload]) async {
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
          payload: payload,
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
          for (final (part, time, title) in [
            ('morning', s.fajr.add(const Duration(minutes: 40)), 'notifMorning'),
            ('evening', s.asr.add(const Duration(minutes: 30)), 'notifEvening'),
          ]) {
            if (offset == 0 && azkarToday.contains(part)) {
              id++;
              continue;
            }
            await at(time, l10n.get(title), l10n.get('notifAzkarBody'), 'azkar_reminders', l10n.get('azkarReminders'), 'azkar_$part');
          }
        }
        if (prefs.companion && visits) {
          for (final (visit, time) in planVisits(s, prefs.wakeAt)) {
            if (offset == 0 && metToday.contains(visit)) {
              id++;
              continue;
            }
            final (title, body) = invitation(visit, name: name);
            await at(time, title.of(lang), body.of(lang), 'companion', l10n.get('companionTitle'), visit == Visit.morning ? 'morning' : 'talk');
          }
        }
      }
      for (final n in planHabitNudges(prefs, now, today)) {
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

  static const _onceKey = 'coachReminders'; // ["2026-12-23T17:00:00.000|call mum"]

  /// The reminders the user asked the coach for that are still to come.
  static List<({DateTime at, String text})> onceReminders([DateTime? now]) {
    final out = <({DateTime at, String text})>[];
    for (final x in List<String>.from(Hive.box('settings').get(_onceKey, defaultValue: const <String>[]) as List)) {
      final cut = x.indexOf('|');
      final at = cut < 0 ? null : DateTime.tryParse(x.substring(0, cut));
      if (at != null && at.isAfter(now ?? DateTime.now())) out.add((at: at, text: x.substring(cut + 1)));
    }
    return out..sort((a, b) => a.at.compareTo(b.at));
  }

  /// Reminds once at [at] (survives later reschedules). At most 20 wait.
  static Future<void> remindOnce(DateTime at, String text) async {
    final all = [
      for (final r in onceReminders())
        if (r.at != at || r.text != text) r,
      (at: at, text: text),
    ]..sort((a, b) => a.at.compareTo(b.at));
    await Hive.box('settings').put(_onceKey, [for (final r in all.take(20)) '${r.at.toIso8601String()}|${r.text}']);
    if (!supported) return;
    await init();
    if (_ready) await _scheduleOnce();
  }

  static Future<void> _scheduleOnce() async {
    try {
      var id = 2000;
      for (final r in onceReminders()) {
        await _plugin.zonedSchedule(
          id: ++id,
          title: 'المرشد ⏰',
          body: r.text,
          scheduledDate: tz.TZDateTime.from(r.at.toUtc(), tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails('coach_reminders', 'تذكيرات المرشد', importance: Importance.high, priority: Priority.high),
            iOS: DarwinNotificationDetails(),
          ),
        );
      }
    } catch (e) {
      debugPrint('Coach reminders failed: $e');
    }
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
