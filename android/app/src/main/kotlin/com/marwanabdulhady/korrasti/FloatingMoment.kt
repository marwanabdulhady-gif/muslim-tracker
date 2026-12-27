package com.marwanabdulhady.korrasti

import android.content.Context
import android.icu.text.MeasureFormat
import android.icu.util.Measure
import android.icu.util.MeasureUnit
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale

/**
 * What the coach is about right now. Only one at a time, the first that fits in the order of
 * [FloatingMoment.now]. Each has the card in its hand, what it does by itself, and whether it stands all
 * the way out from the edge.
 */
class Moment(
    val id: String,
    /** The card in its hand: a picture's name after "sign_". */
    val sign: String? = null,
    val acts: List<String>,
    val ask: Ask? = null,
    val out: Boolean = false,
)

object FloatingMoment {
    const val CUPS = 8
    private const val MINUTE = 60_000L

    private fun word(context: Context, name: String) = FloatingCoach.word(context, name)

    fun now(context: Context): Moment {
        val now = System.currentTimeMillis()
        if (FloatingAsks.isQuiet(context)) return Moment("asleep", "asleep", listOf("sleepy"))
        val open = FloatingAsks.open(context)
        val prayer = open.firstOrNull { it.about == "prayer" }
        if (prayer != null && isUrgent(context, prayer)) {
            return Moment("urgent", "lantern", listOf("hurry"), prayer, out = !FloatingAsks.isPutOff(context, prayer))
        }
        if (FloatingAsks.isPraying(context)) return Moment("praying", null, listOf("pray"))
        if (prayer != null && isFresh(prayer)) {
            return Moment("adhan", "lantern", listOf("rug"), prayer, out = !FloatingAsks.isPutOff(context, prayer))
        }
        if (now - FloatingAsks.prayedAt(context) < 5 * MINUTE) return Moment("after", "tasbih", listOf("tasbih", "dua"))
        if (prayer != null) return Moment("window", "lanternHalf", listOf("mat", "pray", "watch"), prayer)
        open.firstOrNull { it.about == "azkar" }?.let { return Moment("adhkar", "azkar", listOf("dua", "come"), it) }
        open.firstOrNull { it.about == "quran" }?.let { return Moment("quran", "quran", listOf("read", "come"), it) }
        open.firstOrNull { it.about == "late" }?.let { return Moment("late", "pencil", listOf("write"), it) }
        val light = word(context, "light") == "1"
        if (isThirsty(context)) return Moment("water", "water", if (light) listOf("rest", "water") else listOf("water"))
        if (now - FloatingAsks.allAt(context) < 30_000) return Moment("all", "star", listOf("cheer"))
        if (isNight(context)) return Moment("night", "moon", listOf("sleepy"))
        // It may be there all day, so a cup and sleep come before it.
        if (sport(context) != null) return Moment("move", "shoe", listOf("sport", "stretch"))
        if (isResting(context)) return Moment("rest", "book", listOf("read", "calm"))
        if (light) return Moment("light", "cushion", if (FloatingAsks.fasting(context)) listOf("rest") else listOf("rest", "tea"))
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return Moment(
            "idle", null,
            when {
                hour < 10 -> listOf("stretch", "calm", "wave")
                hour >= 17 && !FloatingAsks.fasting(context) -> listOf("tea", "calm", "read")
                else -> listOf("calm", "wave", "read")
            },
        )
    }

    /** The prayer was called minutes ago. */
    fun isFresh(ask: Ask): Boolean = ask.about == "prayer" && System.currentTimeMillis() - ask.from in 0..10 * MINUTE

    /** Its time is nearly over. Isha is only asked about until late at night, not until its time ends. */
    fun isEnding(ask: Ask): Boolean = ask.about == "prayer" && ask.key != "isha" && ask.until - System.currentTimeMillis() < 20 * MINUTE + 30_000

    /** Not for a prayer that may be off for a reason she needn't explain, and not when asked to talk less. */
    fun isUrgent(context: Context, ask: Ask): Boolean = isEnding(ask) && FloatingAsks.mayPress(context, ask)

    fun isResting(context: Context): Boolean = FloatingAsks.isResting(context) || word(context, "resting") == "1"

    /** Today's sport, in the words of the app's own page. */
    fun sport(context: Context): String? {
        val said = word(context, "move").ifEmpty { return null }
        val move = JSONObject(said)
        val now = System.currentTimeMillis()
        if (now < move.getLong("from") || now >= move.getLong("until")) return null
        // Prayer comes first, also when it isn't asked about.
        val next = FloatingAsks.nextPrayer(context)?.first ?: Long.MAX_VALUE
        return if (next - now < 20 * MINUTE) null else move.getString("line")
    }

    /** Two waking hours without a cup, and the day's cups aren't done. */
    private fun isThirsty(context: Context): Boolean {
        val c = Calendar.getInstance()
        val hour = c.get(Calendar.HOUR_OF_DAY)
        if ("water" !in word(context, "quick").split(',') || FloatingAsks.fasting(context)) return false
        if (hour !in 9..21 || FloatingAsks.cups(context) >= CUPS) return false
        return System.currentTimeMillis() - FloatingAsks.drankAt(context) > 120 * MINUTE
    }

    /** Two hours after Isha, until Fajr. */
    private fun isNight(context: Context): Boolean {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        val last = FloatingAsks.lastPrayer(context) ?: return hour < 5 || hour >= 23
        return last.second == "isha" && System.currentTimeMillis() - last.first > 120 * MINUTE
    }

    /** "17 minutes", "1 hour, 5 minutes", in the user's language. */
    fun span(context: Context, until: Long): String {
        val minutes = ((until - System.currentTimeMillis()) / MINUTE + 1).toInt().coerceAtLeast(1)
        val locale = Locale.forLanguageTag(word(context, "locale").ifEmpty { "en" })
        val left = listOfNotNull(
            Measure(minutes / 60, MeasureUnit.HOUR).takeIf { minutes >= 60 },
            Measure(minutes % 60, MeasureUnit.MINUTE).takeIf { minutes % 60 > 0 },
        )
        return MeasureFormat.getInstance(locale, MeasureFormat.FormatWidth.WIDE).formatMeasures(*left.toTypedArray())
            // As it is said, not as it is written in books.
            .replace("ساعتان", "ساعتين").replace("دقيقتان", "دقيقتين")
    }

    /** One of the app's lines (momentLines in floating_talk.dart) with what is true now; empty if the app left none yet. */
    fun say(context: Context, line: String, ask: Ask? = null): String {
        var said = word(context, line)
        if (ask != null) {
            val prayer = ask.key.removePrefix("late_")
            val next = when (prayer) { "fajr" -> "sunrise"; "dhuhr" -> "asr"; "asr" -> "maghrib"; "maghrib" -> "isha"; else -> "fajr" }
            said = said.replace("{p}", FloatingAsks.prayerName(context, prayer)).replace("{t}", span(context, ask.until))
                .replace("{q}", if (next == "sunrise") word(context, "sunrise") else FloatingAsks.prayerName(context, next))
        }
        return said.replace("{c}", FloatingAsks.cups(context).toString()).replace("{g}", CUPS.toString())
    }
}
