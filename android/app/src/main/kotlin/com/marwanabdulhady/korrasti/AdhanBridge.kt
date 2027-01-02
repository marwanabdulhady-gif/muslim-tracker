package com.marwanabdulhady.korrasti

import android.app.Activity
import android.content.Intent
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.provider.OpenableColumns
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** The app's side of the adhan: hands over the plan, tries a file out, picks a file. */
class AdhanBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "korrasti/adhan")
    private var preview: MediaPlayer? = null
    private var picking: MethodChannel.Result? = null
    private var slot = ""

    init {
        Adhan.onSounding = { channel.invokeMethod("sounding", it) }
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "plan" -> {
                    Adhan.save(activity.applicationContext, call.arguments as String)
                    result.success(null)
                }
                "trial" -> {
                    Adhan.saveTrial(activity.applicationContext, call.arguments as String)
                    result.success(null)
                }
                "stop" -> {
                    Adhan.stop(activity.applicationContext)
                    result.success(null)
                }
                "sounding" -> result.success(Adhan.sounding)
                // What a tap on the adhan's note opened the app for, once.
                "opened" -> {
                    result.success(activity.intent?.getStringExtra(Adhan.EXTRA))
                    activity.intent?.removeExtra(Adhan.EXTRA)
                }
                "works" -> result.success(Adhan.works)
                "canBeOnTime" -> result.success(Adhan.canBeOnTime(activity))
                "askOnTime" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        activity.startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.parse("package:${activity.packageName}")))
                    }
                    result.success(null)
                }
                "maker" -> result.success(Build.MANUFACTURER.lowercase())
                "listen" -> {
                    endPreview()
                    val volume = (call.argument<Double>("volume") ?: 0.5).toFloat()
                    val p = Adhan.player(activity, call.argument<String>("file") ?: "")
                    if (p != null) {
                        preview = p
                        p.setVolume(volume, volume)
                        p.setOnCompletionListener {
                            endPreview()
                            channel.invokeMethod("listened", null)
                        }
                        p.start()
                    }
                    result.success(p != null)
                }
                "endListen" -> {
                    endPreview()
                    result.success(null)
                }
                "pick" -> {
                    picking?.success(null)
                    picking = result
                    slot = call.arguments as String
                    val pick = Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("audio/*")
                    try {
                        activity.startActivityForResult(pick, PICK_CODE)
                    } catch (e: Exception) {
                        picking = null
                        result.error("no_picker", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun onNewIntent(intent: Intent) {
        intent.getStringExtra(Adhan.EXTRA)?.let { channel.invokeMethod("opened", it) }
        intent.removeExtra(Adhan.EXTRA)
    }

    /** Keeps a copy, so the adhan still sounds if the file is moved or deleted. */
    fun onPicked(code: Int, data: Intent?) {
        val result = picking ?: return
        picking = null
        val uri = data?.data
        if (code != Activity.RESULT_OK || uri == null) return result.success(null)
        val into = Adhan.ownFile(activity, slot)
        Thread {
            val copy = File(into.path + ".new")
            val name = try {
                activity.contentResolver.openInputStream(uri)!!.use { from ->
                    copy.outputStream().use { to ->
                        val buffer = ByteArray(64 * 1024)
                        var total = 0L
                        while (true) {
                            val n = from.read(buffer)
                            if (n < 0) break
                            total += n
                            require(total <= MAX_BYTES) { "too big" }
                            to.write(buffer, 0, n)
                        }
                    }
                }
                val p = MediaPlayer()
                try {
                    p.setDataSource(copy.path)
                    p.prepare()
                } finally {
                    p.release()
                }
                check(copy.renameTo(into))
                activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                    ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "♪"
            } catch (e: Exception) {
                copy.delete()
                null
            }
            activity.runOnUiThread { if (name != null) result.success(name) else result.error("unplayable", null, null) }
        }.start()
    }

    private fun endPreview() {
        preview?.release()
        preview = null
    }

    fun release() {
        endPreview()
        Adhan.onSounding = null
        channel.setMethodCallHandler(null)
    }

    companion object {
        const val PICK_CODE = 4231
        private const val MAX_BYTES = 30L * 1024 * 1024
    }
}
