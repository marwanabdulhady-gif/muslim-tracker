package com.marwanabdulhady.korrasti

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.Process
import android.os.SystemClock
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Bridges to the phone. Reads bank text messages for the expense tracker. Only runs when the user
 * turns it on in the app and allows the permission; nothing leaves the phone.
 */
class MainActivity : FlutterActivity() {
    private val channel = "muslim_leader/sms"
    private val requestCode = 4207
    private var pending: MethodChannel.Result? = null
    private var sounds: PaperSounds? = null
    private var voice: Voice? = null
    private var adhan: AdhanBridge? = null
    private var lock: PhoneLock? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        sounds = PaperSounds(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        voice = Voice(this, flutterEngine.dartExecutor.binaryMessenger)
        adhan = AdhanBridge(this, flutterEngine.dartExecutor.binaryMessenger)
        lock = PhoneLock(this, flutterEngine.dartExecutor.binaryMessenger)
        // The drawings rest sooner while the phone is saving its battery. And how long the app
        // has been running, for the times of its opening (StartTimes, shown in test builds).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "muslim_leader/power").setMethodCallHandler { call, result ->
            when (call.method) {
                "saving" -> result.success((getSystemService(POWER_SERVICE) as PowerManager).isPowerSaveMode)
                "upFor" -> result.success(
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) SystemClock.elapsedRealtime() - Process.getStartElapsedRealtime() else null
                )
                else -> result.notImplemented()
            }
        }
        // Keeps the screen on while a model for the offline coach downloads.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "muslim_leader/screen").setMethodCallHandler { call, result ->
            if (call.method == "keepOn") {
                if (call.arguments == true) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        SharedText.attach(flutterEngine.dartExecutor.binaryMessenger)
        FloatingCoach.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        Wellbeing.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        Knocks.attach(this, flutterEngine.dartExecutor.binaryMessenger)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPermission" -> result.success(granted())
                "requestPermission" -> {
                    if (granted()) {
                        result.success(true)
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                        pending?.success(false)
                        pending = result
                        requestPermissions(arrayOf(Manifest.permission.READ_SMS), requestCode)
                    } else {
                        result.success(true)
                    }
                }
                "read" -> {
                    if (!granted()) {
                        result.error("denied", "READ_SMS not granted", null)
                    } else {
                        val since = (call.argument<Number>("since") ?: 0).toLong()
                        val limit = (call.argument<Number>("limit") ?: 400).toInt()
                        Thread {
                            try {
                                val list = readInbox(since, limit)
                                runOnUiThread { result.success(list) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("read_failed", e.message, null) }
                            }
                        }.start()
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onStart() {
        super.onStart()
        FloatingCoachService.appInFront = true
        FloatingCoach.start(this) // in case the phone had closed it
    }

    override fun onStop() {
        FloatingCoachService.appInFront = false
        super.onStop()
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        FloatingCoach.detach()
        sounds?.release()
        sounds = null
        voice?.release()
        voice = null
        adhan?.release()
        adhan = null
        lock?.release()
        lock = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        adhan?.onNewIntent(intent)
    }

    @Deprecated("The Flutter activity has no newer way")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == AdhanBridge.PICK_CODE) adhan?.onPicked(resultCode, data)
        if (requestCode == PhoneLock.CODE) lock?.onResult(resultCode)
    }

    private fun granted(): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M ||
            checkSelfPermission(Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED

    private fun readInbox(since: Long, limit: Int): List<Map<String, Any>> {
        val out = ArrayList<Map<String, Any>>()
        val cursor = contentResolver.query(
            Uri.parse("content://sms/inbox"),
            arrayOf("address", "body", "date"),
            "date > ?",
            arrayOf(since.toString()),
            "date DESC"
        ) ?: return out
        cursor.use {
            val a = it.getColumnIndex("address")
            val b = it.getColumnIndex("body")
            val d = it.getColumnIndex("date")
            while (it.moveToNext() && out.size < limit) {
                out.add(
                    mapOf(
                        "sender" to (it.getString(a) ?: ""),
                        "body" to (it.getString(b) ?: ""),
                        "date" to it.getLong(d)
                    )
                )
            }
        }
        return out
    }

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == requestCode) {
            pending?.success(results.isNotEmpty() && results[0] == PackageManager.PERMISSION_GRANTED)
            pending = null
        } else if (code == Voice.PERMISSION_CODE) {
            voice?.onPermission(results.isNotEmpty() && results[0] == PackageManager.PERMISSION_GRANTED)
        }
    }
}
