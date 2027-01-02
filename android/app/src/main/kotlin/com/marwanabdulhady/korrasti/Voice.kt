package com.marwanabdulhady.korrasti

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioRecord
import android.media.MediaPlayer
import android.media.MediaRecorder
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import com.marwanabdulhady.korrasti.voice.CoachVoice
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.RandomAccessFile
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Locale
import kotlin.math.log10
import kotlin.math.sqrt

/**
 * The microphone, playback and reading aloud. Recordings are
 * WAV files (16 kHz, mono, 16 bit), written straight to the path the app gives;
 * nothing here goes online.
 */
class Voice(private val activity: Activity, messenger: BinaryMessenger) {
    companion object {
        const val PERMISSION_CODE = 4208
        private const val RATE = 16000
    }

    private val channel = MethodChannel(messenger, "korrasti/voice")
    private val main = Handler(Looper.getMainLooper())
    private val audio = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private var asking: Pair<String, MethodChannel.Result>? = null
    private var recorder: AudioRecord? = null
    private var writer: Thread? = null
    @Volatile private var recording = false

    private var player: MediaPlayer? = null
    private var tts: TextToSpeech? = null
    private var ttsReady = false
    private val coach by lazy { CoachVoice(activity) }
    private val awake = HashSet<String>()

    private val focus = AudioManager.OnAudioFocusChangeListener { change ->
        // A call or another app took over the sound.
        if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) {
            if (player != null) tell("interrupted")
        }
    }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> start(call.arguments as String, result)
                "stop" -> {
                    stopRecording()
                    result.success(null)
                }
                "play" -> play(call.argument<String>("path")!!, call.argument<Int>("from") ?: 0, result)
                "stopPlaying" -> {
                    stopPlaying()
                    result.success(null)
                }
                "speak" -> {
                    coach.setModel(call.argument<String>("model"))
                    speak(
                        call.argument<String>("text")!!, call.argument<String>("lang")!!,
                        call.argument<Boolean>("woman"), call.argument<Boolean>("toWoman") == true, result,
                    )
                }
                "canSpeakOwn" -> result.success(coach.program().canExecute())
                "unmetered" -> {
                    val net = activity.getSystemService(Context.CONNECTIVITY_SERVICE) as android.net.ConnectivityManager
                    result.success(net.activeNetwork != null && !net.isActiveNetworkMetered)
                }
                "stopSpeaking" -> {
                    tts?.stop()
                    coach.stop()
                    dropFocus()
                    result.success(null)
                }
                "awake" -> {
                    keepAwake(call.argument<String>("why")!!, call.argument<Boolean>("on") == true)
                    result.success(null)
                }
                "openSettings" -> {
                    open(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", activity.packageName, null)))
                    result.success(null)
                }
                "getVoices" -> {
                    open(Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun tell(event: String, value: Any? = null) {
        main.post { channel.invokeMethod(event, value) }
    }

    private fun open(intent: Intent) {
        try {
            activity.startActivity(intent)
        } catch (_: Exception) {
        }
    }

    /** Keeps the screen on for as long as anyone needs it. */
    private fun keepAwake(why: String, on: Boolean) {
        if (on) awake.add(why) else awake.remove(why)
        activity.window.decorView.keepScreenOn = awake.isNotEmpty()
    }

    @Suppress("DEPRECATION")
    private fun takeFocus() = audio.requestAudioFocus(focus, AudioManager.STREAM_MUSIC, AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)

    @Suppress("DEPRECATION")
    private fun dropFocus() = audio.abandonAudioFocus(focus)

    // ------------------------------------------------------------ recording

    private fun granted() = Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
        activity.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    private fun start(path: String, result: MethodChannel.Result) {
        if (granted()) return begin(path, result)
        asking?.second?.success("denied")
        asking = path to result
        activity.requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), PERMISSION_CODE)
    }

    fun onPermission(allowed: Boolean) {
        val (path, result) = asking ?: return
        asking = null
        if (allowed) begin(path, result) else result.success("denied")
    }

    @SuppressLint("MissingPermission") // checked in start()
    private fun begin(path: String, result: MethodChannel.Result) {
        stopRecording()
        stopPlaying()
        tts?.stop()
        var mic: AudioRecord? = null
        var file: RandomAccessFile? = null
        try {
            val least = AudioRecord.getMinBufferSize(RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT)
            mic = AudioRecord(
                MediaRecorder.AudioSource.MIC, RATE, AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT, maxOf(least * 2, RATE)
            )
            check(mic.state == AudioRecord.STATE_INITIALIZED)
            File(path).parentFile?.mkdirs()
            file = RandomAccessFile(path, "rw")
            file.setLength(0)
            file.write(header(0))
            takeFocus()
            mic.startRecording()
            check(mic.recordingState == AudioRecord.RECORDSTATE_RECORDING)
        } catch (e: Exception) {
            mic?.release()
            file?.close()
            dropFocus()
            result.success("failed")
            return
        }
        recorder = mic
        recording = true
        keepAwake("record", true)
        writer = Thread { write(mic, file) }.apply { start() }
        result.success("ok")
    }

    /** Copies the microphone into the file, ten times a second. */
    private fun write(mic: AudioRecord, file: RandomAccessFile) {
        val samples = ShortArray(RATE / 10)
        val bytes = ByteBuffer.allocate(samples.size * 2).order(ByteOrder.LITTLE_ENDIAN)
        var size = 0
        try {
            while (recording) {
                val n = mic.read(samples, 0, samples.size)
                if (n < 0) break
                bytes.clear()
                var sum = 0.0
                for (i in 0 until n) {
                    bytes.putShort(samples[i])
                    sum += samples[i].toDouble() * samples[i]
                }
                file.write(bytes.array(), 0, n * 2)
                size += n * 2
                if (n > 0) tell("level", 20 * log10(maxOf(sqrt(sum / n) / 32768, 1e-5)))
            }
        } catch (_: Exception) {
            // The phone is full: keep what was written.
        }
        try {
            file.seek(0)
            file.write(header(size))
        } catch (_: Exception) {
        }
        try {
            file.close()
        } catch (_: Exception) {
        }
        if (recording) tell("recordEnded")
    }

    private fun stopRecording() {
        val mic = recorder ?: return
        recording = false
        writer?.join(1500)
        writer = null
        recorder = null
        try {
            mic.stop()
        } catch (_: Exception) {
        }
        mic.release()
        dropFocus()
        keepAwake("record", false)
    }

    private fun header(size: Int): ByteArray = ByteBuffer.allocate(44).order(ByteOrder.LITTLE_ENDIAN).apply {
        put("RIFF".toByteArray()); putInt(36 + size); put("WAVEfmt ".toByteArray()); putInt(16)
        putShort(1); putShort(1); putInt(RATE); putInt(RATE * 2); putShort(2); putShort(16)
        put("data".toByteArray()); putInt(size)
    }.array()

    // ------------------------------------------------------------- playback

    private fun play(path: String, from: Int, result: MethodChannel.Result) {
        stopPlaying()
        val p = MediaPlayer()
        try {
            p.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build()
            )
            p.setDataSource(path)
            p.prepare()
            p.setOnCompletionListener {
                stopPlaying()
                tell("playDone")
            }
            if (from > 0) p.seekTo(from)
            takeFocus()
            p.start()
            player = p
            result.success(true)
        } catch (e: Exception) {
            p.release()
            dropFocus()
            result.success(false)
        }
    }

    private fun stopPlaying() {
        val p = player ?: return
        player = null
        p.release()
        dropFocus()
    }

    // -------------------------------------------------------- reading aloud

    /** With [woman], the coach's own Egyptian voices; the phone's voice without, or if they fail. */
    private fun speak(text: String, lang: String, woman: Boolean?, toWoman: Boolean, result: MethodChannel.Result) {
        coach.stop()
        tts?.stop()
        if (woman == null || !coach.available()) return speakWithPhone(text, lang, result)
        takeFocus()
        coach.speak(text, woman, toWoman) { failed ->
            main.post {
                if (failed) {
                    speakWithPhone(text, lang, null)
                } else {
                    dropFocus()
                    tell("spoken")
                }
            }
        }
        result.success("ok")
    }

    /** Without a [result] the app was already told "ok", so silence has to end the speaking. */
    private fun answer(result: MethodChannel.Result?, how: String) {
        if (result != null) result.success(how) else if (how != "ok") tell("spoken")
    }

    private fun speakWithPhone(text: String, lang: String, result: MethodChannel.Result?) {
        if (ttsReady) return say(text, lang, result)
        tts?.shutdown()
        tts = TextToSpeech(activity.applicationContext) { status ->
            main.post {
                ttsReady = status == TextToSpeech.SUCCESS
                if (ttsReady) say(text, lang, result) else answer(result, "noVoice")
            }
        }
    }

    private fun say(text: String, lang: String, result: MethodChannel.Result?) {
        val engine = tts ?: return answer(result, "noVoice")
        val locale = if (lang == "ar") Locale("ar", "EG") else Locale("en")
        if (engine.setLanguage(locale) < TextToSpeech.LANG_AVAILABLE) return answer(result, "noVoice")
        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
            override fun onStart(id: String?) {}
            override fun onDone(id: String?) = finished()

            @Deprecated("Deprecated in Java")
            override fun onError(id: String?) = finished()

            private fun finished() {
                main.post { dropFocus() }
                tell("spoken")
            }
        })
        takeFocus()
        val said = engine.speak(text.take(TextToSpeech.getMaxSpeechInputLength() - 1), TextToSpeech.QUEUE_FLUSH, null, "coach")
        if (said == TextToSpeech.SUCCESS) {
            answer(result, "ok")
        } else {
            dropFocus()
            answer(result, "noVoice")
        }
    }

    fun release() {
        channel.setMethodCallHandler(null)
        asking = null
        stopRecording()
        stopPlaying()
        tts?.shutdown()
        tts = null
        ttsReady = false
        coach.release()
    }
}
