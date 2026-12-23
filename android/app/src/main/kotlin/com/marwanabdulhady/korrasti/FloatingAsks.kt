package com.marwanabdulhady.korrasti

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.PowerManager
import org.json.JSONArray
import org.json.JSONObject

/** One question for the user: did you pray, read, say the adhkar? */
class Ask(json: JSONObject) {
    val id: String = json.getString("id")
    val key: String = json.getString("key")
    val about: String = json.getString("about")
    /** The same question in each of the coach's tones. */
    val words: List<String> = json.getJSONArray("words").let { a -> List(a.length()) { a.getString(it) } }
    val yes: String = json.getString("yes")
    val later: String = json.getString("later")
    val together: String = json.optString("together")
    val skip: String = json.optString("skip")
    val until: Long = json.getLong("until")
    val times: List<Long> = json.getJSONArray("times").let { a -> List(a.length()) { a.getLong(it) } }
    val verses: List<String> = json.getJSONArray("verses").let { a -> List(a.length()) { a.getString(it) } }

    /** Its place in line when more than one waits: prayer always first. */
    val rank get() = when (about) {
        "prayer" -> 0
        "azkar" -> 1
        else -> 2
    }
}

/**
 * What the coach asks and when, worked out by the app for the coming days, and
 * what the user answered. The app writes the answers in the journal when it
 * next runs; until then they are kept here.
 */
object FloatingAsks {
    const val OPEN_AZKAR = "floating_azkar"
    private const val CHANNEL = "floating_asks"
    private const val NOTE_ID = 7302

    private fun prefs(context: Context): SharedPreferences = context.getSharedPreferences("floating_asks", Context.MODE_PRIVATE)

    private fun plan(context: Context): List<Ask> {
        val a = JSONArray(prefs(context).getString("asks", "[]"))
        return List(a.length()) { Ask(a.getJSONObject(it)) }
    }

    private fun map(context: Context, name: String) = JSONObject(prefs(context).getString(name, "{}") ?: "{}")

    private fun put(context: Context, name: String, id: String, value: Any) =
        prefs(context).edit().putString(name, map(context, name).put(id, value).toString()).apply()

    fun find(context: Context, id: String): Ask? = plan(context).firstOrNull { it.id == id }

    /** Questions whose time has come and that have no answer yet. */
    fun open(context: Context): List<Ask> {
        val now = System.currentTimeMillis()
        val answers = map(context, "answers")
        val closed = map(context, "closed")
        return plan(context)
            .filter { it.times.first() <= now && it.until > now && !answers.has(it.id) && !closed.has(it.id) }
            .sortedWith(compareBy({ it.rank }, { -it.times.first() }))
    }

    /** The open question that should come up by itself now, if any. */
    fun due(context: Context): Ask? = open(context).firstOrNull { isDue(it, map(context, "asked")) }

    private fun isDue(ask: Ask, asked: JSONObject): Boolean {
        val now = System.currentTimeMillis()
        val last = asked.optLong(ask.id, 0)
        // "Not yet" a moment before the next round shouldn't be asked again at once.
        return ask.times.any { it <= now && it > last } && now - last > 10 * 60_000
    }

    /** How the coach talks now: tender, caring, firm or playful, another each time it asks. */
    fun tone(context: Context): Int = prefs(context).getInt("tone", 0) % 4

    fun nextTone(context: Context) = prefs(context).edit().putInt("tone", tone(context) + 1).apply()

    fun asked(context: Context, ask: Ask) {
        put(context, "asked", ask.id, System.currentTimeMillis())
        put(context, "rounds", ask.id, rounds(context, ask) + 1)
    }

    /** How many times this one has come up already. */
    fun rounds(context: Context, ask: Ask): Int = map(context, "rounds").optInt(ask.id, 0)

    /** The next verse or hadith in turn, as a picture's name. */
    fun nextVerse(context: Context, ask: Ask): String? {
        if (ask.verses.isEmpty()) return null
        val turn = prefs(context).getInt("verse_${ask.about}", 0)
        prefs(context).edit().putInt("verse_${ask.about}", turn + 1).apply()
        return "verse_" + ask.verses[turn % ask.verses.size]
    }

    fun answer(context: Context, ask: Ask) {
        put(context, "answers", ask.id, System.currentTimeMillis())
        put(context, "shown", ask.id, "${ask.key}_${tone(context)}")
        removeNotice(context)
        FloatingCoach.tellApp("answered")
    }

    /** No more about this one today. */
    fun skip(context: Context, ask: Ask) {
        put(context, "closed", ask.id, true)
        removeNotice(context)
    }

    /** Answered on [date] but not on the drawn page yet: the names of their pictures. */
    fun notOnPage(context: Context, date: String): List<String> {
        val shown = map(context, "shown")
        return shown.keys().asSequence().filter { it.startsWith(date) }.map { "done_" + shown.getString(it) }.toList()
    }

    /** The day's page was drawn again: it has all that the app has written. */
    fun pageDrawn(context: Context) {
        val answers = map(context, "answers")
        val shown = map(context, "shown")
        val left = JSONObject()
        for (id in shown.keys()) if (answers.has(id)) left.put(id, shown.getString(id))
        prefs(context).edit().putString("shown", left.toString()).apply()
    }

    // ------------------------------------------------------- the app's side

    fun answers(context: Context): List<Map<String, Any>> {
        val answers = map(context, "answers")
        return answers.keys().asSequence().map { mapOf("id" to it, "at" to answers.getLong(it)) }.toList()
    }

    fun written(context: Context, ids: List<*>) {
        val answers = map(context, "answers")
        for (id in ids) answers.remove(id as String)
        prefs(context).edit().putString("answers", answers.toString()).apply()
    }

    fun save(context: Context, args: Map<*, *>?) {
        val edit = prefs(context).edit()
        edit.putString("asks", args?.get("asks") as? String ?: "[]").putBoolean("notices", args?.get("notices") == true).apply()
        // What was asked about old days isn't needed any more.
        val ids = plan(context).map { it.id }.toSet()
        for (name in listOf("asked", "rounds", "closed")) {
            val old = map(context, name)
            val kept = JSONObject()
            for (id in old.keys()) if (id in ids) kept.put(id, old.get(id))
            prefs(context).edit().putString(name, kept.toString()).apply()
        }
        removeNotice(context)
        setAlarm(context)
    }

    fun clear(context: Context) {
        prefs(context).edit().clear().apply()
        removeNotice(context)
        setAlarm(context)
    }

    // ----------------------------------------------------------- the clock

    /** Wakes [AskAlarm] for the next question. One alarm at a time, none when there is nothing to ask. */
    fun setAlarm(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = PendingIntent.getBroadcast(
            context, 2, Intent(context, AskAlarm::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        val now = System.currentTimeMillis()
        val answers = map(context, "answers")
        val closed = map(context, "closed")
        val next = plan(context)
            .filter { !answers.has(it.id) && !closed.has(it.id) }
            .flatMap { it.times }.filter { it > now }.minOrNull()
        if (next == null) {
            alarms.cancel(intent)
            return
        }
        val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()
        when {
            Build.VERSION.SDK_INT < Build.VERSION_CODES.M -> alarms.setExact(AlarmManager.RTC_WAKEUP, next, intent)
            exact -> alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent)
            else -> alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, intent)
        }
    }

    // ------------------------------- a notice, while the phone isn't in use

    /** Asks with a sound, on the lock screen. The same question comes up on the coach when the phone is opened. */
    fun notice(context: Context) {
        if (!prefs(context).getBoolean("notices", false)) return
        val noted = map(context, "noted")
        val ask = open(context).firstOrNull { isDue(it, map(context, "asked")) && isDue(it, noted) } ?: return
        prefs(context).edit().putString("noted", JSONObject().put(ask.id, System.currentTimeMillis()).toString()).apply()
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, FloatingCoach.word(context, "asksChannel").ifEmpty { ask.yes }, NotificationManager.IMPORTANCE_HIGH),
            )
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL)
        }
        val fixed = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        fun tap(what: String, code: Int) =
            PendingIntent.getBroadcast(context, code, Intent(context, AskAlarm::class.java).setAction(what).putExtra("id", ask.id), fixed)
        val open = Intent(context, MainActivity::class.java)
            .setAction(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        manager.notify(
            NOTE_ID,
            builder
                .setSmallIcon(R.drawable.floating_note)
                .setContentTitle(ask.words[tone(context)])
                .setContentIntent(PendingIntent.getActivity(context, 3, open, fixed))
                .setAutoCancel(true)
                .addAction(Notification.Action.Builder(null, ask.yes, tap(AskAlarm.YES, 4)).build())
                .addAction(Notification.Action.Builder(null, ask.later, tap(AskAlarm.LATER, 5)).build())
                .build(),
        )
    }

    fun removeNotice(context: Context) =
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(NOTE_ID)

    /** Remembers what the app should open. */
    fun openLater(context: Context, what: String) = prefs(context).edit().putString(OPEN_AZKAR, what).apply()

    fun takeOpen(context: Context): String? {
        val what = prefs(context).getString(OPEN_AZKAR, null) ?: return null
        prefs(context).edit().remove(OPEN_AZKAR).apply()
        return what
    }
}

/** The time to ask has come, or a button on the notice was tapped. */
class AskAlarm : BroadcastReceiver() {
    companion object {
        const val YES = "com.marwanabdulhady.korrasti.ASK_YES"
        const val LATER = "com.marwanabdulhady.korrasti.ASK_LATER"
    }

    override fun onReceive(context: Context, intent: Intent?) {
        val ask = intent?.getStringExtra("id")?.let { FloatingAsks.find(context, it) }
        when (intent?.action) {
            YES -> if (ask != null) {
                FloatingAsks.answer(context, ask)
                FloatingAsks.nextTone(context)
            }
            LATER -> {
                if (ask != null) FloatingAsks.asked(context, ask)
                FloatingAsks.nextTone(context)
                FloatingAsks.removeNotice(context)
            }
        }
        FloatingAsks.setAlarm(context)
        // Asked here and not in a moment: the phone goes back to sleep after this.
        val asleep = !(context.getSystemService(Context.POWER_SERVICE) as PowerManager).isInteractive
        if (intent?.action == null && asleep) FloatingAsks.notice(context)
        val service = FloatingCoachService.running
        if (service != null) {
            service.refresh()
        } else {
            FloatingCoach.start(context) // the phone may have closed it
            if (intent?.action == null) FloatingAsks.notice(context)
        }
    }
}
