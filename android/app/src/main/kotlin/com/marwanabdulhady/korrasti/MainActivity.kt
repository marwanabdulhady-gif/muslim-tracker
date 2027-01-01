package com.marwanabdulhady.korrasti

import android.Manifest
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.app.AppOpsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.os.Process
import android.provider.Settings
import java.util.Calendar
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

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Digital wellbeing: aggregate foreground time per app for today.
        // Only works after the user grants usage access in system Settings;
        // the numbers never leave the phone.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "muslim_leader/usage").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasUsageAccess" -> result.success(hasUsageAccess())
                "openUsageAccessSettings" -> result.success(openUsageAccessSettings())
                "todayUsage" -> {
                    val now = System.currentTimeMillis()
                    val begin = (call.argument<Number>("beginMs") ?: startOfToday(now)).toLong()
                    val end = (call.argument<Number>("endMs") ?: now).toLong()
                    Thread {
                        try {
                            val data = readTodayUsage(begin, end)
                            runOnUiThread { result.success(data) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("usage_failed", e.message, null) }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
        sounds = PaperSounds(applicationContext, flutterEngine.dartExecutor.binaryMessenger)
        voice = Voice(this, flutterEngine.dartExecutor.binaryMessenger)
        // The drawings rest sooner while the phone is saving its battery.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "muslim_leader/power").setMethodCallHandler { call, result ->
            if (call.method == "saving") {
                result.success((getSystemService(POWER_SERVICE) as PowerManager).isPowerSaveMode)
            } else {
                result.notImplemented()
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

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        sounds?.release()
        sounds = null
        voice?.release()
        voice = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private fun startOfToday(now: Long): Long {
        val cal = Calendar.getInstance()
        cal.timeInMillis = now
        cal.set(Calendar.HOUR_OF_DAY, 0)
        cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        return cal.timeInMillis
    }

    private fun hasUsageAccess(): Boolean {
        return try {
            val appOps = getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
            @Suppress("DEPRECATION")
            val mode = appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
            mode == AppOpsManager.MODE_ALLOWED
        } catch (_: Exception) {
            false
        }
    }

    private fun openUsageAccessSettings(): Boolean {
        return try {
            val intent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                data = Uri.parse("package:$packageName")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                )
                true
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun readTodayUsage(begin: Long, end: Long): Map<String, Any> {
        if (!hasUsageAccess()) {
            return mapOf("granted" to false, "apps" to emptyList<Any>())
        }
        val manager = getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager
            ?: return mapOf("granted" to false, "apps" to emptyList<Any>())
        val stats = manager.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, begin, end)
            ?: emptyList()
        val pm = packageManager
        val apps = stats
            .filter { it.packageName.isNotBlank() && it.totalTimeInForeground > 0 }
            .sortedByDescending { it.totalTimeInForeground }
            .map { stat ->
                val label = try {
                    pm.getApplicationLabel(pm.getApplicationInfo(stat.packageName, 0)).toString()
                } catch (_: Exception) {
                    stat.packageName
                }
                mapOf(
                    "packageName" to stat.packageName,
                    "label" to label,
                    "foregroundMs" to stat.totalTimeInForeground,
                    "lastUsedMs" to stat.lastTimeUsed
                )
            }
        return mapOf("granted" to true, "apps" to apps)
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
