package com.marwanabdulhady.korrasti

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import android.os.SystemClock
import kotlin.random.Random

/**
 * The coach humming to itself while it sits idle: a real voice, quiet, now
 * and then, never twice within a few minutes. It plays on the system sound
 * stream, so a phone on silent or vibrate hears nothing, and it keeps still
 * while music, a video or a call is playing. The app says whose voice it is
 * ("man" or "woman") in the coach's words; empty means the sounds are off.
 */
class FloatingHum(private val context: Context) {
    private var pool: SoundPool? = null
    private var takes: Map<String, List<Int>> = emptyMap()
    private var last = 0L

    private fun load(): SoundPool = pool ?: SoundPool.Builder()
        .setMaxStreams(1)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        .build()
        .also {
            pool = it
            takes = mapOf(
                "man" to listOf(it.load(context, R.raw.hum_man_1, 1), it.load(context, R.raw.hum_man_2, 1)),
                "woman" to listOf(it.load(context, R.raw.hum_woman_1, 1), it.load(context, R.raw.hum_woman_2, 1)),
            )
        }

    /** Hums once in a while, if nothing else is heard and enough time went by. */
    fun maybe() {
        val voice = FloatingCoach.word(context, "hum")
        if (voice.isEmpty()) return
        val now = SystemClock.elapsedRealtime()
        if (now - last < GAP || Random.nextFloat() > CHANCE) return
        val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL || audio.isMusicActive || audio.mode != AudioManager.MODE_NORMAL) return
        val p = load()
        val take = takes[voice]?.randomOrNull() ?: return
        last = now
        p.play(take, VOLUME, VOLUME, 1, 0, 0.97f + Random.nextFloat() * 0.06f)
    }

    fun release() {
        pool?.release()
        pool = null
    }

    private companion object {
        const val GAP = 4 * 60_000L // at the most once every four minutes
        const val CHANCE = 0.45f // and not every time it could
        const val VOLUME = 0.7f
    }
}
