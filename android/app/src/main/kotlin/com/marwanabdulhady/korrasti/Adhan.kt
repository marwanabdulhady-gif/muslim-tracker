package com.marwanabdulhady.korrasti

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.drawable.Icon
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.File

/**
 * The adhans to come, worked out by the app for the weeks ahead and kept here so
 * they sound with the app closed. Only the next one is handed to the phone's
 * alarm clock; each sets up the one after it.
 */
object Adhan {
    const val RING = "korrasti.adhan.RING"
    const val STOP = "korrasti.adhan.STOP"
    const val EXTRA = "adhan"
    const val NOTE_ID = 2450
    private const val TAG = "Adhan"

    /** Later than this it's no longer a call to prayer, only a note. */
    private const val LATE_MS = 3 * 60_000L
    private const val PLAN = "plan"
    private const val TRIAL = "trial"
    private const val PLAYING = "adhan_sound"
    private const val QUIET = "adhan_note"

    /** The prayer whose adhan is sounding now. */
    var sounding: String? = null
        set(value) {
            field = value
            Handler(Looper.getMainLooper()).post { onSounding?.invoke(value) }
        }
    var onSounding: ((String?) -> Unit)? = null

    private fun prefs(c: Context) = c.getSharedPreferences("adhan", Context.MODE_PRIVATE)

    fun ownFile(c: Context, slot: String) = File(c.filesDir, if (slot == "fajr") "adhan_own_fajr" else "adhan_own")

    fun save(c: Context, plan: String) {
        prefs(c).edit().putString(PLAN, plan).commit()
        armNext(c)
    }

    /** One adhan a minute from now, to hear how it comes with the app closed. */
    fun saveTrial(c: Context, call: String) {
        prefs(c).edit().putString(TRIAL, call).commit()
        armNext(c)
    }

    fun plan(c: Context): JSONObject = try {
        JSONObject(prefs(c).getString(PLAN, null) ?: "{}")
    } catch (e: Exception) {
        JSONObject()
    }

    private fun calls(c: Context): List<JSONObject> {
        val list = plan(c).optJSONArray("calls") ?: JSONArray()
        val all = (0 until list.length()).map { list.getJSONObject(it) }.toMutableList()
        prefs(c).getString(TRIAL, null)?.let {
            try {
                all.add(JSONObject(it))
            } catch (e: Exception) {
                Log.w(TAG, "trial", e)
            }
        }
        return all.sortedBy { it.getLong("at") }
    }

    /** Older phones have none of what this needs; they keep the silent note. */
    val works = Build.VERSION.SDK_INT >= Build.VERSION_CODES.O

    fun canBeOnTime(c: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.S || c.getSystemService(AlarmManager::class.java).canScheduleExactAlarms()

    private fun open(c: Context, key: String?): PendingIntent = PendingIntent.getActivity(
        c, if (key == null) 2453 else 2451,
        Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP).putExtra(EXTRA, key),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
    )

    fun armNext(c: Context, after: Long = System.currentTimeMillis()) {
        if (!works) return
        val alarms = c.getSystemService(AlarmManager::class.java)
        val next = calls(c).firstOrNull { it.getLong("at") > after }
        val ring = PendingIntent.getBroadcast(
            c, 2450,
            Intent(c, AdhanReceiver::class.java).setAction(RING).putExtra("at", next?.getLong("at") ?: 0L),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        alarms.cancel(ring)
        if (next == null) return
        val at = next.getLong("at")
        try {
            if (canBeOnTime(c)) {
                // The only kind of alarm a sleeping phone doesn't put off.
                alarms.setAlarmClock(AlarmManager.AlarmClockInfo(at, open(c, null)), ring)
                return
            }
        } catch (e: SecurityException) {
            Log.w(TAG, "exact alarm refused", e)
        }
        alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, ring)
    }

    fun ring(c: Context, at: Long) {
        val call = calls(c).firstOrNull { it.getLong("at") == at }
        Log.i(TAG, "ring ${call?.optString("key")}, late by ${System.currentTimeMillis() - at} ms")
        armNext(c, maxOf(at, System.currentTimeMillis()))
        if (call == null || !c.getSystemService(NotificationManager::class.java).areNotificationsEnabled()) return
        channels(c)
        if (System.currentTimeMillis() - at <= LATE_MS && mayBeHeard(c)) {
            try {
                c.startForegroundService(Intent(c, AdhanService::class.java).putExtra("call", call.toString()))
                return
            } catch (e: Exception) {
                Log.w(TAG, "could not start", e)
            }
        }
        c.getSystemService(NotificationManager::class.java).notify(NOTE_ID, note(c, call, false))
    }

    /** Not over a phone call, and not on a silenced phone unless that was asked for. */
    private fun mayBeHeard(c: Context): Boolean {
        val audio = c.getSystemService(AudioManager::class.java)
        if (audio.mode != AudioManager.MODE_NORMAL) return false
        if (plan(c).optBoolean("evenSilent")) return true
        val filter = c.getSystemService(NotificationManager::class.java).currentInterruptionFilter
        return audio.ringerMode == AudioManager.RINGER_MODE_NORMAL && filter <= NotificationManager.INTERRUPTION_FILTER_ALL
    }

    private fun channels(c: Context) {
        val manager = c.getSystemService(NotificationManager::class.java)
        val name = plan(c).optString("channel", "Adhan")
        // Both silent: the adhan itself is played by the service, where it can be stopped.
        for ((id, importance) in listOf(PLAYING to NotificationManager.IMPORTANCE_HIGH, QUIET to NotificationManager.IMPORTANCE_DEFAULT)) {
            manager.createNotificationChannel(NotificationChannel(id, if (id == PLAYING) name else "$name · 🔕", importance).apply {
                setSound(null, null)
                enableVibration(false)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            })
        }
    }

    fun note(c: Context, call: JSONObject, playing: Boolean): Notification {
        val stop = PendingIntent.getBroadcast(
            c, 2452, Intent(c, AdhanReceiver::class.java).setAction(STOP), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val b = Notification.Builder(c, if (playing) PLAYING else QUIET)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(call.optString("title"))
            .setContentText(call.optString("body"))
            .setContentIntent(open(c, call.optString("key")))
            .setAutoCancel(!playing)
            .setWhen(call.getLong("at"))
            .setShowWhen(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (playing) {
            b.setCategory(Notification.CATEGORY_ALARM)
                .setOngoing(true)
                .setDeleteIntent(stop) // swiped away: that means stop too
                .addAction(Notification.Action.Builder(null as Icon?, plan(c).optString("stop", "Stop"), stop).build())
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) b.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return b.build()
    }

    /** The user's file, ready to start, or null if it can't be played. */
    fun player(c: Context, slot: String): MediaPlayer? {
        val p = MediaPlayer()
        return try {
            p.setAudioAttributes(sound)
            p.setDataSource(ownFile(c, slot).path)
            p.prepare()
            p
        } catch (e: Exception) {
            Log.w(TAG, "can't play the file", e)
            p.release()
            null
        }
    }

    /** On the alarm volume: the only sound a closed app may start by itself. */
    val sound: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
        .build()

    fun stop(c: Context) {
        c.stopService(Intent(c, AdhanService::class.java))
    }
}

class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Adhan.RING -> Adhan.ring(context, intent.getLongExtra("at", 0L))
            Adhan.STOP -> Adhan.stop(context)
            // Restarted, updated, clock changed, or allowed to be on time.
            else -> Adhan.armNext(context)
        }
    }
}

/** Plays one adhan, rising gently, until it ends or is stopped. */
class AdhanService : Service() {
    private var player: MediaPlayer? = null
    private var focus: AudioFocusRequest? = null
    private var call: JSONObject? = null
    private var ended = false
    private val main = Handler(Looper.getMainLooper())
    private var startedAt = 0L

    /** A volume button silences it where the phone sends it here. Not all do, least of all with the
     *  screen off, so the app only promises the Stop button on the note. */
    private var buttons: MediaSession? = null

    /** The same, for phones that change the volume themselves without asking the session. */
    private val volumeKeys = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            val now = i.getIntExtra("android.media.EXTRA_VOLUME_STREAM_VALUE", -1)
            val before = i.getIntExtra("android.media.EXTRA_PREV_VOLUME_STREAM_VALUE", -1)
            if (now != before && SystemClock.elapsedRealtime() - startedAt > 1000) stopSelf()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val c = JSONObject(intent?.getStringExtra("call") ?: "{\"at\":0}")
        release()
        call = c
        ended = false
        val note = Adhan.note(this, c, true)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(Adhan.NOTE_ID, note, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(Adhan.NOTE_ID, note)
        }
        val p = Adhan.player(this, c.optString("file"))
        val audio = getSystemService(AudioManager::class.java)
        val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
            .setAudioAttributes(Adhan.sound)
            // A call came in, or something else started playing. A message's short
            // ping (CAN_DUCK) only lowers it for a moment, which the phone does itself.
            .setOnAudioFocusChangeListener({
                Log.i("Adhan", "focus $it")
                if (it == AudioManager.AUDIOFOCUS_LOSS || it == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
                    ended = true // cut short by the phone, not the user: the note stays
                    stopSelf()
                }
            }, main)
            .build()
        if (p == null) {
            ended = true // unheard, so at least the note stays
            stopSelf()
            return START_NOT_STICKY
        }
        // Not granted is no reason for silence: calls were ruled out before this.
        audio.requestAudioFocus(request)
        focus = request
        player = p
        p.setWakeMode(this, PowerManager.PARTIAL_WAKE_LOCK)
        p.setOnCompletionListener {
            ended = true
            stopSelf()
        }
        p.setOnErrorListener { _, _, _ ->
            stopSelf()
            true
        }
        p.setVolume(0f, 0f)
        p.start()
        startedAt = SystemClock.elapsedRealtime()
        rise(p, Adhan.plan(this).optDouble("volume", 0.5).toFloat(), 1)
        val filter = IntentFilter("android.media.VOLUME_CHANGED_ACTION")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(volumeKeys, filter, RECEIVER_EXPORTED)
        } else {
            registerReceiver(volumeKeys, filter)
        }
        buttons = MediaSession(this, "adhan").apply {
            // Without a callback the volume buttons never arrive. A headset's button stops it too.
            setCallback(object : MediaSession.Callback() {
                override fun onPause() = stopSelf()
                override fun onStop() = stopSelf()
            }, main)
            setPlaybackToRemote(object : VolumeProvider(VolumeProvider.VOLUME_CONTROL_RELATIVE, 2, 1) {
                override fun onAdjustVolume(direction: Int) {
                    if (direction != 0) stopSelf()
                }
            })
            setPlaybackState(PlaybackState.Builder().setActions(PlaybackState.ACTION_PAUSE or PlaybackState.ACTION_PLAY_PAUSE or PlaybackState.ACTION_STOP).setState(PlaybackState.STATE_PLAYING, 0L, 1f).build())
            isActive = true
        }
        Adhan.sounding = c.optString("key")
        return START_NOT_STICKY
    }

    /** From nothing to its volume in three seconds. */
    private fun rise(p: MediaPlayer, to: Float, step: Int) {
        if (player !== p) return
        p.setVolume(to * step / 30, to * step / 30)
        if (step < 30) main.postDelayed({ rise(p, to, step + 1) }, 100)
    }

    private fun release() {
        main.removeCallbacksAndMessages(null)
        val p = player ?: return
        player = null
        p.release()
        focus?.let { getSystemService(AudioManager::class.java).abandonAudioFocusRequest(it) }
        focus = null
        buttons?.release()
        buttons = null
        unregisterReceiver(volumeKeys)
    }

    override fun onDestroy() {
        release()
        Adhan.sounding = null
        stopForeground(STOP_FOREGROUND_REMOVE)
        // Heard to the end: the note stays, for whoever was away from the phone.
        call?.takeIf { ended }?.let { getSystemService(NotificationManager::class.java).notify(Adhan.NOTE_ID, Adhan.note(this, it, false)) }
        super.onDestroy()
    }
}
