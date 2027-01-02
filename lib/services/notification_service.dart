import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../data/cities.dart';
import '../data/habit_pack.dart' show anyHabit, anyHabitLine;
import '../l10n/app_localizations.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../logic/coach_tone.dart';
import '../logic/companion.dart';
import '../logic/day_score.dart';
import '../logic/prayer_rest.dart';
import '../logic/prayer_schedule.dart';
import '../logic/reminder_plan.dart';
import '../logic/habit_reminders.dart';
import '../logic/seasonal_resolver.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/preferences_provider.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// A small habit to remind of. [call] is null when it isn't named on a locked
/// phone.
typedef HabitCall = ({String id, Say? call, int from});

typedef _Schedule = Future<void> Function({
  required int id,
  required String? title,
  required String? body,
  required tz.TZDateTime scheduledDate,
  required AndroidScheduleMode androidScheduleMode,
  required NotificationDetails notificationDetails,
  String? payload,
});

/// Local reminders built from the offline prayer times:
///  • "Did you pray Asr?" 20 min after the adhan — only if not logged yet
///  • morning azkar 40 min after Fajr, evening azkar 30 min after Asr, sleep
///    azkar at bedtime, until they're ticked; tapping one opens the adhkar
///  • both grow firmer when the same one keeps being left, and a prayer then
///    gets one more call 25 min before its time ends (not Isha)
///  • the coach's messages through the day, as many as the user chose
/// Scheduled three days ahead and rebuilt whenever the day's log changes.
class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static final _plan = ReminderPlan(clear: _plugin.cancelAll, cancel: (id) => _plugin.cancel(id: id));

  /// What the tapped notification is about: 'morning', 'talk', 'step:' and a
  /// suggestion's id, 'azkar_morning', 'azkar_evening', 'azkar_sleep', or [less] when its
  /// "talk to me less" button was tapped. Whoever handles it clears it.
  static final opened = ValueNotifier<String?>(null);

  static const less = 'less';

  static bool get supported => !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// Hears taps, and what the app was opened by. Part of the app's opening, so
  /// it does no more than that: see [_settle].
  static Future<void> init() => _ready ? Future.value() : _starting ??= _init().whenComplete(() => _starting = null);
  static Future<void>? _starting;

  static Future<void> _init() async {
    if (!supported) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => opened.value = _about(r),
      );
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) opened.value = _about(launch!.notificationResponse);
      _ready = true;
    } catch (e) {
      debugPrint('Notifications init failed: $e');
    }
  }

  /// What has to be there before anything is planned or asked for: [init], the
  /// time zones and the channels. Nobody waits for it when the app opens.
  static Future<void> _settle() async {
    await init();
    if (!_ready || _settled) return;
    try {
      tzdata.initializeTimeZones();
      await _createChannels();
      _settled = true;
    } catch (e) {
      debugPrint('Notification channels failed: $e');
    }
  }
  static bool _settled = false;

  static String? _about(NotificationResponse? r) => r?.actionId == less ? less : r?.payload;
  /// The adhan with sound is not here: see Adhan (services/adhan.dart).
  static Future<void> _createChannels() async {
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) return;
    const adhan = AndroidNotificationChannel(
      'adhan_channel',
      'الأذان',
      description: 'Adhan at prayer time',
      importance: Importance.max,
      playSound: false,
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

  /// Asks the OS for permission; returns true when granted (or not needed).
  static Future<bool> requestPermission() async {
    if (!supported) return true;
    await _settle();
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
    await _settle();
    if (_ready) await _plan.empty();
  }

  static Future<void> reschedule({
    required City city,
    required ReminderPrefs prefs,
    required Set<String> loggedToday,
    required String lang,
    TodaySoFar today = const TodaySoFar(),
    String name = '',
    UserRole role = UserRole.adultMale,
    Set<String>? habits,
    DailyEntry? page,
    List<DailyEntry> history = const [],
    bool gentle = false,
    bool resting = false,
    Set<Visit> metToday = const {},
    Set<String> azkarToday = const {},
    bool floatingAsks = false,
    PrayerRest? rest,
    List<DateTime> meetings = const [],
    List<HabitCall> mine = const [],
    int? beforeHome,
    Set<DateTime> hifzAt = const {},
    int hijriOffset = 0,
    Set<String> lightDays = const {},
    Set<String> adhanFor = const {}, // these are called out loud: no second note
  }) async {
    if (!supported) return;
    await _settle();
    if (!_ready) return;
    // The coach over other apps asks about these itself.
    final prayers = prefs.prayers && !floatingAsks && !resting, her = role == UserRole.adultFemale;
    // Nobody is told to drink while they're fasting.
    bool isFast(DateTime t) {
      if (role == UserRole.child || resting || (rest?.covers(t) ?? false)) return false;
      final s = PrayerSchedule.of(city, t);
      return SeasonalResolver.isFastingTime(t, fajr: s.fajr, maghrib: s.maghrib, offsetDays: hijriOffset);
    }

    final wanted = <int, PlannedReminder>{};
    Future<void> plan({
      required int id,
      required String? title,
      required String? body,
      required tz.TZDateTime scheduledDate,
      required AndroidScheduleMode androidScheduleMode,
      required NotificationDetails notificationDetails,
      String? payload,
    }) async {
      final android = notificationDetails.android;
      wanted[id] = (
        same: [title, body, scheduledDate.millisecondsSinceEpoch, androidScheduleMode.name, payload, android?.channelId, android?.channelName, for (final a in android?.actions ?? const <AndroidNotificationAction>[]) a.title].join('\n'),
        set: () => _plugin.zonedSchedule(
              id: id,
              title: title,
              body: body,
              scheduledDate: scheduledDate,
              androidScheduleMode: androidScheduleMode,
              notificationDetails: notificationDetails,
              payload: payload,
            ),
      );
    }

    try {
      await _scheduleAiNudge(plan);
      await _scheduleOnce(plan);
      final l10n = AppLocalizations(Locale(lang));
      final now = DateTime.now();
      // An hour before. Who and where stay off the lock screen.
      final soon = [for (final m in meetings) m.subtract(const Duration(hours: 1))].where((t) => t.isAfter(now)).take(20);
      for (final (i, t) in soon.indexed) {
        await plan(
          id: 2100 + i,
          title: l10n.get('meetSoon'),
          body: l10n.get('meetSoonBody', her: her),
          scheduledDate: tz.TZDateTime.from(t.toUtc(), tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails('meetings', l10n.get('meetings'), importance: Importance.high, priority: Priority.high),
            iOS: const DarwinNotificationDetails(),
          ),
          payload: 'meeting',
        );
      }
      final from = DateTime(now.year, now.month, now.day);
      Future<void> small(int id, DateTime when, String title, String body, String channel, String channelName, String opens) async {
        if (!when.isAfter(now)) return;
        await plan(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(when.toUtc(), tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(channel, channelName, importance: Importance.defaultImportance),
            iOS: const DarwinNotificationDetails(),
          ),
          payload: opens,
        );
      }

      for (final (i, t) in hifzAt.take(3).indexed) {
        await small(2420 + i, t, l10n.get('hzNotif'), l10n.get('hzNotifBody', her: her), 'hifz', l10n.get('hzTitle'), 'hifz');
      }

      bool isLight(int offset) => role != UserRole.child && lightDays.contains(dayKey(DateTime(now.year, now.month, now.day + offset)));

      for (var offset = 0; offset < 3; offset++) {
        // Says only that it's her own time: nothing about whom it's before.
        if (beforeHome != null) {
          await small(2200 + offset, DateTime(now.year, now.month, now.day + offset, 0, beforeHome), l10n.get('usNotif'), l10n.get('usNotifBody'),
              'quiet_time', l10n.get('usNotifChannel'), 'us');
        }
        for (final (i, h) in mine.take(33).indexed) {
          if (isLight(offset)) break; // they wait too
          if (offset == 0 && page?.roleSpecificTasks[h.id] == true) continue;
          final day = DateTime(now.year, now.month, now.day + offset);
          final tone = toneFor(h.id, missesAhead(h.id, day, from, (d) => isSameDay(d, now) ? page : HistoryRepo.onDay(history, d)),
              gentle: gentle && offset == 0, her: her);
          final nudge = nudgeFor(h.id, tone);
          await small(
            2300 + offset * 33 + i,
            DateTime(now.year, now.month, now.day + offset, 0, h.from),
            (nudge?.$1.named(name) ?? h.call ?? anyHabit).of(lang, her: her),
            (nudge == null ? anyHabitLine : h.call ?? nudge.$2).of(lang, her: her),
            'small_habits',
            l10n.get('myPack'),
            'step:${h.id}',
          );
        }
      }
      if (!prefs.any) return;
      var id = 100;

      Future<void> at(DateTime when, String title, String body, String channel, String channelName, [String? payload, String? lessLabel]) async {
        id++;
        if (!when.isAfter(now)) return;
        await plan(
          id: id,
          title: title,
          body: body,
          scheduledDate: tz.TZDateTime.from(when.toUtc(), tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channel,
              channelName,
              importance: Importance.high,
              priority: Priority.high,
              actions: lessLabel == null ? null : [AndroidNotificationAction(less, lessLabel, showsUserInterface: true)],
            ),
            iOS: const DarwinNotificationDetails(),
          ),
          payload: payload,
        );
      }

      final first = DateTime(now.year, now.month, now.day);
      DailyEntry? pageOf(DateTime d) => rest?.covers(d) ?? false
          ? null
          : isSameDay(d, now) ? page : HistoryRepo.onDay(history, d);

      for (var offset = 0; offset < 3; offset++) {
        final day = DateTime(now.year, now.month, now.day + offset);
        final light = isLight(offset), kind = light || (gentle && offset == 0);
        CoachTone toneOf(String step) => role == UserRole.child
            ? CoachTone.tender
            : toneFor(step, missesAhead(step, day, first, pageOf), gentle: kind, her: her);
        final s = PrayerSchedule.of(city, day);
        final off = resting || (rest?.covers(day) ?? false);
        if (prefs.prayerTime && !off) {
          for (final (i, (k, t)) in prayersComingIn(s, now, offset == 0 ? loggedToday : const {}).indexed) {
            if (adhanFor.contains(k)) continue;
            await plan(
              id: 2400 + offset * 5 + i,
              title: l10n.fmt('prayerInTitle', {'p': l10n.get(k)}),
              body: l10n.fmt('prayerInBody', {'t': DateFormat('h:mm a', lang).format(t)}),
              scheduledDate: tz.TZDateTime.from(t.toUtc(), tz.UTC),
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              notificationDetails: NotificationDetails(
                android: AndroidNotificationDetails('adhan_channel', l10n.get('prayerTimeNotice'),
                    importance: Importance.max, priority: Priority.high, playSound: false),
                iOS: const DarwinNotificationDetails(presentSound: false),
              ),
              payload: 'adhan:$k',
            );
          }
        }
        if (prayers && !off) {
          for (final k in fardPrayers) {
            if (offset == 0 && loggedToday.contains(k)) {
              id++;
              continue;
            }
            final tone = toneOf('prayer_$k');
            String title(CoachNudge n) => n.$1.named(name).of(lang, her: her).replaceAll('{p}', l10n.get(k));
            final nudge = nudgeFor('prayer_$k', tone);
            await at(
              s.timeOf(k)!.add(const Duration(minutes: 20)),
              nudge == null ? l10n.fmt('notifPrayerTitle', {'p': l10n.get(k)}, her: her) : title(nudge),
              nudge == null ? l10n.get('notifPrayerBody', her: her) : nudge.$2.of(lang, her: her),
              'prayer_reminders',
              l10n.get('prayerReminders'),
            );
            // Isha's time runs through the night: nobody is woken for it.
            if (lastCall(tone) case final last? when k != 'isha') {
              await at(s.windowOf(k)!.$2.subtract(const Duration(minutes: 25)), title(last), last.$2.of(lang, her: her), 'prayer_reminders',
                  l10n.get('prayerReminders'));
            }
          }
        }
        if (prefs.azkar) {
          for (final (part, step, time, title) in [
            ('morning', 'azkar_am', s.fajr.add(const Duration(minutes: 40)), 'notifMorning'),
            ('evening', 'azkar_pm', s.asr.add(const Duration(minutes: 30)), 'notifEvening'),
            ('sleep', 'azkar_sleep', s.bedtime, 'notifSleep'),
          ]) {
            // The coach over other apps doesn't ask about the sleep adhkar.
            if ((floatingAsks && part != 'sleep') || (offset == 0 && azkarToday.contains(part))) {
              id++;
              continue;
            }
            final nudge = nudgeFor(step, toneOf(step));
            await at(time, nudge?.$1.named(name).of(lang, her: her) ?? l10n.get(title), nudge?.$2.of(lang, her: her) ?? l10n.get('notifAzkarBody'), 'azkar_reminders', l10n.get('azkarReminders'), 'azkar_$part');
          }
        }
        if (prefs.companion && role != UserRole.child) {
          final touches = planTouches(
            schedule: s,
            wakeAt: prefs.wakeAt,
            level: light ? TalkLevel.little : prefs.talk,
            today: (offset == 0 ? page : null) ?? DailyEntry.createDefault(''),
            role: role,
            habits: habits,
            met: offset == 0 ? metToday : const {},
            quiet: {
              if (prefs.azkar || floatingAsks) ...['azkar_am', 'azkar_pm'],
              if (prefs.azkar) 'azkar_sleep',
              if (prefs.water || isFast(s.dhuhr)) 'water',
              if (floatingAsks || off || light) 'quran',
              if (light) ...['task_set', 'task_done'],
            },
            name: name,
            toneOf: toneOf,
            gentle: kind,
          );
          for (final t in touches) {
            // The user is here now: nothing to add for a while.
            if (t.at.isBefore(now.add(const Duration(minutes: 20)))) continue;
            await at(t.at, t.title.of(lang, her: her), t.body.of(lang, her: her), 'companion', l10n.get('companionTitle'), t.opens,
                l10n.get('companionLess', her: her));
          }
        }
      }
      for (final n in planHabitNudges(prefs, now, today)) {
        if (n.kind == Nudge.water && isFast(n.when)) continue;
        if (role != UserRole.child && lightDays.contains(dayKey(n.when))) continue;
        await plan(
          id: n.id,
          title: n.text.title(lang, her: her),
          body: n.text.body(lang, her: her),
          scheduledDate: tz.TZDateTime.from(n.when.toUtc(), tz.UTC),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: _details(n.kind, l10n),
        );
      }
    } catch (e) {
      debugPrint('Planning reminders failed: $e');
    } finally {
      await _plan.become(wanted).catchError((Object e) => debugPrint('Scheduling reminders failed: $e'));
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
  static Future<void> _scheduleAiNudge(_Schedule schedule) async {
    try {
      final box = Hive.box('settings');
      if (box.get('remindCompanion') == true) return; // the coach already talks through the day
      final at = DateTime.tryParse(box.get('aiNudgeAt', defaultValue: '') as String);
      if (at == null || !at.isAfter(DateTime.now())) return;
      await schedule(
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
    await _settle();
    if (!_ready) return;
    await _scheduleAiNudge(_plugin.zonedSchedule);
    _plan.add(1999);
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
    await _settle();
    if (!_ready) return;
    await _scheduleOnce(_plugin.zonedSchedule);
    for (var i = 1; i <= onceReminders().length; i++) {
      _plan.add(2000 + i);
    }
  }

  static Future<void> _scheduleOnce(_Schedule schedule) async {
    try {
      var id = 2000;
      for (final r in onceReminders()) {
        await schedule(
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
  static Future<void> showNow(Nudge kind, NudgeText text, String lang, {bool her = false}) async {
    if (!supported) return;
    await _settle();
    if (!_ready) return;
    try {
      await _plugin.show(
        id: 999,
        title: text.title(lang, her: her),
        body: text.body(lang, her: her),
        notificationDetails: _details(kind, AppLocalizations(Locale(lang))),
      );
    } catch (e) {
      debugPrint('Test notification failed: $e');
    }
  }
}
