package com.marwanabdulhady.korrasti

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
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
    private var shareChannel: MethodChannel? = null
    private var initialSharedText: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
        // Text shared from other apps (ACTION_SEND): no permission involved,
        // the user picked us in the system share sheet.
        initialSharedText = sharedTextFrom(intent)
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "muslim_leader/share")
        shareChannel?.setMethodCallHandler { call, result ->
            if (call.method == "initialSharedText") {
                result.success(initialSharedText)
                initialSharedText = null
            } else {
                result.notImplemented()
            }
        }
        // Health reading (muslim_leader/health): contract in
        // lib/services/platform_health_source.dart. Health Connect reads
        // need the Jetpack connect-client dependency, which is not in the
        // build yet (no new dependency without approval), so this handler
        // honestly reports availability instead of pretending to read:
        // providerMissing when no Health Connect provider is present,
        // notWired when one is. No health permission is declared in the
        // manifest until the reader actually ships — declaring one we do
        // not use is exactly what Play reviews hard. Wiring steps:
        // docs/health-native-reading.md.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "muslim_leader/health").setMethodCallHandler { call, result ->
            when (call.method) {
                "availability" -> result.success(
                    if (healthConnectProviderPresent()) "notWired" else "providerMissing"
                )
                "requestPermission" -> result.success(false)
                "readToday" -> result.error("not_wired", "Health Connect reader not wired yet", null)
                else -> result.notImplemented()
            }
        }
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

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val text = sharedTextFrom(intent)
        if (text != null) {
            shareChannel?.invokeMethod("sharedText", text)
        }
    }

    private fun sharedTextFrom(intent: Intent?): String? {
        if (intent?.action == Intent.ACTION_VIEW) {
            val uri = intent.dataString
            return if (uri != null && uri.startsWith("muslimtracker://")) uri else null
        }
        if (intent?.action != Intent.ACTION_SEND) return null
        if (intent.type?.startsWith("text/") != true) return null
        val text = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim()
        return if (text.isNullOrEmpty()) null else text
    }

    // Android 14+ ships Health Connect in the system image; older phones
    // use the provider APK. Presence only — reading needs connect-client.
    private fun healthConnectProviderPresent(): Boolean {
        if (Build.VERSION.SDK_INT >= 34) return true
        return try {
            packageManager.getPackageInfo("com.google.android.apps.healthdata", 0)
            true
        } catch (e: PackageManager.NameNotFoundException) {
            false
        }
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
        }
    }
}
