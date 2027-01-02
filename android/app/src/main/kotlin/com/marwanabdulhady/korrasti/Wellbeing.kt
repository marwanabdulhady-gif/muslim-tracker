package com.marwanabdulhady.korrasti

import android.app.AlarmManager
import android.app.AppOpsManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.usage.UsageEvents
import android.app.usage.UsageStatsManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Process
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * When the phone was in use: only from when to when, never which app or what was on it.
 * From that the app works out sleep and time on the phone, and the coach suggests a break
 * or going to bed. Off until the user turns it on and allows "usage access" in the phone's
 * settings. Nothing here leaves the phone.
 */
object Wellbeing {
    private const val MINUTE = 60_000L
    private const val CHANNEL = "wellbeing"
    private const val NOTE_ID = 7401

    /** How often to look. The alarm doesn't wake the phone, so a phone at rest stays at rest. */
    private const val EVERY = 10 * MINUTE

    private fun prefs(context: Context): SharedPreferences = context.getSharedPreferences("wellbeing", Context.MODE_PRIVATE)

    // Screen and lock events exist since Android 9.
    private val supported get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.P

    fun attach(activity: MainActivity, messenger: BinaryMessenger) {
        val context = activity.applicationContext
        MethodChannel(messenger, "muslim_leader/wellbeing").setMethodCallHandler { call, result ->
            when (call.method) {
                "supported" -> result.success(supported)
                "allowed" -> result.success(allowed(context))
                "guideSpeaks" -> result.success(FloatingLife.speaksOfPhone(context))
                "askAccess" -> {
                    askAccess(activity)
                    result.success(null)
                }
                "spans" -> {
                    val from = (call.argument<Number>("from") ?: 0).toLong()
                    val to = (call.argument<Number>("to") ?: 0).toLong()
                    Thread {
                        val out = try {
                            if (allowed(context)) spans(context, from, to).flatMap { listOf(it.first, it.second) } else null
                        } catch (e: Exception) {
                            Log.w("Wellbeing", "not read: ${e.message}")
                            null
                        }
                        activity.runOnUiThread { result.success(out) }
                    }.start()
                }
                "plan" -> {
                    prefs(context).edit().putString("plan", call.arguments as String).apply()
                    schedule(context)
                    result.success(null)
                }
                "stop" -> {
                    stop(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    fun allowed(context: Context): Boolean {
        if (!supported) return false
        val ops = context.getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        @Suppress("DEPRECATION")
        val mode = ops.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), context.packageName)
        return mode == AppOpsManager.MODE_ALLOWED
    }

    /** The phone's page for it: this app's own if the phone has one, or the list of apps. */
    private fun askAccess(activity: MainActivity) {
        val own = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS, Uri.parse("package:${activity.packageName}"))
        for (intent in listOf(own, Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS), Intent(Settings.ACTION_SETTINGS))) {
            try {
                // Apart from the app, so its icon leads back to the app and not to this page.
                activity.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return
            } catch (e: Exception) {
                Log.w("Wellbeing", "no page: ${e.message}")
            }
        }
    }

    /**
     * From when to when the phone was open in someone's hand: screen on, and past the lock.
     * Only what was seen to begin counts: a new phone, or one that forgot its older days,
     * must not look like days without a break. So it looks further back than it was asked.
     */
    fun spans(context: Context, from: Long, to: Long): List<Pair<Long, Long>> {
        val stats = context.getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val end = minOf(to, System.currentTimeMillis())
        val events = stats.queryEvents(from - 12 * 60 * MINUTE, end) ?: return emptyList()
        val out = ArrayList<Pair<Long, Long>>()
        val event = UsageEvents.Event()
        var screen = false
        var locked = false
        var since = 0L

        fun close(at: Long) {
            if (since > 0 && at > maxOf(since, from)) out.add(maxOf(since, from) to at)
            since = 0
        }
        while (events.getNextEvent(event)) {
            val at = event.timeStamp
            when (event.eventType) {
                UsageEvents.Event.SCREEN_INTERACTIVE -> {
                    screen = true
                    if (!locked && since == 0L) since = at
                }
                UsageEvents.Event.SCREEN_NON_INTERACTIVE, UsageEvents.Event.DEVICE_SHUTDOWN -> {
                    screen = false
                    close(at)
                }
                UsageEvents.Event.KEYGUARD_SHOWN -> {
                    locked = true
                    close(at)
                }
                UsageEvents.Event.KEYGUARD_HIDDEN -> {
                    locked = false
                    if (screen && since == 0L) since = at
                }
            }
        }
        close(end)
        return out
    }

    // ------------------------------- while the app is closed

    private fun tick(context: Context) =
        PendingIntent.getBroadcast(context, 7, Intent(context, WellbeingAlarm::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

    private fun plan(context: Context): JSONObject? = prefs(context).getString("plan", null)?.let { JSONObject(it) }

    fun schedule(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val plan = plan(context)
        if (plan == null || !allowed(context) || !(plan.optBoolean("breaks") || plan.optBoolean("bed"))) return alarms.cancel(tick(context))
        alarms.set(AlarmManager.ELAPSED_REALTIME, SystemClock.elapsedRealtime() + EVERY, tick(context))
    }

    fun stop(context: Context) {
        (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(tick(context))
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(NOTE_ID)
        prefs(context).edit().clear().apply()
    }

    /** One look: has the phone been in use for long, or past the hour the user wants to sleep? */
    fun look(context: Context) {
        val plan = plan(context) ?: return
        if (!allowed(context)) return
        val now = System.currentTimeMillis()
        val spans = spans(context, now - 4 * 60 * MINUTE, now)
        val last = spans.lastOrNull() ?: return
        if (now - last.second > MINUTE || busy(context)) return

        // How long without putting it down; a glance away doesn't count as a rest.
        var since = last.first
        for (s in spans.dropLast(1).reversed()) {
            if (since - s.second >= 3 * MINUTE) break
            since = s.first
        }
        val inUse = now - since

        val p = prefs(context)
        val nights = plan.optJSONArray("nights") ?: JSONArray()
        for (i in 0 until nights.length()) {
            val night = nights.getJSONArray(i)
            if (now < night.getLong(0) || now >= night.getLong(1)) continue
            // The night is for sleeping: no talk of short breaks.
            if (!plan.optBoolean("bed") || inUse < 5 * MINUTE) return
            val said = if (p.getLong("night", 0) == night.getLong(0)) p.getInt("nightSaid", 0) else 0
            if (said >= 3 || now - p.getLong("at", 0) < 30 * MINUTE || FloatingLife.saidWithin(context, 30 * MINUTE)) return
            p.edit().putLong("night", night.getLong(0)).putInt("nightSaid", said + 1).putLong("at", now).apply()
            return say(context, plan, "bedLines", said, now)
        }

        // The coach over other apps asks about this itself: one voice is enough.
        if (FloatingLife.speaksOfPhone(context)) return
        if (!plan.optBoolean("breaks") || inUse < plan.optInt("limit", 45) * MINUTE) return
        val today = FloatingCoach.today()
        val said = if (p.getString("day", "") == today) p.getInt("daySaid", 0) else 0
        if (said >= 4 || now - p.getLong("at", 0) < 60 * MINUTE) return
        p.edit().putString("day", today).putInt("daySaid", said + 1).putLong("at", now).apply()
        say(context, plan, "breakLines", said, now)
    }

    /** A note was shown within [span]. */
    fun saidWithin(context: Context, span: Long): Boolean = System.currentTimeMillis() - prefs(context).getLong("at", 0) in 0 until span

    /** On a call: not the time to talk. */
    private fun busy(context: Context): Boolean =
        (context.getSystemService(Context.AUDIO_SERVICE) as AudioManager).mode != AudioManager.MODE_NORMAL

    /** Tender first, firmer each time; after a hard day it stays kind. */
    private fun say(context: Context, plan: JSONObject, lines: String, said: Int, now: Long) {
        val all = plan.getJSONArray(lines)
        val tone = said.coerceAtMost(if (plan.optLong("gentleUntil") > now) 1 else 3).coerceAtMost(all.length() - 1)
        val line = all.getJSONArray(tone)
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        manager.createNotificationChannel(NotificationChannel(CHANNEL, plan.optString("channel"), NotificationManager.IMPORTANCE_HIGH))
        val open = Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        manager.notify(
            NOTE_ID,
            Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.floating_note)
                .setContentTitle(line.getString(0))
                .setContentText(line.getString(1))
                .setStyle(Notification.BigTextStyle().bigText(line.getString(1)))
                .setContentIntent(PendingIntent.getActivity(context, 8, open, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT))
                .setTimeoutAfter(30 * MINUTE)
                .setAutoCancel(true)
                .build(),
        )
    }
}

/** Looks every now and then, and starts again after a restart or an update. */
class WellbeingAlarm : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val wait = goAsync()
        Thread {
            try {
                if (intent.action == null) Wellbeing.look(context)
            } catch (e: Exception) {
                Log.w("Wellbeing", "look failed", e)
            } finally {
                Wellbeing.schedule(context)
                wait.finish()
            }
        }.start()
    }
}
