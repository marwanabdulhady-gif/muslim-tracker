package com.marwanabdulhady.korrasti

import android.content.Context
import android.content.SharedPreferences
import android.os.SystemClock
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * What makes the coach somebody who is there: how long the phone has been in use, how often it was picked
 * up, when it may say something by itself, and the ten minutes the phone is put down.
 *
 * All of it is known from the screen going on and off. It is counted and kept on this phone only, and never
 * says which app is open.
 */
object FloatingLife {
    const val MINUTE = 60_000L

    /** How many times a day it says something by itself, outside the prayers: how lively the user wants it. */
    val REMARKS = mapOf("lively" to 3, "calm" to 1, "still" to 0)
    private const val APART = 90 * MINUTE // between two of them
    private const val BREAK = 2 * MINUTE // a shorter look away is still the same sitting
    private const val TICK_LATE = 90_000L // a minute's beat that came later than this wasn't one
    private const val JOIN = 20 * MINUTE // when it takes out its own phone, without a word
    private const val OUTING = 20 * MINUTE // of use, between two walks
    const val REST = 10 * MINUTE // the phone is put down this long
    private const val REST_ENOUGH = REST - 30_000L
    private const val PICKED_UP = 4 // times in ten minutes
    const val WORSHIP = "worship"
    const val LEAVES = 12 // until the plant is full grown and goes out to the garden

    /** The time of the day, and since the phone was started. Only tests change these. */
    var clock: () -> Long = System::currentTimeMillis
    var ticks: () -> Long = SystemClock::elapsedRealtime

    private fun prefs(context: Context): SharedPreferences = context.getSharedPreferences("floating_life", Context.MODE_PRIVATE)

    private fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(clock()))

    fun liveliness(context: Context): String = FloatingCoach.word(context, "liveliness").ifEmpty { "lively" }

    /** After how long it asks, in minutes; 0 is never. */
    fun asksAfter(context: Context): Int = FloatingCoach.word(context, "asksAfter").toIntOrNull() ?: 40

    fun clear(context: Context) = prefs(context).edit().clear().apply()

    // ------------------------------------------------------ the sitting

    /**
     * The phone has been in use until now. [counts] is false for the app itself, a call, or the lock screen.
     * Called every minute while the screen is on, and as it goes off.
     */
    fun tick(context: Context, counts: Boolean) {
        val now = ticks()
        val p = prefs(context)
        val last = p.getLong("seen", 0)
        val edit = p.edit().putLong("seen", now)
        if (last == 0L || last > now || now - last > BREAK) begin(edit) // a break, or the phone was restarted
        else if (counts && now - last <= TICK_LATE) edit.putLong("used", p.getLong("used", 0) + now - last)
        edit.apply()
    }

    /** The phone is picked up: on and unlocked. True when it is the first time since the night. */
    fun pickedUp(context: Context): Boolean {
        val now = ticks()
        val p = prefs(context)
        val last = p.getLong("seen", 0)
        val edit = p.edit().putLong("seen", now)
        if (last == 0L || last > now || now - last > BREAK) begin(edit)
        val ups = JSONArray(p.getString("ups", "[]"))
        val kept = JSONArray()
        for (i in 0 until ups.length()) if (now - ups.getLong(i) in 0..10 * MINUTE) kept.put(ups.getLong(i))
        edit.putString("ups", kept.put(now).toString())
        // A new day for it once it is light and the phone has lain for hours.
        val hour = java.util.Calendar.getInstance().apply { timeInMillis = clock() }.get(java.util.Calendar.HOUR_OF_DAY)
        val first = hour in 4..11 && p.getString("greeted", "") != today()
        if (first) edit.putString("greeted", today())
        edit.apply()
        return first
    }

    private fun begin(edit: SharedPreferences.Editor) {
        edit.putLong("used", 0).remove("joined").remove("talked").remove("outAt")
    }

    /** How long the phone has been in use without a real break. */
    fun used(context: Context): Long = prefs(context).getLong("used", 0)

    /** The phone keeps being unlocked, as if something was lost in it. */
    fun isSearching(context: Context): Boolean {
        val now = ticks()
        val ups = JSONArray(prefs(context).getString("ups", "[]"))
        return (0 until ups.length()).count { now - ups.getLong(it) in 0..10 * MINUTE } >= PICKED_UP
    }

    /** Noticed: not again until it has been left alone for a while. */
    fun sawSearching(context: Context) = prefs(context).edit().remove("ups").apply()

    /** Twenty minutes: it sits down to its own phone. Once in a sitting. */
    fun mayJoin(context: Context): Boolean =
        liveliness(context) != "still" && used(context) >= JOIN && !prefs(context).getBoolean("joined", false)

    /** A walk, now and then. */
    fun mayWalk(context: Context): Boolean =
        liveliness(context) == "lively" && used(context) - prefs(context).getLong("outAt", 0) >= OUTING

    fun wentOut(context: Context, joined: Boolean = false) {
        val edit = prefs(context).edit().putLong("outAt", used(context))
        if (joined) edit.putBoolean("joined", true)
        edit.apply()
    }

    // ------------------------------------------------ what it says by itself

    private fun count(context: Context, what: String): Int = if (prefs(context).getString("day", "") == today()) prefs(context).getInt(what, 0) else 0

    /** How many it may still say today. Left unanswered twice, it has said enough until tomorrow. */
    private fun left(context: Context): Int =
        if (count(context, "ignored") >= 2) 0 else (REMARKS[liveliness(context)] ?: 3) - count(context, "said")

    /**
     * Whether it may say something by itself now. A word about worship leaves one for the time spent on the
     * phone, until that has had its turn. Anything else is said once in a sitting.
     */
    fun mayTalk(context: Context, aboutPhone: Boolean = false, worship: Boolean = false): Boolean {
        val p = prefs(context)
        if (worship && liveliness(context) == "still") return true // as it always was
        if (!worship && p.getBoolean("talked", false) || isResting(context)) return false
        val since = clock() - p.getLong("saidAt", 0)
        if (since in 0 until APART) return false
        // Nobody took it up for three days: it only tries again now and then.
        if (p.getInt("idleDays", 0) >= 3 && since in 0 until 3 * 24 * 60 * MINUTE) return false
        val kept = if (aboutPhone || asksAfter(context) == 0 || count(context, "phone") > 0 || (REMARKS[liveliness(context)] ?: 3) < 2) 0 else 1
        return left(context) > kept
    }

    /** Whether long use of the phone is the coach's to speak of, over the other apps. */
    fun speaksOfPhone(context: Context): Boolean =
        FloatingCoach.isOn(context) && asksAfter(context) > 0 && liveliness(context) != "still" && !FloatingAsks.wordless(context)

    /** It said something by itself within [span]. */
    fun saidWithin(context: Context, span: Long): Boolean = clock() - prefs(context).getLong("saidAt", 0) in 0 until span

    /** It is time to speak of it: once in a sitting, and not right after the note about bedtime. */
    fun isLong(context: Context): Boolean {
        val after = asksAfter(context)
        return after > 0 && !Wellbeing.saidWithin(context, 30 * MINUTE) && used(context) >= after * MINUTE && mayTalk(context, aboutPhone = true)
    }

    /** It said something. In this sitting it says nothing more by itself, but for worship. */
    fun said(context: Context, kind: String, aboutPhone: Boolean = false) {
        val p = prefs(context)
        val before = p.getString("day", "")
        val edit = p.edit()
        if (before != today()) {
            // A day on which it spoke and nobody took it up.
            val idle = if (p.getInt("said", 0) > 0 && p.getInt("taken", 0) == 0) p.getInt("idleDays", 0) + 1 else 0
            edit.putString("day", today()).putInt("idleDays", idle).putInt("ignored", 0).putInt("taken", 0)
        }
        edit.putInt("said", count(context, "said") + 1).putInt("phone", count(context, "phone") + if (aboutPhone) 1 else 0)
            .putLong("saidAt", clock())
        if (kind != WORSHIP) edit.putString("last", kind).putBoolean("talked", true)
        edit.apply()
    }

    fun lastKind(context: Context): String = prefs(context).getString("last", "") ?: ""

    fun saidToday(context: Context): Int = count(context, "said")
    fun phoneToday(context: Context): Int = count(context, "phone")

    /** It was left unanswered, or swept away. */
    fun ignored(context: Context) = prefs(context).edit().putInt("ignored", count(context, "ignored") + 1).apply()

    /** It was answered, yes or no: that is somebody listening. */
    fun taken(context: Context) = prefs(context).edit().putInt("taken", count(context, "taken") + 1).putInt("idleDays", 0).apply()

    // ------------------------------------------------- away from the app

    /** The app is opened. */
    fun visited(context: Context) = prefs(context).edit().putLong("visited", clock()).apply()

    fun hasVisited(context: Context) = prefs(context).getLong("visited", 0) > 0

    /** Days since the app was last opened. It is told once for each time away. */
    fun isMissed(context: Context): Boolean {
        val p = prefs(context)
        val visited = p.getLong("visited", 0)
        return visited > 0 && clock() - visited > 3 * 24 * 60 * MINUTE && p.getLong("missedFor", 0) != visited
    }

    fun saidMissed(context: Context) = prefs(context).edit().putLong("missedFor", prefs(context).getLong("visited", 0)).apply()

    // ------------------------------------------------- the phone put down

    enum class Back { NOT_RESTING, EARLY, RESTED }

    /** «Let's turn it over»: from now. */
    fun putDown(context: Context) = prefs(context).edit().putLong("restFrom", ticks()).putLong("restAt", clock()).apply()

    fun isResting(context: Context): Boolean {
        val from = prefs(context).getLong("restFrom", 0)
        return from > 0 && from <= ticks()
    }

    /** It is in the hand again. A leaf for ten minutes away; less than that takes nothing back. */
    fun pickBack(context: Context): Back {
        val p = prefs(context)
        val from = p.getLong("restFrom", 0)
        if (from == 0L) return Back.NOT_RESTING
        // Started again meanwhile: then only the clock of the day tells.
        val away = if (from <= ticks()) ticks() - from else clock() - p.getLong("restAt", 0)
        p.edit().remove("restFrom").remove("restAt").apply()
        return if (away >= REST_ENOUGH) Back.RESTED else Back.EARLY
    }

    /** It wasn't put down after all. */
    fun forgetRest(context: Context) = prefs(context).edit().remove("restFrom").remove("restAt").apply()

    /** Leaves on the plant: those the app knows of, and those since. */
    fun leaves(context: Context): Int = (FloatingCoach.word(context, "leaves").toIntOrNull() ?: 0) + FloatingAsks.newLeaves(context)
}
