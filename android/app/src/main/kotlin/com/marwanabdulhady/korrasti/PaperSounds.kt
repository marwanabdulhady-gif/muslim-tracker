package com.marwanabdulhady.korrasti

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import android.util.Log
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentHashMap
import kotlin.random.Random

/**
 * Short, very light sounds of the notebook and the coach (res/raw/paper_*.wav
 * and coach_*.wav, made by tool/make_sounds.py). They play on the system
 * sound stream, so they stay quiet when the phone is on silent or vibrate, and
 * they never pause the user's music.
 */
class PaperSounds(context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "korrasti/sounds")

    private val pool = SoundPool.Builder()
        .setMaxStreams(3)
        .setAudioAttributes(
            AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
        )
        .build()

    // A few takes of each sound, so repeats don't sound mechanical.
    private val files = mapOf(
        "check" to listOf(R.raw.paper_check_1, R.raw.paper_check_2, R.raw.paper_check_3),
        "write" to listOf(R.raw.paper_write_1, R.raw.paper_write_2, R.raw.paper_write_3),
        "rustle" to listOf(R.raw.paper_rustle_1, R.raw.paper_rustle_2, R.raw.paper_rustle_3),
        "page" to listOf(R.raw.paper_page_1, R.raw.paper_page_2),
        "crinkle" to listOf(R.raw.paper_crinkle),
        "land" to listOf(R.raw.coach_land_1, R.raw.coach_land_2, R.raw.coach_land_3),
        "drink" to listOf(R.raw.coach_drink_1, R.raw.coach_drink_2),
        "pour" to listOf(R.raw.coach_pour),
        "clap" to listOf(R.raw.coach_clap_1, R.raw.coach_clap_2),
        "sweep" to listOf(R.raw.coach_sweep),
        "brush" to listOf(R.raw.coach_brush),
        "steps" to listOf(R.raw.coach_steps),
        "scribble" to listOf(R.raw.coach_scribble),
        "cloth" to listOf(R.raw.coach_cloth_1, R.raw.coach_cloth_2),
    )

    // Read beside the opening of the app, which doesn't wait for them; until a sound is there, it
    // is silent. The turning page comes first: the cover makes it before anything else.
    private val takes = ConcurrentHashMap<String, List<Int>>()

    init {
        Thread({
            try {
                for (name in listOf("page") + (files.keys - "page")) takes[name] = files.getValue(name).map { pool.load(context, it, 1) }
            } catch (e: Exception) {
                Log.w("PaperSounds", "not read: ${e.message}") // the app was closed meanwhile
            }
        }, "sounds").start()
        channel.setMethodCallHandler { call, result ->
            if (call.method == "play") {
                (call.arguments as? String)?.let { takes[it] }?.let {
                    pool.play(it.random(), 1f, 1f, 1, 0, 0.92f + Random.nextFloat() * 0.16f)
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    fun release() {
        channel.setMethodCallHandler(null)
        pool.release()
    }
}
