package com.marwanabdulhady.korrasti

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL

/**
 * Tells of a knock while ونس is closed. There is no push service: the phone asks now and then, as
 * often as Android lets a job run, which is every 15 minutes at best and far less for an app that
 * is hardly opened. It asks with a key of its own that answers only "who is at my door", never
 * with the account.
 */
object Knocks {
    private const val JOB = 7301
    private const val CHANNEL = "at_the_door"
    private val WORDS = listOf("channel", "title", "him", "her", "openTitle", "open")

    fun prefs(context: Context): SharedPreferences = context.getSharedPreferences("knocks", Context.MODE_PRIVATE)

    fun attach(context: Context, messenger: BinaryMessenger) {
        val app = context.applicationContext
        MethodChannel(messenger, "muslim_leader/knocks").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val edit = prefs(app).edit()
                    for (k in listOf("url", "anon", "key") + WORDS) edit.putString(k, call.argument<String>(k))
                    edit.apply()
                    start(app)
                    result.success(null)
                }
                "stop" -> {
                    (app.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler).cancel(JOB)
                    (app.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).let { n ->
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) n.deleteNotificationChannel(CHANNEL)
                    }
                    prefs(app).edit().clear().apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun start(context: Context) {
        val jobs = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
        if (jobs.allPendingJobs.any { it.id == JOB }) return // already asking
        jobs.schedule(
            JobInfo.Builder(JOB, ComponentName(context, KnockJob::class.java))
                .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                .setPeriodic(15 * 60 * 1000L)
                .setPersisted(true)
                .build()
        )
    }

    /** Asks once, and tells of what is new. True when it should be tried again soon. */
    fun look(context: Context): Boolean {
        val p = prefs(context)
        val url = p.getString("url", null) ?: return false
        val key = p.getString("key", null) ?: return false
        if (!url.startsWith("https://")) return false
        val answer = ask("$url/rest/v1/rpc/at_the_door", p.getString("anon", "") ?: "", key) ?: return true
        if (!answer.optBoolean("known")) { // signed out somewhere else, or the key was dropped
            (context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler).cancel(JOB)
            return false
        }
        val seen = p.getStringSet("seen", emptySet()) ?: emptySet()
        val now = HashSet<String>()
        each(answer.optJSONArray("knocks")) { k ->
            val id = "k" + k.optString("id")
            now.add(id)
            if (id !in seen) {
                val her = k.optString("avatar") in setOf("👩", "🧕", "👧", "👵")
                tell(context, p, id, fill(p.getString("title", ""), k), fill(p.getString(if (her) "her" else "him", ""), k), "wanas://knock/#" + k.optString("kind"))
            }
        }
        each(answer.optJSONArray("opened")) { k ->
            val id = "o" + k.optString("id")
            now.add(id)
            if (id !in seen) tell(context, p, id, p.getString("openTitle", "") ?: "", fill(p.getString("open", ""), k), "wanas://in/#" + k.optString("kind"))
        }
        p.edit().putStringSet("seen", now).apply()
        return false
    }

    private inline fun each(all: JSONArray?, run: (JSONObject) -> Unit) {
        if (all == null) return
        for (i in 0 until minOf(all.length(), 20)) all.optJSONObject(i)?.let(run)
    }

    private fun fill(words: String?, k: JSONObject) =
        (words ?: "").replace("{name}", k.optString("name").take(40)).replace("{circle}", k.optString("circle").take(40))

    private fun ask(address: String, anon: String, key: String): JSONObject? {
        val c = URL(address).openConnection() as HttpURLConnection
        return try {
            c.requestMethod = "POST"
            c.connectTimeout = 15000
            c.readTimeout = 15000
            c.doOutput = true
            c.instanceFollowRedirects = false
            c.setRequestProperty("Content-Type", "application/json")
            c.setRequestProperty("apikey", anon)
            c.setRequestProperty("Authorization", "Bearer $anon")
            c.outputStream.use { it.write(JSONObject().put("p_key", key).toString().toByteArray()) }
            if (c.responseCode != 200) null else JSONObject(c.inputStream.bufferedReader().use { it.readText().take(20000) })
        } catch (e: Exception) {
            null
        } finally {
            c.disconnect()
        }
    }

    private fun tell(context: Context, p: SharedPreferences, id: String, title: String, text: String, opens: String) {
        if (FloatingCoachService.appInFront) return // the app itself is saying it
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, p.getString("channel", "ونس"), NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val tap = PendingIntent.getActivity(
            context,
            id.hashCode(),
            Intent(Intent.ACTION_VIEW, Uri.parse(opens), context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        manager.notify(
            "knock", id.hashCode(),
            builder.setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(text)
                .setVisibility(Notification.VISIBILITY_PRIVATE) // no name on a locked screen
                .setContentIntent(tap)
                .setAutoCancel(true)
                .build()
        )
    }
}

class KnockJob : JobService() {
    override fun onStartJob(params: JobParameters): Boolean {
        Thread {
            val again = try {
                Knocks.look(applicationContext)
            } catch (e: Exception) {
                false
            }
            jobFinished(params, again)
        }.start()
        return true
    }

    override fun onStopJob(params: JobParameters): Boolean = true
}
