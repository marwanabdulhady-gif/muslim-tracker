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
import java.util.Calendar

/** One question for the user: did you pray, read, say the adhkar? */
class Ask(json: JSONObject) {
    val id: String = json.getString("id")
    val key: String = json.getString("key")
    val about: String = json.getString("about")
    /** The same question from tender to firm; for a prayer, then for its last minutes. */
    val words: List<String> = json.getJSONArray("words").let { a -> List(a.length()) { a.getString(it) } }
    val yes: String = json.getString("yes")
    val later: String = json.getString("later")
    val together: String = json.optString("together")
    val skip: String = json.optString("skip")
    val until: Long = json.getLong("until")
    val times: List<Long> = json.getJSONArray("times").let { a -> List(a.length()) { a.getLong(it) } }
    /** When it may be answered: for a prayer, when its time begins. */
    val from: Long = json.optLong("from", times.first())
    /** Another question that had to go by without an answer first. */
    val after: String = json.optString("after")
    val warnings: List<String> = json.getJSONArray("warnings").let { a -> List(a.length()) { a.getString(it) } }
    val verses: List<String> = json.getJSONArray("verses").let { a -> List(a.length()) { a.getString(it) } }

    /** Its place in line when more than one waits: prayer always first. */
    val rank get() = when (about) {
        "prayer" -> 0
        "azkar" -> 1
        "quran" -> 2
        else -> 3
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
    private const val SPEAKS_EVERY = 3 * 3_600_000L // outside the prayers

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
        val wrote = map(context, "wrote")
        return plan(context)
            .filter { it.from <= now && it.until > now && !answers.has(it.id) && !closed.has(it.id) && !resting(context, it) }
            .filter { now - wrote.optLong(it.id, 0) !in 0..60_000 } // the app has it, and sends a new plan in a moment
            .filter { it.after.isEmpty() || !answers.has(it.after) && !closed.has(it.after) }
            .sortedWith(compareBy({ it.rank }, { -it.times.first() }))
    }

    /** The open question that should come up by itself now, if any. */
    fun due(context: Context): Ask? {
        settle(context)
        if (isQuiet(context) || isPraying(context) && open(context).none { FloatingMoment.isEnding(it) }) return null
        return open(context).firstOrNull { isDue(context, it, map(context, "asked"), map(context, "soon")) }
    }

    private fun isDue(context: Context, ask: Ask, asked: JSONObject, soon: JSONObject): Boolean {
        val now = System.currentTimeMillis()
        val last = asked.optLong(ask.id, 0)
        // "In 5 minutes" is that, whatever the plan says.
        val promised = soon.optLong(ask.id, 0)
        if (promised > last) return promised <= now
        // Outside the prayers it speaks once in 3 hours at most.
        if (ask.about != "prayer" && ask.about != "late" && now - prefs(context).getLong("spoke", 0) < SPEAKS_EVERY) return false
        // Once when the prayer is called.
        if (FloatingMoment.isFresh(ask) && last < ask.from) return true
        // "Not yet" a moment before the next round shouldn't be asked again at once.
        return ask.times.any { it <= now && it > last } && now - last > 10 * 60_000
    }

    /**
     * How firmly to ask: 0 tender, 1 caring, 2 playful, 3 firm. It grows each time the
     * same thing is put off, and starts higher after prayers that were asked about and
     * missed. A "yes" takes it back to tender.
     *
     * A prayer that offers "not today" may be off for a reason she needn't explain, so
     * there silence never makes the coach firmer; only her own "not yet" does.
     */
    fun tone(context: Context, ask: Ask): Int {
        val prayer = ask.about == "prayer"
        if (ask.about == "late") return 0
        val put = if (prayer && ask.skip.isNotEmpty()) {
            map(context, "laters").optInt(ask.id, 0)
        } else {
            rounds(context, ask) + if (prayer) minOf(prefs(context).getInt("missed", 0), 2) else 0
        }
        return put.coerceAtMost(if (prefs(context).getBoolean("gentle", false)) 1 else 3)
    }

    fun mayPress(context: Context, ask: Ask) =
        !(ask.skip.isNotEmpty() && tone(context, ask) == 0) && !prefs(context).getBoolean("gentle", false)

    /** Which of its lines to ask with now. */
    fun line(context: Context, ask: Ask): Int {
        val turn = prefs(context).getInt("turn", 0)
        if (ask.words.size < 10) return tone(context, ask)
        return (if (FloatingMoment.isUrgent(context, ask)) 4 else tone(context, ask)) * 2 + turn % 2
    }

    /** Counts the prayers that were asked about and whose time went by without an answer. */
    private fun settle(context: Context) {
        val now = System.currentTimeMillis()
        val counted = map(context, "counted")
        val answers = map(context, "answers")
        val closed = map(context, "closed")
        var missed = prefs(context).getInt("missed", 0)
        for (ask in plan(context)) {
            if (ask.about != "prayer" || ask.until > now || rounds(context, ask) == 0) continue
            if (counted.has(ask.id) || answers.has(ask.id) || closed.has(ask.id)) continue
            counted.put(ask.id, true)
            missed++
        }
        prefs(context).edit().putInt("missed", missed).putString("counted", counted.toString()).apply()
    }

    fun asked(context: Context, ask: Ask) {
        val now = System.currentTimeMillis()
        // The call to prayer is an invitation; asking begins after it.
        val again = now - map(context, "asked").optLong(ask.id, 0) > 10 * 60_000 && !FloatingMoment.isFresh(ask)
        put(context, "asked", ask.id, now)
        if (ask.about != "prayer" && ask.about != "late") prefs(context).edit().putLong("spoke", now).apply()
        // "Not yet" to a question that just came up is still the same time.
        if (!again) return
        put(context, "rounds", ask.id, rounds(context, ask) + 1)
        prefs(context).edit().putInt("turn", prefs(context).getInt("turn", 0) + 1).apply()
    }

    /** "Not yet": it comes back later. */
    fun later(context: Context, ask: Ask) {
        put(context, "laters", ask.id, map(context, "laters").optInt(ask.id, 0) + 1)
        asked(context, ask)
    }

    /** "In 5 minutes": it comes back then. */
    /** Asked again in [minutes], never after the prayer's own time. */
    fun soon(context: Context, ask: Ask, minutes: Int = 5) {
        later(context, ask)
        put(context, "soon", ask.id, minOf(System.currentTimeMillis() + minutes * 60_000L, ask.until - 10 * 60_000L).coerceAtLeast(System.currentTimeMillis() + 60_000L))
    }

    /** Whether the user has said "later" to it. */
    fun isPutOff(context: Context, ask: Ask) = map(context, "laters").optInt(ask.id, 0) > 0

    /** How many times this one has come up already. */
    fun rounds(context: Context, ask: Ask): Int = map(context, "rounds").optInt(ask.id, 0)

    /** The next verse or hadith in turn, as a picture's name. */
    fun nextVerse(context: Context, ask: Ask, tone: Int): String? {
        val firm = tone >= 3 && ask.warnings.isNotEmpty()
        val from = if (firm) ask.warnings else ask.verses
        if (from.isEmpty()) return null
        val counter = if (firm) "verse_warning" else "verse_${ask.about}"
        val turn = prefs(context).getInt(counter, 0)
        prefs(context).edit().putInt(counter, turn + 1).apply()
        return "verse_" + from[turn % from.size]
    }

    /** With [tell] false the app hears of it later, so it can still be taken back: see [undo]. */
    fun answer(context: Context, ask: Ask, tone: Int, tell: Boolean = true) {
        if (ask.about == "prayer") {
            missedBefore = prefs(context).getInt("missed", 0)
            prefs(context).edit().putInt("missed", 0).apply()
        }
        val now = System.currentTimeMillis()
        put(context, "answers", ask.id, now)
        if (ask.about != "late") put(context, "shown", ask.id, "${ask.key}_$tone")
        if (ask.about == "prayer") {
            val edit = prefs(context).edit().putLong("prayedAt", now).remove("prayingUntil")
            if (allPrayed(context, ask.id.substringBefore(' '))) edit.putLong("allAt", now)
            edit.apply()
        }
        removeNotice(context)
        if (tell) FloatingCoach.tellApp("answered")
    }

    private var missedBefore = 0

    /** A slip of the finger: as if it was never answered. */
    fun undo(context: Context, ask: Ask) {
        takeBack(context, ask.id)
        if (ask.about == "prayer") prefs(context).edit().putInt("missed", missedBefore).remove("prayedAt").remove("allAt").apply()
    }

    /** Written in the margin of the notebook: to be made up some day. */
    fun margin(context: Context, ask: Ask) {
        put(context, "answers", ask.id.replace(" late_", " margin_"), System.currentTimeMillis())
        put(context, "closed", ask.id, true)
        removeNotice(context)
        FloatingCoach.tellApp("answered")
    }

    fun prayedAt(context: Context) = prefs(context).getLong("prayedAt", 0)

    /** When the last of a day's five was answered here. */
    fun allAt(context: Context) = prefs(context).getLong("allAt", 0)

    /** Whether all five of [day] are written, on the drawn page or here. */
    fun allPrayed(context: Context, day: String): Boolean {
        val drawn = if (FloatingCoach.word(context, "date") == day) FloatingCoach.word(context, "done").split(',') else emptyList()
        val answers = map(context, "answers")
        return listOf("fajr", "dhuhr", "asr", "maghrib", "isha").all { it in drawn || answers.has("$day $it") }
    }

    /** The user went to pray with the coach: it prays too, and says nothing meanwhile. */
    fun pray(context: Context) = prefs(context).edit().putLong("prayingUntil", System.currentTimeMillis() + 8 * 60_000).apply()

    fun isPraying(context: Context) = prefs(context).getLong("prayingUntil", 0) > System.currentTimeMillis()

    private fun takeBack(context: Context, id: String) {
        for (name in listOf("answers", "shown")) {
            val kept = map(context, name)
            kept.remove(id)
            prefs(context).edit().putString(name, kept.toString()).apply()
        }
    }

    /** A cup of water, written in the day by the app like an answer. The app hears of it when the page closes. */
    fun drink(context: Context) {
        val now = System.currentTimeMillis()
        put(context, "answers", "${FloatingCoach.today()} water.$now", now)
        drankBefore = drankAt(context)
        drank(context, now)
    }

    private var drankBefore = 0L

    fun drankAt(context: Context) = prefs(context).getLong("drankAt", 0)

    /** The app knows of another cup, or it was drunk here. */
    fun drank(context: Context, at: Long) = prefs(context).edit().putLong("drankAt", at).apply()

    /** The last cup wasn't one. */
    fun undrink(context: Context) {
        map(context, "answers").keys().asSequence().filter { " water." in it }.maxOrNull()?.let { takeBack(context, it) }
        drank(context, drankBefore)
    }

    /** A leaf for the plant of rest, written by the app like a cup. */
    fun grow(context: Context) {
        val now = System.currentTimeMillis()
        put(context, "answers", "${FloatingCoach.today()} leaf.$now", now)
        FloatingCoach.tellApp("answered")
    }

    /** Those the app hasn't written yet. */
    fun newLeaves(context: Context): Int = map(context, "answers").keys().asSequence().count { " leaf." in it }

    /** Today's cups: those on the drawn page and those since. */
    fun cups(context: Context): Int {
        val today = FloatingCoach.today()
        val drawn = if (FloatingCoach.word(context, "date") == today) FloatingCoach.word(context, "cups").toIntOrNull() ?: 0 else 0
        return drawn + map(context, "answers").keys().asSequence().count { it.startsWith("$today water.") }
    }

    /** The hours of a fast: nobody is offered a drink, and the coach has none. */
    fun fasting(context: Context): Boolean {
        val now = System.currentTimeMillis()
        val hours = JSONArray(FloatingCoach.word(context, "dry").ifEmpty { "[]" })
        return (0 until hours.length()).any { hours.getJSONArray(it).let { h -> now >= h.getLong(0) && now < h.getLong(1) } }
    }

    // ------------------------------------------------------------ left alone

    /** Nothing written over other apps: the coach steps out with its card, and a tap shows the words. */
    fun wordless(context: Context) = prefs(context).getBoolean("wordless", false)

    /** The user asked for some quiet: the coach sleeps at its edge and asks nothing until then. */
    fun isQuiet(context: Context) = quietUntil(context) > System.currentTimeMillis()

    private fun quietUntil(context: Context) = prefs(context).getLong("quietUntil", 0)

    /** 0 or a time in the past wakes the coach. What came up meanwhile is asked after it. */
    fun quiet(context: Context, until: Long) {
        prefs(context).edit().putLong("quietUntil", until).apply()
        if (until > 0) removeNotice(context)
        setAlarm(context)
    }

    /** Said good night: not only quiet but gone, until [until]. 0 once it is back. */
    fun sayGoodNight(context: Context, until: Long) {
        prefs(context).edit().putLong("goneUntil", until).apply()
        quiet(context, until)
    }

    fun goneUntil(context: Context) = prefs(context).getLong("goneUntil", 0)

    fun isGone(context: Context) = goneUntil(context) > System.currentTimeMillis()

    /** The next prayer: its time and its name. None during a rest. */
    fun nextPrayer(context: Context): Pair<Long, String>? = coming(context).firstOrNull()?.let { it.first to it.third }

    /** The same, with the name the pictures know it by. */
    fun comingPrayer(context: Context): Pair<Long, String>? = coming(context).firstOrNull()?.let { it.first to it.second }

    private fun prayers(context: Context): List<Triple<Long, String, String>> {
        val all = JSONArray(FloatingCoach.word(context, "prayers").ifEmpty { "[]" })
        return List(all.length()) { all.getJSONArray(it) }.map { Triple(it.getLong(0), it.getString(1), it.getString(2)) }
    }

    fun lastPrayer(context: Context): Pair<Long, String>? = prayers(context).lastOrNull { it.first <= System.currentTimeMillis() }?.let { it.first to it.second }

    fun prayerName(context: Context, key: String): String = prayers(context).firstOrNull { it.second == key }?.third ?: ""

    /** When tomorrow begins for the coach: at Fajr. */
    fun nextFajr(context: Context): Long = coming(context).firstOrNull { it.second == "fajr" }?.first ?: (midnight(1) + 5 * 3_600_000L)

    private fun coming(context: Context): List<Triple<Long, String, String>> {
        if (isResting(context)) return emptyList()
        val now = System.currentTimeMillis()
        return prayers(context).filter { it.first > now }
    }

    /** No more about this today: for a prayer, about the day's other prayers either. */
    fun skip(context: Context, ask: Ask) {
        val day = ask.id.substringBefore(' ')
        put(context, "closed", ask.id, true)
        if (ask.about == "prayer") {
            for (other in plan(context)) if (other.about == "prayer" && other.id.startsWith(day)) put(context, "closed", other.id, true)
        }
        removeNotice(context)
    }

    /** The words around a rest from the prayer questions; empty for those who aren't offered one. */
    fun restWords(context: Context): List<String> {
        val words = JSONArray(prefs(context).getString("rest", null) ?: "[]")
        return List(words.length()) { words.getString(it) }
    }

    /** The start of the day that is [days] from now. */
    private fun midnight(days: Int): Long = Calendar.getInstance().apply {
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
        add(Calendar.DAY_OF_MONTH, days)
    }.timeInMillis

    /** Nothing about prayer or Quran before the day that starts [days] from now. Kept on this phone only. */
    fun rest(context: Context, days: Int) {
        prefs(context).edit().putLong("restFrom", midnight(0)).putLong("restUntil", midnight(days)).apply()
        setAlarm(context)
        FloatingCoach.tellApp("answered")
    }

    /** The last rest, over or not: its first day and the day it ends. */
    fun lastRest(context: Context): List<Long>? {
        val until = prefs(context).getLong("restUntil", 0)
        return if (until == 0L) null else listOf(prefs(context).getLong("restFrom", 0), until)
    }

    fun isResting(context: Context) = prefs(context).getLong("restUntil", 0) > System.currentTimeMillis()

    private fun resting(context: Context, ask: Ask) =
        ask.about != "azkar" && ask.times.first() < prefs(context).getLong("restUntil", 0)

    /** Asks about prayer again, from today on. */
    fun endRest(context: Context) {
        val closed = map(context, "closed")
        for (ask in plan(context)) if (ask.about == "prayer") closed.remove(ask.id)
        val edit = prefs(context).edit().putString("closed", closed.toString())
        if (prefs(context).getLong("restFrom", 0) < midnight(0)) edit.putLong("restUntil", midnight(0)) else edit.remove("restFrom").remove("restUntil")
        edit.apply()
        setAlarm(context)
        FloatingCoach.tellApp("answered")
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
        // Answered, so never counted as missed once its time is over.
        for (id in ids) {
            put(context, "counted", id as String, true)
            put(context, "wrote", id, System.currentTimeMillis())
        }
        val answers = map(context, "answers")
        for (id in ids) answers.remove(id as String)
        prefs(context).edit().putString("answers", answers.toString()).apply()
    }

    fun save(context: Context, args: Map<*, *>?) {
        settle(context)
        val before = plan(context).filter { it.about == "prayer" && it.until > System.currentTimeMillis() && it.times.first() <= System.currentTimeMillis() }
        val edit = prefs(context).edit().putBoolean("gentle", args?.get("gentle") == true).putBoolean("wordless", args?.get("wordless") == true)
            .putString("rest", args?.get("rest") as? String)
        edit.putString("asks", args?.get("asks") as? String ?: "[]").putBoolean("notices", args?.get("notices") == true).apply()
        // What was asked about old days isn't needed any more.
        val ids = plan(context).flatMap { listOf(it.id, it.after) }.toSet()
        // Written in the app itself: as good as a "yes" here.
        if (args != null && before.any { it.id !in ids }) {
            prefs(context).edit().putInt("missed", 0).apply()
            if (isResting(context)) endRest(context)
        }
        for (name in listOf("asked", "rounds", "closed", "counted", "laters", "soon", "wrote")) {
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

    /** When the next question comes up. */
    fun nextTime(context: Context): Long? {
        val now = System.currentTimeMillis()
        if (isQuiet(context)) return quietUntil(context) + 1000
        val answers = map(context, "answers")
        val closed = map(context, "closed")
        return plan(context)
            .filter { !answers.has(it.id) && !closed.has(it.id) && !resting(context, it) }
            .flatMap { it.times + listOf(it.from, map(context, "soon").optLong(it.id, 0)) }.filter { it > now }.minOrNull()
    }

    /** Wakes [AskAlarm] for the next question. One alarm at a time, none when there is nothing to ask. */
    fun setAlarm(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = PendingIntent.getBroadcast(
            context, 2, Intent(context, AskAlarm::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
        FloatingCoachService.running?.waitForQuestion()
        val next = nextTime(context)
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
        if (!prefs(context).getBoolean("notices", false) || isQuiet(context)) return
        val noted = map(context, "noted")
        val ask = open(context).firstOrNull { isDue(context, it, map(context, "asked"), map(context, "soon")) && isDue(context, it, noted, map(context, "soon")) && !FloatingMoment.isFresh(it) } ?: return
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
                .setContentTitle(ask.words[line(context, ask).coerceAtMost(ask.words.size - 1)])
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
                FloatingAsks.answer(context, ask, FloatingAsks.tone(context, ask))
            }
            LATER -> {
                if (ask != null) if (ask.about == "prayer") FloatingAsks.soon(context, ask) else FloatingAsks.later(context, ask)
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
