package com.marwanabdulhady.korrasti

import android.animation.ObjectAnimator
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.app.Activity
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.SharedPreferences
import android.content.pm.ServiceInfo
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.PointF
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import android.util.Log
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.VelocityTracker
import android.util.TypedValue
import android.view.View
import android.view.ViewConfiguration
import android.view.ViewGroup
import android.view.ViewTreeObserver
import android.view.WindowInsets
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.animation.AccelerateInterpolator
import android.view.animation.DecelerateInterpolator
import android.view.animation.LinearInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import android.window.OnBackInvokedDispatcher
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.roundToInt

/**
 * The coach as a small round button over other apps. Off until the user turns it on.
 *
 * The app draws the button and the day's page as pictures (same pen, same handwriting) and leaves
 * them here, so nothing of the app has to run while the button waits: no timers, no animation.
 * The day shows only after a tap, and never over the lock screen.
 */
object FloatingCoach {
    private const val PREFS = "floating_coach"
    private const val ORB = "orb"
    private const val DAY = "day"
    private const val NEW_DAY = "new_day"
    private const val OPEN = "open"
    private const val HIDE = "hide"
    private val pictures = listOf(ORB, DAY, NEW_DAY, OPEN, HIDE)

    fun prefs(context: Context): SharedPreferences = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun allowed(context: Context): Boolean =
        Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(context)

    fun isOn(context: Context): Boolean = prefs(context).getBoolean("on", false) && allowed(context)

    // Never in a cloud or phone-to-phone copy.
    private fun file(context: Context, name: String) = File(context.noBackupFilesDir, "floating_$name.png")

    fun picture(context: Context, name: String): Bitmap? = BitmapFactory.decodeFile(file(context, name).path)

    fun has(context: Context, name: String) = file(context, name).exists()

    fun orb(context: Context) = picture(context, ORB)
    fun openLabel(context: Context) = picture(context, OPEN)
    fun hideLabel(context: Context) = picture(context, HIDE)

    fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    /** The page to show now, with its words: after midnight, not yesterday's. */
    fun page(context: Context): Pair<Bitmap?, String> {
        val today = today()
        val p = prefs(context)
        return if (p.getString("date", "") == today) {
            picture(context, DAY) to (p.getString("dayWords", "") ?: "")
        } else {
            picture(context, NEW_DAY) to (p.getString("newDayWords", "") ?: "")
        }
    }

    fun word(context: Context, key: String): String = prefs(context).getString(key, "") ?: ""

    fun start(context: Context) {
        if (!isOn(context)) return
        val intent = Intent(context, FloatingCoachService::class.java)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) context.startForegroundService(intent) else context.startService(intent)
        } catch (e: IllegalStateException) {
            // Android refused a start from the background; the next opening of the app tries again.
            Log.w("FloatingCoach", "not started: ${e.message}")
        }
    }

    private var app: MethodChannel? = null

    /** Lets the app know, if it is still in memory. */
    fun tellApp(what: String) = app?.invokeMethod(what, null)

    fun detach() {
        app = null
    }

    private fun write(context: Context, name: String, bytes: ByteArray) {
        val target = file(context, name)
        val part = File(target.path + ".part")
        part.writeBytes(bytes)
        part.renameTo(target)
    }

    fun turnOff(context: Context) {
        prefs(context).edit().putBoolean("on", false).apply()
        context.stopService(Intent(context, FloatingCoachService::class.java))
    }

    private fun drawn(context: Context): Set<String> = prefs(context).getStringSet("drawn", null).orEmpty()

    /** The questions' pictures that are here already; none when the set called [art] is a new one. */
    private fun startArt(context: Context, art: String): List<String> {
        if (word(context, "art") != art) {
            prefs(context).edit().putString("art", art).remove("drawn").apply()
            FloatingActs.forget()
        }
        return drawn(context).toList()
    }

    private fun save(context: Context, args: Map<*, *>) {
        for (name in pictures) {
            val bytes = args[name] as? ByteArray ?: continue
            write(context, name, bytes)
        }
        val cups = word(context, "cups").toIntOrNull() ?: 0
        val now = ((args["words"] as? Map<*, *>)?.get("cups") as? String)?.toIntOrNull() ?: 0
        if (now > cups) FloatingAsks.drank(context, System.currentTimeMillis())
        val edit = prefs(context).edit()
        for ((k, v) in (args["words"] as? Map<*, *>).orEmpty()) edit.putString(k as String, v as String)
        edit.apply()
        FloatingAsks.pageDrawn(context)
        FloatingCoachService.running?.refresh()
    }

    /** Turned off and every trace of the day removed (signing out, deleting the account). */
    private fun clear(context: Context) {
        turnOff(context)
        context.noBackupFilesDir.listFiles { f -> f.name.startsWith("floating_") }?.forEach { it.delete() }
        prefs(context).edit().clear().apply()
        FloatingAsks.clear(context)
        FloatingLife.clear(context)
    }

    fun attach(activity: Activity, messenger: BinaryMessenger) {
        val context = activity.applicationContext
        val channel = MethodChannel(messenger, "muslim_leader/floating")
        app = channel
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "answers" -> result.success(FloatingAsks.answers(context))
                "written" -> {
                    FloatingAsks.written(context, call.arguments as List<*>)
                    result.success(null)
                }
                "opens" -> result.success(FloatingAsks.takeOpen(context))
                "art" -> result.success(startArt(context, call.arguments as String))
                "saveArt" -> {
                    val args = call.arguments as Map<*, *>
                    // Not a late one, from before the look or the user changed.
                    if (args["art"] == word(context, "art")) {
                        val name = args["name"] as String
                        write(context, name, args["picture"] as ByteArray)
                        if (name.startsWith("act_")) FloatingActs.forget()
                        prefs(context).edit().putStringSet("drawn", drawn(context) + name).apply()
                    }
                    result.success(null)
                }
                "plan" -> {
                    FloatingAsks.save(context, call.arguments as? Map<*, *>)
                    FloatingCoachService.running?.refresh()
                    result.success(null)
                }
                "rest" -> result.success(FloatingAsks.lastRest(context))
                "endRest" -> {
                    FloatingAsks.endRest(context)
                    result.success(null)
                }
                "allowed" -> result.success(allowed(context))
                "isOn" -> result.success(isOn(context))
                "askPermission" -> {
                    open(activity, Settings.ACTION_MANAGE_OVERLAY_PERMISSION)
                    result.success(null)
                }
                "appInfo" -> {
                    open(activity, Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                    result.success(null)
                }
                "save" -> {
                    save(context, call.arguments as Map<*, *>)
                    result.success(null)
                }
                "turnOn" -> {
                    prefs(context).edit().putBoolean("on", true).apply()
                    // Asked for again, it doesn't sleep on until fajr.
                    if (FloatingAsks.isGone(context)) FloatingAsks.sayGoodNight(context, 0)
                    start(context)
                    result.success(isOn(context))
                }
                "turnOff" -> {
                    turnOff(context)
                    result.success(null)
                }
                "clear" -> {
                    clear(context)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun open(activity: Activity, action: String) {
        val app = Uri.parse("package:${activity.packageName}")
        try {
            activity.startActivity(Intent(action, app))
        } catch (e: Exception) {
            // Some phones have no page for one app; the general settings always open.
            activity.startActivity(Intent(Settings.ACTION_SETTINGS))
        }
    }
}

/** Puts the button back after the phone restarts or the app is updated. */
class FloatingCoachBoot : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        when (intent?.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED -> {
                FloatingCoach.start(context)
                FloatingAsks.setAlarm(context)
            }
        }
    }
}

/** Holds the button on the screen. */
class FloatingCoachService : Service() {
    companion object {
        var running: FloatingCoachService? = null
            private set

        /** The app itself is on screen, where the coach already has its place. */
        var appInFront = false
            set(value) {
                field = value
                running?.refresh()
            }

        private const val HIDE = "hide"
        private const val CHANNEL = "floating_coach"
        private const val NOTE_ID = 7301
        private const val OVER = 15f
        private const val FOLD = 200L // how long something takes to close
        private const val NIGHT = 14_000L // how long «good night» is offered
        private const val LIFE = 25_000L // between the small things the coach does by itself
        private const val STRIDE = 76f // dp a second, as its feet go in act_stroll
        private const val OUT = 76 // dp from the edge, on a walk
        private const val STAND = 58 // and where it stands to ask something
    }

    private lateinit var windows: WindowManager
    private val main = Handler(Looper.getMainLooper())
    private var orb: Body? = null
    private var orbAt: WindowManager.LayoutParams? = null
    private var card: FrameLayout? = null
    private var hero: Actor? = null // the coach on the open page
    private var door: FrameLayout? = null
    private var target: View? = null // the door, while it's open
    private var caught: View? = null // the bed or the ✕ it is held over
    private var before: String? = null // the moment it was in when last looked
    private var counting: (() -> Unit)? = null // every tap is one more, while the user counts dhikr
    private var arc: FloatingArc? = null // the string of lanterns, while it hangs
    private var glow: View? = null // the light of the lantern it carries
    private var leaving = false // it is saying good night
    private val morning = Runnable {
        // Back from its good night, and only to somebody who is there.
        if (orb == null && !appInFront && !(getSystemService(KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked) refresh()
    }
    private val arcOver = Runnable { arc?.close() }
    private var badge = false // only the card in its hand is there, above the keyboard
    private var gliding: ValueAnimator? = null

    private var tag: View? = null // a few words beside the coach, before any note
    private var question: Swipe? = null // the open note
    private var said: LinearLayout? = null // what is written on it
    private val flying = mutableSetOf<View>() // paper between it and the coach
    private var untold = false // answered, but it can still be taken back
    private val ask = Runnable { askNow() }
    private val onTime = Runnable { askNow() }
    private val hush = Runnable {
        val alone = leftAlone()
        closeQuestion()
        if (alone) orb?.actor?.play("sleepy")
    }
    private val tuck = Runnable { tuckAway() }
    private val live = Runnable { doSomething() }
    private val hum by lazy { FloatingHum(this) }
    private val tap = Runnable {
        tapped = false
        orb?.performClick()
    }
    private var tapped = false // once; the second may still come

    private var inward = 0 // dp from its place at the edge, when it has walked out
    private var lying: Actor? = null // asleep on the floor, while the phone rests too
    private var laidAt = 0L
    private var waking = false // up again, and not home yet
    private var plant: FrameLayout? = null // its pot with the new leaf
    private var offer: String? = null // what it said by itself, until somebody answers
    private var inHand = false // the phone is on and open
    private var calling = false
    private var hid = false
    private var callEar: Any? = null // OnModeChangedListener, from Android 12 on
    private val minute = Runnable { everyMinute() }
    private val inHandNow = Runnable { if (isAwake() && !isLocked()) pickUp() }
    private val shake by lazy { FloatingShake(this) { dizzy() } }

    private var probe: View? = null
    private var full = false // a video or a game has the whole screen
    private var keysTop = 0 // where the keyboard begins, while there is one

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> waitForQuestion()
                Intent.ACTION_SCREEN_OFF -> {
                    closeCard()
                    closeQuestion()
                    main.removeCallbacks(onTime)
                    main.removeCallbacks(live)
                    orb?.actor?.rest()
                    putAsleep()
                    if (leaving) removeOrb() // gone already
                    FloatingActs.forget()
                }
                else -> {
                    closeCard()
                    closeQuestion()
                    main.removeCallbacks(morning)
                    morning.run()
                    liveIn(4000)
                    lookForQuestion(3000)
                    waitForQuestion()
                    when {
                        isLocked() -> {}
                        // Lit by a message, on a phone without a lock: only if it stays on is somebody there.
                        intent?.action == Intent.ACTION_SCREEN_ON && FloatingLife.isResting(context) -> main.postDelayed(inHandNow, 6000)
                        else -> pickUp()
                    }
                }
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windows = getSystemService(WINDOW_SERVICE) as WindowManager
        registerReceiver(
            screen,
            IntentFilter(Intent.ACTION_SCREEN_OFF).apply {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_USER_PRESENT)
                addAction(Intent.ACTION_TIME_CHANGED)
                addAction(Intent.ACTION_TIMEZONE_CHANGED)
            },
        )
        running = this
        listenForCalls(true)
        if (!FloatingLife.hasVisited(this)) FloatingLife.visited(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                startForeground(NOTE_ID, note(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(NOTE_ID, note())
            }
        } catch (e: IllegalStateException) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (intent?.action == HIDE) {
            hideForGood()
            return START_NOT_STICKY
        }
        if (!FloatingCoach.isOn(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        refresh()
        if (isAwake() && !isLocked()) pickUp()
        return START_STICKY
    }

    override fun onDestroy() {
        running = null
        hum.release()
        unregisterReceiver(screen)
        main.removeCallbacks(ask)
        main.removeCallbacks(onTime)
        closeQuestion(quickly = true)
        closeCard()
        main.removeCallbacks(morning)
        main.removeCallbacks(minute)
        main.removeCallbacks(inHandNow)
        listenForCalls(false)
        flying.toList().forEach(::land)
        removeOrb()
        removeTarget()
        super.onDestroy()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        closeCard()
        closeQuestion(quickly = true)
        dropPlant()
        if (lying != null) lieDown(quickly = true)
        val at = orbAt ?: return
        orb?.let { place(at) }
        orb?.let { windows.updateViewLayout(it, at) }
    }

    /** Shows what should be showing now, with the newest pictures. */
    fun refresh() {
        if (!FloatingCoach.isOn(this)) {
            stopSelf()
            return
        }
        if (appInFront) {
            FloatingLife.visited(this)
            main.removeCallbacks(ask)
            closeQuestion(quickly = true)
            closeCard()
            removeOrb()
        } else {
            showOrb()
            lookForQuestion(1500)
        }
    }

    private fun hideForGood() {
        val bye = FloatingCoach.word(this, "hidden")
        FloatingCoach.turnOff(this)
        if (bye.isNotEmpty()) Toast.makeText(this, bye, Toast.LENGTH_LONG).show()
    }

    // ----------------------------------------------------------- the questions

    private fun lookForQuestion(wait: Long) {
        showSign()
        main.removeCallbacks(ask)
        main.postDelayed(ask, wait)
    }

    /**
     * Alarms may come many minutes late to save battery, so while the phone is in
     * use the button itself keeps the time. Nothing runs while the screen is off.
     */
    fun waitForQuestion() {
        main.removeCallbacks(onTime)
        if (!(getSystemService(POWER_SERVICE) as PowerManager).isInteractive) return
        val next = FloatingAsks.nextTime(this) ?: return
        main.postDelayed(onTime, next - System.currentTimeMillis() + 500)
    }

    /** Asks beside the coach, without covering or stopping what the user is doing. */
    private fun askNow(force: Boolean = false) {
        FloatingAsks.setAlarm(this)
        if (appInFront || card != null || arc != null || leaving || question != null || orb == null) return
        if (!(getSystemService(POWER_SERVICE) as PowerManager).isInteractive ||
            (getSystemService(KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked
        ) {
            FloatingAsks.notice(this)
            return
        }
        // Never into a phone call: later.
        if ((getSystemService(AUDIO_SERVICE) as AudioManager).mode != AudioManager.MODE_NORMAL) {
            main.postDelayed(ask, 5 * 60_000)
            return
        }
        if (keysTop > 0) return // asks when the keyboard goes
        if (lying != null || plant != null || waking) {
            main.postDelayed(ask, 12_000) // one thing at a time
            return
        }
        val now = (if (force) FloatingAsks.open(this).firstOrNull() else FloatingAsks.due(this)) ?: return
        offer = null
        if (!force && !full) {
            // First only a few words beside it, «الضهر أذّن»; the note opens on a tap. With no
            // words wanted over other apps, only its card.
            comeOut()
            showSign()
            val worship = now.about != "prayer" && now.about != "late"
            // Outside the prayers it has only so many words in a day; then its card says it.
            if (!FloatingAsks.wordless(this) && (!worship || FloatingLife.mayTalk(this, worship = true))) {
                showTag(now)
                if (worship) FloatingLife.said(this, FloatingLife.WORSHIP)
            }
            orb?.actor?.play(if (FloatingMoment.isFresh(now)) "rug" else "come", 2)
            FloatingAsks.asked(this, now)
            FloatingAsks.removeNotice(this)
            // Back half behind the edge after a while, its card still in hand.
            main.removeCallbacks(tuck)
            main.postDelayed(tuck, slow(90_000))
            liveIn(LIFE)
            return
        }
        dropTag()
        if (full) {
            // Only a prayer whose time is nearly over looks in on a video.
            if (FloatingMoment.isUrgent(this, now)) return peek()
            main.postDelayed(ask, 5 * 60_000)
            return
        }
        // As the prayer is called: an invitation, without a sound or a shake.
        val called = FloatingMoment.isFresh(now)
        val verse = if (!called && FloatingAsks.rounds(this, now) > 0) FloatingAsks.nextVerse(this, now, FloatingAsks.tone(this, now)) else null
        val tone = FloatingAsks.tone(this, now)
        val note = sheet()
        fill(note, now, verse)
        if (!showNote(note)) return
        val act = when {
            called -> "rug"
            FloatingMoment.isUrgent(this, now) -> "hurry"
            now.about == "late" -> "write"
            tone >= 3 -> "watch"
            tone == 2 -> "come"
            else -> "wave"
        }
        orb?.actor?.play(act, if (act == "rug" || act == "write") 1 else 2)
        FloatingAsks.asked(this, now)
        FloatingAsks.removeNotice(this)
        if (!called) buzz()
        hushIn(if (called) 30_000 else 60_000)
    }

    /** A few words beside the coach; a tap on them, or on it, opens the note. */
    private fun showTag(ask: Ask) {
        dropTag()
        val name = if (FloatingMoment.isFresh(ask)) "tag_${ask.key}_called" else "tag_${ask.key}"
        val picture = FloatingCoach.picture(this, name) ?: FloatingCoach.picture(this, "tag_${ask.key}") ?: return
        putTag(picture, ask.words.firstOrNull() ?: "", 90_000) { onTap() }
    }

    /** A slip of paper beside the coach, for [ms]. */
    private fun putTag(picture: Bitmap, words: String, ms: Long, late: () -> Unit = {}, tapped: () -> Unit): View? {
        val room = resources.displayMetrics.widthPixels - orbWide - dp(inward) - dp(6)
        val wide = minOf(dp(40) * picture.width / picture.height, room)
        val high = wide * picture.height / picture.width
        val view = ImageView(this).apply {
            setImageBitmap(picture)
            contentDescription = words
            setOnClickListener { tapped() }
        }
        val at = WindowManager.LayoutParams(
            wide, high, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = if (atLeft) orbWide + dp(inward) else resources.displayMetrics.widthPixels - orbWide - dp(inward) - wide
            y = home() + dp(16)
        }
        if (!add(view, at)) return null
        tag = view
        view.alpha = 0f
        view.translationX = dp(if (atLeft) -12 else 12).toFloat()
        view.animate().alpha(1f).translationX(0f).setDuration(260).start()
        // It goes by itself; the card in the coach's hand stays.
        main.postDelayed({
            if (tag === view) {
                dropTag()
                late()
            }
        }, slow(ms))
        return view
    }

    private fun dropTag() {
        val view = tag ?: return
        tag = null
        view.animate().alpha(0f).setDuration(160).withEndAction { try { windows.removeView(view) } catch (_: Exception) {} }.start()
    }

    /** Opens [note] out of the coach: it hangs from it, or stands on its head near the bottom of the screen. */
    private fun showNote(note: LinearLayout): Boolean {
        val orbY = home()
        note.measure(View.MeasureSpec.makeMeasureSpec(pageWidth, View.MeasureSpec.EXACTLY), View.MeasureSpec.UNSPECIFIED)
        val below = orbY + orbHigh + note.measuredHeight + dp(50) <= resources.displayMetrics.heightPixels
        val air = dp(12)
        val box = column().apply {
            clipToPadding = false
            setPadding(air, 0, air, 0)
            addView(note, LinearLayout.LayoutParams(pageWidth, LinearLayout.LayoutParams.WRAP_CONTENT))
        }
        val holder = Swipe(this, box) { flung ->
            if (flung) {
                leftAlone()
                closeQuestion()
            } else {
                hushIn(20_000)
            }
        }.apply {
            // Beside the coach, on its side of the screen, not across it.
            addView(box, FrameLayout.LayoutParams(pageWidth + 2 * air, FrameLayout.LayoutParams.WRAP_CONTENT, if (atLeft) Gravity.LEFT else Gravity.RIGHT).apply {
                if (atLeft) leftMargin = dp(20) else rightMargin = dp(20)
            })
        }
        val at = WindowManager.LayoutParams(
            // As wide as the screen, to be swept off it.
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.WRAP_CONTENT, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            y = if (below) orbY + orbHigh - dp(14) else (orbY - note.measuredHeight - dp(24)).coerceAtLeast(dp(30))
        }
        if (!below) {
            // The answer is shorter than the question: it still stands on the coach.
            holder.addOnLayoutChangeListener { v, _, _, _, _, _, _, _, _ ->
                val y = (orbY - v.height + dp(6)).coerceAtLeast(dp(30))
                if (y != at.y && question === holder) {
                    at.y = y
                    main.post { if (question === holder) windows.updateViewLayout(holder, at) }
                }
            }
        }
        if (!add(holder, at)) return false
        question = holder
        said = note
        main.removeCallbacks(live)
        comeOut(inward)
        box.alpha = 0f
        box.viewTreeObserver.addOnPreDrawListener(object : ViewTreeObserver.OnPreDrawListener {
            override fun onPreDraw(): Boolean {
                box.viewTreeObserver.removeOnPreDrawListener(this)
                if (!FloatingPaper.can(this@FloatingCoachService) || !fly(note, true) { box.alpha = 1f }) {
                    unfold(box, if (atLeft) dp(30).toFloat() else pageWidth - dp(6).toFloat(), if (below) 0f else note.height.toFloat())
                }
                return true
            }
        })
        return true
    }

    /**
     * The paper of [note] opens out of the coach's hand, or is crumpled back into it, in a window of its own
     * that is there only meanwhile. [then] comes with the paper open, or gone. False if it can't be shown.
     */
    private fun fly(note: View, opening: Boolean, then: () -> Unit): Boolean {
        val picture = FloatingPaper.pictureOf(note) ?: return false
        val hand = handOnScreen(opening) ?: return false
        val spot = IntArray(2)
        note.getLocationOnScreen(spot)
        val middle = PointF(spot[0] + note.width / 2f, spot[1] + note.height / 2f)
        val paper = FloatingPaper(this, picture, FloatingPaper.isHoly(note), middle, hand)
        val air = dp(34)
        val left = minOf(spot[0], hand.x.toInt()) - air
        val top = minOf(spot[1], hand.y.toInt()) - air
        val at = WindowManager.LayoutParams(
            maxOf(spot[0] + note.width, hand.x.toInt()) + air - left,
            maxOf(spot[1] + note.height, hand.y.toInt()) + air - top,
            overlayType(),
            // Android makes a window that lets touches through see-through as well; this one is gone in half a second.
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = left
            y = top
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                fitInsetsTypes = 0
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            }
        }
        if (!add(paper, at)) return false
        flying += paper
        paper.play(opening) {
            then()
            // The note itself is there first, so nothing blinks.
            main.postDelayed({ land(paper) }, if (opening) 50 else 0)
        }
        return true
    }

    private fun land(paper: View) {
        if (flying.remove(paper)) windows.removeView(paper)
    }

    /** Where its hand is, or will be once it has come [out] from behind the edge. */
    private fun handOnScreen(out: Boolean): PointF? {
        val body = orb ?: return null
        val spot = IntArray(2)
        body.getLocationOnScreen(spot)
        val x = if (out) edge(atLeft, false) else spot[0]
        return PointF(x + orbWide * if (atLeft) 0.62f else 0.38f, spot[1] + orbHigh * 0.6f)
    }

    /** Holds a note that can be swept away to either side. */
    @SuppressLint("ViewConstructor")
    private class Swipe(context: Context, val note: View, val done: (flung: Boolean) -> Unit) : FrameLayout(context) {
        private val slop = ViewConfiguration.get(context).scaledTouchSlop
        private var fromX = 0f
        private var fromY = 0f
        private var speed: VelocityTracker? = null

        private fun follow(e: MotionEvent) {
            if (e.actionMasked == MotionEvent.ACTION_DOWN) {
                fromX = e.x
                fromY = e.y
                speed?.recycle()
                speed = VelocityTracker.obtain()
            }
            speed?.addMovement(e)
        }

        override fun onInterceptTouchEvent(e: MotionEvent): Boolean {
            follow(e)
            return e.actionMasked == MotionEvent.ACTION_MOVE && abs(e.x - fromX) > slop && abs(e.x - fromX) > abs(e.y - fromY)
        }

        @SuppressLint("ClickableViewAccessibility") // nothing here to click
        override fun onTouchEvent(e: MotionEvent): Boolean {
            if (e.actionMasked != MotionEvent.ACTION_DOWN) follow(e)
            when (e.actionMasked) {
                MotionEvent.ACTION_MOVE -> {
                    val dx = e.x - fromX
                    note.translationX = dx
                    note.rotation = dx / width * 8
                    note.alpha = 1 - 0.6f * abs(dx) / width
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    speed?.computeCurrentVelocity(1000)
                    val vx = speed?.xVelocity ?: 0f
                    speed?.recycle()
                    speed = null
                    val dx = note.translationX
                    val off = e.actionMasked == MotionEvent.ACTION_UP &&
                        (abs(dx) > width * 0.3f || abs(vx) > 900 * resources.displayMetrics.density && vx * dx > 0)
                    if (off) {
                        note.animate().translationX(if (dx > 0) width.toFloat() else -width.toFloat()).alpha(0f).setDuration(180).start()
                    } else {
                        note.animate().translationX(0f).rotation(0f).alpha(1f).setDuration(260).setInterpolator(OvershootInterpolator(1.5f)).start()
                    }
                    done(off)
                }
            }
            return true
        }
    }

    private fun hushIn(ms: Long) {
        main.removeCallbacks(hush)
        main.postDelayed(hush, ms)
    }

    private fun buzz() {
        @Suppress("DEPRECATION")
        val v = getSystemService(VIBRATOR_SERVICE) as Vibrator
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            v.vibrate(VibrationEffect.createOneShot(40, VibrationEffect.DEFAULT_AMPLITUDE))
        }
    }

    /** The paper goes back to the coach's hand; [quickly] when it has somewhere else to be. */
    private fun closeQuestion(quickly: Boolean = false) {
        main.removeCallbacks(hush)
        val open = question ?: return
        val paper = said
        question = null
        said = null
        counting = null
        offer = null
        tellNow()
        lookForQuestion(4 * 60_000) // something else may be waiting its turn
        // Not when it was swept away, or is still on its way out.
        val still = open.note.translationX == 0f && open.note.alpha == 1f
        if (still && !quickly && paper != null && FloatingPaper.can(this) &&
            fly(paper, false) { if (question == null && card == null) rested() }
        ) {
            main.postDelayed({ windows.removeView(open) }, 50)
            return
        }
        flying.toList().forEach(::land)
        if (open.note.translationX == 0f) {
            open.note.animate().scaleX(0.4f).scaleY(0.4f).alpha(0f).setDuration(FOLD).setInterpolator(AccelerateInterpolator()).start()
        }
        main.postDelayed({ windows.removeView(open) }, slow(FOLD) + 20)
        rested()
    }

    /** What could be taken back is final now: the app may write it. */
    private fun tellNow() {
        if (!untold) return
        untold = false
        FloatingCoach.tellApp("answered")
    }

    /** The question, a verse if it's time for one, and the answers to tap. */
    private fun fill(into: LinearLayout, ask: Ask, verse: String?) {
        into.removeAllViews()
        val tone = FloatingAsks.tone(this, ask)
        val line = FloatingAsks.line(this, ask)
        val called = FloatingMoment.isFresh(ask)
        val urgent = FloatingMoment.isUrgent(this, ask)
        // With the minutes that are left, so written here and not drawn by the app.
        val live = when {
            called -> FloatingMoment.say(this, "say_adhan", ask)
            urgent -> FloatingMoment.say(this, if (tone >= 2) "say_urgent_firm" else "say_urgent", ask)
            else -> ""
        }
        if (live.isEmpty()) into.addPicture("ask_${ask.key}_$line", ask.words[line.coerceAtMost(ask.words.size - 1)]) else into.addText(live)
        if (ask.about == "prayer" && !urgent && ask.key != "isha") into.addText(FloatingMoment.say(this, "say_left", ask), 17f)
        val kind = if (ask.key == "late_quran") ask.key else ask.about
        if (verse != null) into.addPicture(verse, null)
        into.addView(
            row().apply {
                addButton(FloatingCoach.picture(context, "yes_$kind"), ask.yes, dp(62)) { box ->
                    FloatingAsks.answer(context, ask, tone, tell = false)
                    untold = true
                    // Glad along with them, in the way that suits it.
                    coach?.play(when (ask.about) { "prayer" -> "dua"; "quran" -> "read"; "late" -> "write"; else -> "jump" })
                    // The box is ticked first, and seen ticked.
                    FloatingCoach.picture(context, "ticked_$kind")?.let { (box as? ImageView)?.setImageBitmap(it) }
                    into.busy(true)
                    if (into === said) hushIn(10_000)
                    main.postDelayed({
                        into.busy(false)
                        if (into.isAttachedToWindow) thank(into, ask, tone, verse)
                    }, slow(420))
                }
            },
            wide(),
        )
        if (ask.about == "late") return lateToo(into, ask)
        into.addView(
            row().apply {
                if (ask.together.isNotEmpty()) {
                    addButton(FloatingCoach.picture(context, "together_${ask.about}"), ask.together) {
                        FloatingAsks.asked(context, ask)
                        if (ask.about == "prayer") FloatingAsks.pray(context)
                        FloatingAsks.openLater(context, if (ask.about == "azkar") ask.key else "together_${ask.about}")
                        closeQuestion()
                        closeCard()
                        openApp()
                    }
                }
                val prayer = ask.about == "prayer"
                fun later(minutes: Int) {
                    if (prayer) FloatingAsks.soon(context, ask, minutes) else FloatingAsks.later(context, ask)
                    coach?.play("thumb")
                    // Something good to hear on the way, unless it was just there.
                    reply(into, listOfNotNull("later_$tone", if (verse == null) FloatingAsks.nextVerse(context, ask, minOf(tone, 2)) else null), if (verse == null) 12_000 else 3500)
                }
                addButton(FloatingCoach.picture(context, if (prayer) "soon" else "not_yet"), ask.later) { later(5) }
                // In a meeting five minutes is short: half an hour, while the prayer's time has well over that left.
                if (prayer && ask.until - System.currentTimeMillis() > 50 * 60_000L) {
                    FloatingCoach.picture(context, "soon_long")?.let { picture -> addButton(picture, FloatingCoach.word(context, "soon_long")) { later(30) } }
                }
            },
            wide(),
        )
        if (ask.skip.isNotEmpty()) {
            into.addView(
                row().apply {
                    addButton(FloatingCoach.picture(context, if (ask.about == "prayer") "skip_prayer" else "skip"), ask.skip) {
                        FloatingAsks.skip(context, ask)
                        if (ask.about == "prayer" && FloatingAsks.restWords(context).isNotEmpty()) {
                            offerRest(into)
                        } else {
                            closeQuestion()
                            closeCard()
                        }
                    }
                },
                wide(),
            )
        }
    }

    /** What went by: it can go in the margin to be made up, or be left. */
    private fun lateToo(into: LinearLayout, ask: Ask) {
        into.addView(
            row().apply {
                if (ask.key != "late_quran") {
                    addButton(FloatingCoach.picture(context, "margin"), FloatingCoach.word(context, "margin")) {
                        FloatingAsks.margin(context, ask)
                        coach?.play("write")
                        answerWith(into, FloatingMoment.say(context, "say_margin"), 6000)
                    }
                }
                addButton(FloatingCoach.picture(context, "late_skip"), ask.skip) {
                    FloatingAsks.skip(context, ask)
                    coach?.play("thumb")
                    closeQuestion()
                    closeCard()
                }
            },
            wide(),
        )
    }

    /** What the coach says to a yes, and the way back from it. */
    private fun thank(into: LinearLayout, ask: Ask, tone: Int, verse: String?) {
        // The last of the day's five.
        val all = ask.about == "prayer" && System.currentTimeMillis() - FloatingAsks.allAt(this) < 5000
        when {
            ask.about == "late" -> answerWith(into, FloatingMoment.say(this, "say_kept"), 10_000)
            all -> answerWith(into, FloatingMoment.say(this, "say_all"), 10_000)
            else -> reply(into, listOf("done_${ask.key}_$tone"), 10_000)
        }
        if (all) coach?.play("cheer", 2)
        into.addView(
            row().apply {
                if (ask.about == "prayer") addButton(FloatingCoach.picture(context, "go_tasbih"), FloatingCoach.word(context, "go_tasbih")) { count(into) }
                addButton(FloatingCoach.picture(context, "undo"), FloatingCoach.word(context, "undo")) {
                    untold = false
                    FloatingAsks.undo(context, ask)
                    coach?.play("thumb")
                    into.setOnClickListener(null)
                    into.isClickable = false
                    fill(into, ask, verse)
                    into.stagger()
                    showSign()
                    if (into === said) hushIn(30_000)
                }
            },
            wide(),
        )
        into.stagger()
    }

    /** Nothing on it can be tapped while an answer is being written. */
    private fun ViewGroup.busy(on: Boolean) {
        for (i in 0 until childCount) {
            val v = getChildAt(i)
            v.isEnabled = !on
            (v as? ViewGroup)?.busy(on)
        }
    }

    /** Not praying these days: when to ask again, with no reason asked. Tomorrow unless something is tapped. */
    private fun offerRest(into: LinearLayout) {
        val words = FloatingAsks.restWords(this)
        reply(into, listOf("rest"), 20_000)
        into.getChildAt(0)?.contentDescription = words[0]
        into.addView(
            row().apply {
                for ((i, days) in listOf(1, 3, 7).withIndex()) {
                    addButton(FloatingCoach.picture(context, "rest_$days"), words[i + 1]) {
                        FloatingAsks.rest(context, days)
                        reply(into, listOf("rest_ok"), 4000)
                    }
                }
            },
            wide(),
        )
    }

    /** The coach's answer takes the question's place, then goes by itself. */
    private fun reply(into: LinearLayout, names: List<String>, ms: Long) {
        into.removeAllViews()
        for (n in names) into.addPicture(n, FloatingCoach.word(this, n).ifEmpty { null })
        soonGone(into, ms)
    }

    private fun answerWith(into: LinearLayout, words: String, ms: Long) {
        into.removeAllViews()
        into.addText(words)
        soonGone(into, ms)
    }

    private fun soonGone(into: LinearLayout, ms: Long) {
        into.stagger()
        into.setOnClickListener {
            closeQuestion()
            closeCard()
        }
        showSign()
        FloatingAsks.setAlarm(this)
        if (into === said) hushIn(ms)
    }

    // ------------------------------------------------ small things to do here

    /** A note with what [write] puts on it, instead of the one that is open. */
    private fun showPaper(ms: Long, write: (LinearLayout) -> Unit): Boolean {
        if (card != null) return false
        closeQuestion(quickly = true)
        val note = sheet()
        write(note)
        if (!showNote(note)) return false
        hushIn(ms)
        return true
    }

    /** [into] keeps its place and becomes something else. */
    private fun turnTo(into: LinearLayout, ms: Long) {
        into.setOnClickListener(null)
        into.isClickable = false
        into.stagger()
        if (into === said) hushIn(ms)
    }

    /** Two quick taps: whatever the coach is about is done, and there's a way back from it. */
    private fun logNow() {
        if (card != null) return
        val waiting = FloatingAsks.open(this).firstOrNull { it.about != "late" }
        if (waiting != null) {
            val tone = FloatingAsks.tone(this, waiting)
            FloatingAsks.answer(this, waiting, tone, tell = false)
            untold = true
            if (showPaper(10_000) { thank(it, waiting, tone, null) } && System.currentTimeMillis() - FloatingAsks.allAt(this) > 5000) {
                orb?.actor?.play(when (waiting.about) { "prayer" -> "dua"; "quran" -> "read"; else -> "jump" })
            }
            return
        }
        // What went by has more than one answer.
        if (FloatingMoment.now(this).id == "late" || !mayDrink()) return openCard()
        showPaper(10_000) { drink(it) }
    }

    private fun mayDrink() = "water" in FloatingCoach.word(this, "quick").split(',') && !FloatingAsks.fasting(this)

    /** A cup, together. */
    private fun drink(into: LinearLayout) {
        FloatingAsks.drink(this)
        untold = true
        answerWith(into, FloatingMoment.say(this, "say_drunk"), 10_000)
        into.addView(
            row().apply {
                addButton(FloatingCoach.picture(context, "undo"), FloatingCoach.word(context, "undo")) {
                    untold = false
                    FloatingAsks.undrink(context)
                    coach?.play("thumb")
                    closeQuestion()
                }
            },
            wide(),
        )
        orb?.actor?.play("water")
    }

    /** A tap: what waits is asked now, with its answers; with nothing waiting, three things for now. */
    private fun onTap() {
        if (leaving) return
        waking = false
        val by = offer
        if (by != null && tag != null && question == null) return takeUp(by)
        val offered = tag != null && tag === goodNight
        dropTag()
        if (offered) {
            main.removeCallbacks(putAway)
            shine(false)
            orb?.actor?.rest()
        }
        if (FloatingAsks.isQuiet(this)) return offerQuiet()
        // Late, with nothing left to ask: good night, and its usual things on the next tap.
        if (!offered && !badge && question == null && FloatingMoment.now(this).id == "night" && offerGoodNight()) return
        if (question == null && FloatingAsks.open(this).isNotEmpty()) {
            askNow(force = true)
            if (question != null) return
        }
        offerMenu()
    }

    // ------------------------------------------------------------ good night

    private var goodNight: View? = null // the slip that says it

    /** It takes out its lantern, with «تصبح على خير» beside it. Only ever after a tap. */
    private fun offerGoodNight(): Boolean {
        val slip = FloatingCoach.picture(this, "good_night") ?: return false
        val body = orb ?: return false
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        comeOut()
        body.sign.visibility = View.GONE
        goodNight = putTag(slip, FloatingCoach.word(this, "good_night"), NIGHT) { sayGoodNight() } ?: return false
        body.actor.play("carry", 1000)
        shine(true)
        main.postDelayed(putAway, slow(NIGHT))
        return true
    }

    /** Nobody said it: the lantern goes away again. */
    private val putAway = Runnable {
        shine(false)
        if (leaving || card != null || arc != null) return@Runnable
        orb?.actor?.rest()
        showSign()
        rested()
    }

    /** It sets its lantern down, the flame goes out, and it is gone until fajr. */
    private fun sayGoodNight() {
        val body = orb ?: return
        leaving = true
        dropTag()
        main.removeCallbacks(putAway)
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        FloatingAsks.sayGoodNight(this, FloatingAsks.nextFajr(this))
        main.postDelayed({ shine(false) }, slow(1700))
        body.actor.play("out", stay = true) {
            body.animate().alpha(0f).setDuration(1200).withEndAction {
                removeOrb()
                waitForMorning()
            }.start()
        }
    }

    /** While the phone is in use; otherwise the screen coming on brings it back. */
    private fun waitForMorning() {
        main.removeCallbacks(morning)
        main.postDelayed(morning, (FloatingAsks.goneUntil(this) - System.currentTimeMillis()).coerceAtLeast(0) + 1500)
    }

    /** The light of its lantern on what is around it. Nothing under it stops being touched. */
    private fun shine(on: Boolean) {
        glow?.let { old ->
            glow = null
            old.animate().alpha(0f).setDuration(500).withEndAction { try { windows.removeView(old) } catch (_: Exception) {} }.start()
        }
        if (!on) return
        val side = dp(170)
        val view = View(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                gradientType = GradientDrawable.RADIAL_GRADIENT
                gradientRadius = side / 2f
                colors = intArrayOf(Color.argb(120, 255, 207, 115), Color.argb(42, 255, 207, 115), Color.argb(0, 255, 207, 115))
            }
            alpha = 0f
        }
        val lamp = if (atLeft) dp(60) else resources.displayMetrics.widthPixels - dp(60)
        val at = WindowManager.LayoutParams(
            side, side, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = lamp - side / 2
            y = home() + dp(74) - side / 2
        }
        if (!add(view, at)) return
        glow = view
        view.animate().alpha(1f).setDuration(600).start()
    }

    // ------------------------------------------------------------ held down

    /** Held down: the four doors of «خفّف عنك» as lanterns around it, and the way to be left in quiet. */
    private fun openArc() {
        if (card != null || arc != null || leaving || lying != null) return
        val body = orb ?: return
        // Asleep, or only its card above the keyboard: as before. So too until the app has drawn the lanterns.
        if (badge || FloatingAsks.isQuiet(this) || !FloatingArc.ready(this)) return offerQuiet()
        closeQuestion(quickly = true)
        dropTag()
        main.removeCallbacks(putAway)
        shine(false)
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        gliding?.cancel()
        offer = null
        waking = false
        dropPlant()
        val spot = IntArray(2).also(body::getLocationOnScreen)
        val view = FloatingArc(
            this, atLeft, PointF(spot[0] + orbWide / 2f, spot[1] + orbHigh / 2f),
            pick = { goTo("ease:$it") },
            quiet = { offerQuiet() },
            away = ::arcGone,
        )
        val at = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, overlayType(),
            WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                fitInsetsTypes = 0
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            }
        }
        if (!add(view, at)) return offerQuiet()
        arc = view
        view.requestFocus()
        main.postDelayed({ if (arc === view) body.visibility = View.INVISIBLE }, 60)
        main.postDelayed(arcOver, slow(30_000))
    }

    private fun arcGone() {
        val view = arc ?: return
        arc = null
        main.removeCallbacks(arcOver)
        orb?.visibility = View.VISIBLE
        try { windows.removeView(view) } catch (_: Exception) {}
        if (hiding) return stepAside()
        comeOut()
        rested()
    }

    /** Three things it can do with the user wherever they are, and the way to the day. */
    private fun offerMenu() {
        if (FloatingAsks.isQuiet(this)) return offerQuiet()
        val things = listOfNotNull("calm", "tasbih", "water".takeIf { mayDrink() }, "talk").take(3)
        val shown = showPaper(20_000) { note ->
            note.addText(FloatingMoment.say(this, "say_menu"))
            note.addView(
                row().apply {
                    for (thing in things) {
                        val picture = FloatingCoach.picture(context, "quick_$thing") ?: continue
                        addView(
                            ImageView(context).apply {
                                setImageBitmap(picture)
                                contentDescription = FloatingCoach.word(context, "quick_$thing")
                                springy()
                                setOnClickListener {
                                    it.tick()
                                    when (thing) {
                                        "calm" -> calmDown(note, 1)
                                        "tasbih" -> count(note)
                                        "water" -> drink(note)
                                        else -> goTo("coach")
                                    }
                                }
                            },
                            LinearLayout.LayoutParams(dp(68), dp(68) * picture.height / picture.width).apply { setMargins(dp(3), 0, dp(3), 0) },
                        )
                    }
                },
                wide(),
            )
            note.addView(row().apply { addButton(FloatingCoach.picture(context, "more"), FloatingCoach.word(context, "more")) { closeQuestion(quickly = true); main.postDelayed({ openCard() }, slow(260)) } }, wide())
        }
        if (shown) orb?.actor?.play("wave")
    }

    /** Anger, or a bad thought: small steps, one at a time. */
    private fun calmDown(into: LinearLayout, step: Int) {
        into.removeAllViews()
        into.addText(FloatingMoment.say(this, "calm_$step"))
        val last = step == 4
        into.addView(
            row().apply {
                val name = if (last) "better" else "next"
                addButton(FloatingCoach.picture(context, name), FloatingCoach.word(context, name)) {
                    if (!last) return@addButton calmDown(into, step + 1)
                    coach?.play("thumb")
                    closeQuestion()
                }
            },
            wide(),
        )
        coach?.play(if (step == 3) "wudu" else if (step == 2) "rest" else "calm", 2)
        turnTo(into, 120_000)
    }

    /** The dhikr after prayer, counted by tapping the note or the coach, which counts on its fingers. */
    private fun count(into: LinearLayout) {
        val dhikr = listOf("سبحان الله" to 33, "الحمد لله" to 33, "الله أكبر" to 34)
        var part = 0
        var said = 0
        into.removeAllViews()
        into.tag = FloatingPaper.VERSE // holy names: folded, never crumpled
        into.addText(FloatingMoment.say(this, "say_dhikr"), 17f)
        val words = into.addText(dhikr[0].first, 32f) ?: return
        val number = into.addText("0", 32f) ?: return
        turnTo(into, 60_000)
        val more = {
            if (part < dhikr.size) {
                said++
                number.text = said.toString()
                number.scaleX = 1.25f
                number.scaleY = 1.25f
                number.animate().scaleX(1f).scaleY(1f).setStartDelay(0).setDuration(160).start()
                if (said == dhikr[part].second) {
                    buzz()
                    said = 0
                    part++
                    if (part < dhikr.size) words.text = dhikr[part].first
                } else {
                    into.tick()
                }
                if (this.said === into) hushIn(if (part < dhikr.size) 60_000 else 2500)
                if (part == dhikr.size) {
                    counting = null
                    into.setOnClickListener {
                        closeQuestion()
                        closeCard()
                    }
                    coach?.play("dua")
                }
            }
        }
        if (this.said === into) counting = more
        into.setOnClickListener { more() }
        coach?.play("tasbih", 1000)
    }

    /** Opens the app at [place]; empty for wherever it was. */
    private fun goTo(place: String) {
        if (place.isNotEmpty()) FloatingAsks.openLater(this, place)
        closeQuestion()
        closeCard()
        openApp()
    }

    /** Where in the app this moment belongs. */
    private fun placeOf(moment: Moment): String = when (moment.id) {
        "adhan", "urgent", "window" -> "adhan:${moment.ask?.key}"
        "late" -> if (moment.ask?.key == "late_quran") "corner:quran" else "corner:prayer"
        "adhkar" -> moment.ask?.key ?: ""
        "quran" -> "corner:quran"
        "water" -> "corner:water"
        "move" -> "corner:fitness"
        else -> ""
    }

    private val pageWidth get() = minOf(dp(270), resources.displayMetrics.widthPixels - dp(32))

    private fun column() = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER_HORIZONTAL
    }

    /** Side by side; all a little smaller when they are too wide for the page. */
    private fun row(): LinearLayout = object : LinearLayout(this) {
        override fun onMeasure(w: Int, h: Int) {
            val all = (0 until childCount).map { getChildAt(it).layoutParams as LayoutParams }
            val gaps = all.sumOf { it.leftMargin + it.rightMargin }
            val need = all.sumOf { it.width }
            val room = MeasureSpec.getSize(w) - gaps
            if (all.all { it.width > 0 } && need > room) {
                for (p in all) {
                    p.height = p.height * room / need
                    p.width = p.width * room / need
                }
            }
            super.onMeasure(w, h)
        }
    }.apply { gravity = Gravity.CENTER }

    /** A page cut out of the notebook, for everything the coach says at once. */
    private fun sheet() = column().apply {
        val picture = FloatingCoach.picture(context, "sheet")
        background = if (picture != null) {
            Sheet(picture, pageWidth)
        } else {
            GradientDrawable().apply {
                setColor(Color.rgb(253, 250, 240))
                setStroke(dp(1), Color.rgb(200, 190, 170))
            }
        }
        clipToPadding = false
        // The first line of the words sits on the first line of the paper.
        setPadding(dp(12), dp(26), dp(12), dp(20))
    }

    /** The app's drawing of the paper, as high as the note: its lines are repeated, its top and torn bottom stay. */
    private class Sheet(private val picture: Bitmap, pageWidth: Int) : Drawable() {
        private val paint = Paint(Paint.FILTER_BITMAP_FLAG)
        private val from = Rect()
        private val to = Rect()

        /** Of the picture, for one of the units it was drawn in; and of the screen, for one of the picture. */
        private val unit = picture.width / 330f
        private val size = pageWidth.toFloat() / picture.width

        override fun draw(canvas: Canvas) {
            val torn = (28 * unit).toInt()
            val body = ((bounds.height() / size).toInt() - torn).coerceAtLeast(0)
            // As far as nine lines under the first, then those nine again.
            val all = ((58 + 9 * 34) * unit).toInt()
            val nine = (9 * 34 * unit).toInt()
            var done = 0
            while (done < body) {
                val start = if (done == 0) 0 else all - nine
                val high = minOf(all - start, body - done)
                piece(canvas, start, high, done)
                done += high
            }
            piece(canvas, picture.height - torn, torn, body)
        }

        private fun piece(canvas: Canvas, start: Int, high: Int, at: Int) {
            from.set(0, start, picture.width, start + high)
            to.set(bounds.left, bounds.top + (at * size).roundToInt(), bounds.right, bounds.top + ((at + high) * size).roundToInt())
            canvas.drawBitmap(picture, from, to, paint)
        }

        override fun setAlpha(alpha: Int) {
            paint.alpha = alpha
        }

        override fun setColorFilter(filter: ColorFilter?) {
            paint.colorFilter = filter
        }

        @Deprecated("Deprecated in Java")
        override fun getOpacity() = PixelFormat.TRANSLUCENT
    }

    private fun wide() = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = dp(6) }

    private fun LinearLayout.addPicture(name: String, words: String?) {
        val picture = FloatingCoach.picture(context, name)
        if (picture == null) {
            if (words != null) addView(plain(words, dp(16)), wide())
            return
        }
        addView(
            ImageView(context).apply {
                setImageBitmap(picture)
                adjustViewBounds = true
                contentDescription = words
                if (name.startsWith("verse_")) tag = FloatingPaper.VERSE
            },
            wide(),
        )
    }

    /** The app's own letters. */
    private val hand: Typeface? by lazy {
        try {
            Typeface.createFromAsset(assets, "flutter_assets/assets/fonts/ArefRuqaa-Bold.ttf")
        } catch (e: RuntimeException) {
            null
        }
    }

    /** Words that change with the minute, on the lines of the paper. */
    private fun LinearLayout.addText(words: String, size: Float = 21f): TextView? {
        if (words.isEmpty()) return null
        val view = TextView(context).apply {
            text = words
            setTextSize(TypedValue.COMPLEX_UNIT_DIP, size)
            typeface = hand
            includeFontPadding = false
            gravity = Gravity.CENTER
            setTextColor(if (size < 20) Color.rgb(150, 98, 30) else Color.rgb(48, 44, 40))
            val line = dp(if (size > 25) 68 else 34)
            setLineSpacing((line - paint.getFontMetricsInt(null)).toFloat(), 1f)
            minHeight = line
            setPadding(dp(26), 0, dp(12), 0) // clear of the red margin
        }
        addView(view, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT))
        return view
    }

    /** Words whose picture isn't drawn yet. */
    private fun plain(words: String, pad: Int) = TextView(this).apply {
        text = words
        textSize = 16f
        typeface = hand
        gravity = Gravity.CENTER
        setTextColor(Color.rgb(48, 44, 40))
        setPadding(pad, pad / 2, pad, pad / 2)
        background = GradientDrawable().apply {
            setColor(Color.rgb(253, 250, 240))
            setStroke(dp(1), Color.rgb(200, 190, 170))
            cornerRadius = dp(14).toFloat()
        }
    }

    /** Opens out of the coach, from this point of it. */
    private fun unfold(view: View, x: Float, y: Float) {
        view.pivotX = x
        view.pivotY = y
        view.scaleX = 0.3f
        view.scaleY = 0.3f
        view.alpha = 0f
        view.animate().scaleX(1f).scaleY(1f).alpha(1f).setDuration(340).setInterpolator(OvershootInterpolator(1.3f)).start()
    }

    /** What is inside comes in one after the other. */
    private fun ViewGroup.stagger() {
        for (i in 0 until childCount) {
            val v = getChildAt(i)
            v.alpha = 0f
            v.translationY = dp(12).toFloat()
            v.animate().alpha(1f).translationY(0f).setStartDelay(50L * i).setDuration(220).setInterpolator(DecelerateInterpolator()).start()
        }
    }

    /** Gives way under the finger. */
    @SuppressLint("ClickableViewAccessibility") // the tap itself stays with the click listener
    private fun View.springy() = setOnTouchListener { v, e ->
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> v.animate().scaleX(0.9f).scaleY(0.9f).setStartDelay(0).setDuration(80).start()
            MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL ->
                v.animate().scaleX(1f).scaleY(1f).setDuration(260).setInterpolator(OvershootInterpolator(3f)).start()
        }
        false
    }

    /** The user may have slowed animations down. */
    private fun slow(ms: Long) = (ms * FloatingActs.slow(this)).toLong()

    private fun View.tick() = performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)

    // -------------------------------------------------------------- the coach

    /** The coach at the edge of the screen, with a card in its hand while a question waits. */
    private class Body(context: Context, val wide: Int, high: Int, card: Int) : FrameLayout(context) {
        val actor = Actor(context)
        val sign = ImageView(context).apply { visibility = View.GONE }

        init {
            addView(actor, LayoutParams(wide, high, Gravity.CENTER))
            addView(sign, LayoutParams(card, card))
        }
    }

    private val density get() = resources.displayMetrics.density
    private fun dp(v: Int) = (v * density).roundToInt()
    private val orbWide get() = dp(78)
    private val orbHigh get() = dp(98)
    private val atLeft get() = FloatingCoach.prefs(this).getBoolean("left", true)

    /** Whoever is on stage. */
    private val coach get() = hero ?: orb?.actor

    private fun overlayType() =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE

    private fun showOrb() {
        if (FloatingCoach.orb(this) == null) return
        if (FloatingAsks.isGone(this)) {
            if (!leaving) removeOrb()
            return waitForMorning()
        }
        orb?.let {
            it.actor.redraw()
            showQuiet()
            return
        }
        val view = Body(this, dp(62), dp(94), dp(27)).apply {
            actor.mirrored = { !atLeft }
            contentDescription = FloatingCoach.word(this@FloatingCoachService, "orbLabel")
            setOnClickListener { onTap() }
            // Held down: the lanterns of «خفّف عنك», and «leave me» under its feet.
            setOnLongClickListener {
                openArc()
                true
            }
            // It rests on the edge, where a swipe would otherwise mean "back".
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                addOnLayoutChangeListener { v, _, _, _, _, _, _, _, _ ->
                    v.systemGestureExclusionRects = listOf(Rect(0, 0, v.width, v.height))
                }
            }
        }
        val at = WindowManager.LayoutParams(
            orbWide, orbHigh, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply { gravity = Gravity.TOP or Gravity.LEFT }
        place(at)
        at.x = if (atLeft) -orbWide else resources.displayMetrics.widthPixels
        drag(view, at)
        addDoor()
        addProbe()
        if (!add(view, at)) return
        orb = view
        orbAt = at
        showSign()
        // Walks in and says hello.
        comeOut()
        if (FloatingAsks.goneUntil(this) > 0) {
            // Fajr: back as it left, its lantern lit again.
            FloatingAsks.sayGoodNight(this, 0)
            shine(true)
            view.sign.visibility = View.GONE
            view.actor.play("carry", 1000)
            main.postDelayed(putAway, slow(6500))
        } else if (!FloatingAsks.isQuiet(this)) {
            view.actor.play("wave")
        }
        showQuiet()
        rested()
    }

    // ------------------------------------------ not in the way of the screen

    /** A window nobody sees or touches, which learns of the keyboard and of whole-screen videos. */
    private fun addProbe() {
        if (probe != null) return
        val view = View(this)
        val at = WindowManager.LayoutParams(
            1, WindowManager.LayoutParams.MATCH_PARENT, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_ALT_FOCUSABLE_IM or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply { gravity = Gravity.TOP or Gravity.LEFT }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            at.fitInsetsTypes = 0
            at.layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        }
        // Each version of Android tells of it in another of these ways.
        view.setOnApplyWindowInsetsListener { v, insets ->
            v.post { look(v) }
            insets
        }
        view.addOnLayoutChangeListener { v, _, _, _, _, _, _, _, _ -> v.post { look(v) } }
        @Suppress("DEPRECATION")
        view.setOnSystemUiVisibilityChangeListener { view.post { look(view) } }
        if (add(view, at)) probe = view
    }

    /** Is there a keyboard, and are the bars at the top gone? */
    private fun look(v: View) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val insets = v.rootWindowInsets ?: return
            val keys = if (insets.isVisible(WindowInsets.Type.ime())) insets.getInsets(WindowInsets.Type.ime()).bottom else 0
            saw(!insets.isVisible(WindowInsets.Type.statusBars()), if (keys > 0) v.height - keys else 0)
        } else {
            val high = resources.displayMetrics.heightPixels
            val seen = Rect().also { v.getWindowVisibleDisplayFrame(it) }
            saw(seen.top == 0, if (seen.bottom < high * 3 / 4) seen.bottom else 0)
        }
    }

    /** Only the card in its hand, so nothing covers what is being written. */
    private fun beBadge(on: Boolean) {
        val body = orb ?: return
        val at = orbAt ?: return
        if (on == badge) return
        badge = on
        gliding?.cancel()
        body.actor.visibility = if (on) View.INVISIBLE else View.VISIBLE
        at.width = if (on) dp(35) else orbWide
        at.height = if (on) dp(35) else orbHigh
        showSign()
        if (on) {
            at.x = if (atLeft) 0 else resources.displayMetrics.widthPixels - dp(35)
            at.y = home()
        } else {
            place(at)
        }
        windows.updateViewLayout(body, at)
    }

    private fun saw(whole: Boolean, keys: Int) {
        if (whole == full && keys == keysTop) return
        full = whole
        keysTop = keys
        if (card != null || arc != null) return // its own window, not another app's
        // Not from inside the measuring of a window.
        main.post { stepAside() }
    }

    /** Behind the edge while something has the whole screen, above the keyboard while there is one. */
    private fun stepAside() {
        val body = orb ?: return
        if (hiding || keysTop > 0) {
            offer?.let { dropTag() } // that was nobody's fault
            offer = null
            waking = false
            closeQuestion(quickly = true)
            dropPlant()
            getUp()
            inward = 0
            shake.stop()
            if (tag != null && tag === goodNight) dropTag()
            if (!leaving) main.removeCallbacks(putAway)
            shine(false)
        }
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        beBadge(!hiding && keysTop > 0)
        if (badge) {
            body.actor.rest()
        } else if (hiding) {
            body.actor.rest()
            glide(if (atLeft) -orbWide else resources.displayMetrics.widthPixels, home(), 260, 0f)
        } else {
            tuckAway()
            liveIn(LIFE)
            lookForQuestion(2500)
        }
    }

    /** Looks in on a video with the card of what waits, says nothing, and leaves. */
    private fun peek() {
        val body = orb ?: return
        showSign()
        straighten(0)
        glide(edge(atLeft, true), home(), 420, 0f)
        body.actor.play("hurry")
        main.postDelayed({ if (hiding && card == null) stepAside() }, slow(5000))
        lookForQuestion(5 * 60_000)
    }

    // ------------------------------------------------------ a little quiet

    /** For how long should it leave the user alone? On the note that is open, or on one of its own. */
    private fun offerQuiet(into: LinearLayout? = null) {
        if (card != null) return
        if (into == null) closeQuestion(quickly = true) else into.removeAllViews()
        val note = into ?: sheet()
        val sleeping = FloatingAsks.isQuiet(this)
        fun choose(until: Long) {
            FloatingAsks.quiet(this, until)
            reply(note, listOf("quiet_ok"), 3500)
            showQuiet()
        }
        fun button(into: LinearLayout, name: String, tap: () -> Unit) = into.addButton(FloatingCoach.picture(this, name), FloatingCoach.word(this, name)) { tap() }
        if (sleeping) {
            note.addPicture("quiet_still", FloatingCoach.word(this, "quiet_still"))
            note.addView(row().apply { button(this, "quiet_end") { wake() } }, wide())
        } else {
            note.addPicture("quiet", FloatingCoach.word(this, "quiet"))
            note.addView(
                row().apply {
                    button(this, "quiet_hour") { choose(System.currentTimeMillis() + 3_600_000) }
                    button(this, "quiet_day") { choose(FloatingAsks.nextFajr(this@FloatingCoachService)) }
                },
                wide(),
            )
            FloatingAsks.nextPrayer(this)?.let { (time, _) ->
                note.addView(row().apply { button(this, "quiet_prayer") { choose(time) } }, wide())
            }
        }
        if (into != null) turnTo(note, 20_000) else if (!showNote(note)) return
        orb?.actor?.play(if (sleeping) "sleepy" else "thumb")
        hushIn(20_000)
    }

    /** Put to bed: until the next prayer. */
    private fun sleep() {
        FloatingAsks.quiet(this, FloatingAsks.nextPrayer(this)?.first ?: FloatingAsks.nextFajr(this))
        showQuiet()
        showPaper(3500) { answerWith(it, FloatingMoment.say(this, "say_asleep"), 3500) }
        orb?.actor?.play("sleepy")
    }

    private fun wake() {
        FloatingAsks.quiet(this, 0)
        closeQuestion()
        closeCard()
        showQuiet()
        orb?.actor?.play("stretch")
        lookForQuestion(4000)
    }

    /** Fainter while it sleeps, and with nothing in its hand. */
    private fun showQuiet() {
        val body = orb ?: return
        if (leaving) return
        val to = if (FloatingAsks.isQuiet(this)) 0.55f else 1f
        if (body.actor.alpha != to) body.actor.animate().alpha(to).setDuration(300).start()
        showSign()
    }

    /** What the coach is about now, as a card in its hand. When that changes it steps out and shows it. */
    private fun showSign() {
        val body = orb ?: return
        if (leaving || glow != null) return // its lantern is in that hand
        val moment = FloatingMoment.now(this)
        val changed = before != null && before != moment.id
        before = moment.id
        if (changed && moment.id !in listOf("idle", "asleep", "praying")) main.post { stepOut(moment) }
        // Above the keyboard only what is really waiting.
        val picture = if (badge && moment.ask == null) null else moment.sign?.let { FloatingCoach.picture(this, "sign_$it") }
        (body.sign.layoutParams as FrameLayout.LayoutParams).apply {
            gravity = if (badge) Gravity.CENTER else Gravity.BOTTOM or if (atLeft) Gravity.RIGHT else Gravity.LEFT
            if (badge) setMargins(0, 0, 0, 0) else setMargins(dp(6), 0, dp(6), dp(20))
        }
        body.sign.setImageBitmap(picture)
        val seen = body.sign.visibility == View.VISIBLE
        body.sign.visibility = if (picture == null) View.GONE else View.VISIBLE
        body.sign.requestLayout()
        if (picture != null && !seen) {
            body.sign.scaleX = 0f
            body.sign.scaleY = 0f
            body.sign.animate().scaleX(1f).scaleY(1f).setDuration(320).setInterpolator(OvershootInterpolator(2.5f)).start()
        }
    }

    private fun isFree() = arc == null && !leaving && glow == null && question == null && card == null && !hiding && keysTop == 0 && target == null &&
        lying == null && plant == null && offer == null && !waking

    private fun stepOut(moment: Moment) {
        if (orb == null || !isFree() || !(getSystemService(POWER_SERVICE) as PowerManager).isInteractive) return
        act(moment.acts.first())
        liveIn(LIFE)
    }

    /** Does something; what needs a mat or a cushion is done all the way out, with nothing in front. */
    private fun act(name: String) {
        val body = orb ?: return
        val whole = name in listOf("pray", "mat", "rug", "rest", "sport", "cheer") || body.actor.leaning != null && name != "peek"
        if (!whole) return body.actor.play(name)
        comeOut()
        body.sign.visibility = View.GONE
        body.actor.play(name) {
            showSign()
            rested()
        }
    }

    /** Where it stands: all of it, or [peeking] from behind the edge. */
    private fun edge(left: Boolean, peeking: Boolean): Int {
        val seen = if (peeking) dp(48) else orbWide - dp(4) + dp(inward)
        return if (left) seen - orbWide else resources.displayMetrics.widthPixels - seen
    }

    private fun place(at: WindowManager.LayoutParams) {
        at.x = edge(atLeft, orb?.actor?.rotation?.let { it != 0f } ?: false)
        at.y = home()
    }

    /** The height the user left it at, or above the keyboard. */
    private fun home() = inside((FloatingCoach.prefs(this).getFloat("height", 0.35f) * resources.displayMetrics.heightPixels).roundToInt())

    private fun inside(y: Int): Int {
        // Clear of the bar at the bottom, where most apps keep their send button.
        val floor = if (keysTop > 0) keysTop - dp(84) else resources.displayMetrics.heightPixels - dp(96)
        return y.coerceIn(dp(40), (floor - orbHigh - dp(24)).coerceAtLeast(dp(40)))
    }

    private fun glide(x: Int, y: Int, ms: Long, spring: Float, even: Boolean = false, then: () -> Unit = {}) {
        val at = orbAt ?: return
        gliding?.cancel()
        val fromX = at.x
        val fromY = at.y
        gliding = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = ms
            val along = if (even) LinearInterpolator() else if (spring > 0) OvershootInterpolator(spring) else DecelerateInterpolator()
            val down = DecelerateInterpolator()
            interpolator = LinearInterpolator()
            addUpdateListener {
                val t = it.animatedValue as Float
                at.x = fromX + ((x - fromX) * along.getInterpolation(t)).roundToInt()
                at.y = fromY + ((y - fromY) * down.getInterpolation(t)).roundToInt()
                orb?.let { o -> windows.updateViewLayout(o, at) }
                if (t == 1f) then()
            }
            start()
        }
    }

    /** Steps out from behind the edge, [into] the screen if it has somewhere to stand there. */
    private fun comeOut(into: Int = 0) {
        main.removeCallbacks(tuck)
        inward = into
        if (isAwake() && FloatingLife.liveliness(this) != "still") shake.listen(20_000)
        straighten(260)
        glide(edge(atLeft, false), home(), 360, 1.6f)
    }

    private fun straighten(ms: Long) {
        val actor = orb?.actor ?: return
        actor.leaning = null
        actor.animate().rotation(0f).translationX(0f).setDuration(ms).start()
    }

    /** Out of the way when nobody needs it: behind the edge, a hand on it, leaning out to look. */
    private fun tuckAway() {
        if (question != null || card != null || arc != null || leaving || glow != null || hiding) return
        if (badge || lying != null || plant != null || waking || offer != null) return
        val body = orb ?: return
        // The call to prayer and its last minutes are not whispered from behind the edge.
        if (FloatingMoment.now(this).out) return comeOut()
        inward = 0
        shake.stop()
        body.actor.pivotX = body.actor.width / 2f
        body.actor.pivotY = body.actor.height.toFloat()
        // Most of it behind the edge, while 48 dp of the window stays there to be touched.
        // Asleep, or before the app has drawn it leaning, it stands half behind it.
        val lean = if (FloatingAsks.isQuiet(this)) null else FloatingCoach.picture(this, "peek")
        body.actor.rest()
        body.actor.leaning = lean
        body.actor.animate().rotation((if (lean == null) 9f else 27f) * if (atLeft) 1 else -1)
            .translationX(dp(if (lean == null) 14 else 28).toFloat() * if (atLeft) -1 else 1).setDuration(320).start()
        glide(edge(atLeft, true), home(), 380, 0f)
    }

    /** Left alone from now on. */
    private fun rested() {
        main.removeCallbacks(tuck)
        main.postDelayed(tuck, slow(3500))
        liveIn(LIFE)
    }

    private fun liveIn(ms: Long) {
        main.removeCallbacks(live)
        main.postDelayed(live, ms)
    }

    /** A small thing now and then, so it is somebody and not a button. Never while the screen is off. */
    private fun doSomething() {
        val body = orb ?: return
        if (!(getSystemService(POWER_SERVICE) as PowerManager).isInteractive || !isFree()) return
        if (FloatingAsks.isQuiet(this)) {
            // Turns over in its sleep.
            body.actor.play("sleepy")
            return liveIn(4 * LIFE)
        }
        showQuiet() // it may have just ended
        val moment = FloatingMoment.now(this)
        // Half behind the edge it keeps still, so it is calm to see and costs no battery:
        // only now and then a breath. It steps out only when it has something.
        val lives = FloatingLife.liveliness(this)
        val name = if (moment.out) moment.acts.random() else if (body.actor.leaning != null) "peek" else "calm"
        if (name == "peek" && lives != "still" && FloatingActs.mayMove(this)) stir() else act(name)
        // Sitting with nothing to do, it hums to itself now and then.
        if (moment.id in listOf("idle", "rest", "light", "all") && name in listOf("calm", "peek", "tea", "read", "stretch", "watch", "rest")) hum.maybe()
        if (moment.id == "urgent") {
            // Its lantern flickers.
            body.sign.animate().alpha(0.35f).setDuration(300).withEndAction { body.sign.animate().alpha(1f).setDuration(300).start() }.start()
        }
        // Praying takes its time; resting, it waits long between breaths.
        liveIn(
            when {
                name == "pray" -> 2 * LIFE
                moment.out -> LIFE
                lives == "lively" -> (3 * LIFE..5 * LIFE).random()
                else -> 4 * LIFE
            },
        )
    }

    // ---------------------------------------------------- somebody who is there

    private val hiding get() = full || calling || FloatingAsks.isPraying(this)

    private fun isAwake() = (getSystemService(POWER_SERVICE) as PowerManager).isInteractive
    private fun isLocked() = (getSystemService(KEYGUARD_SERVICE) as KeyguardManager).isKeyguardLocked

    /** On a call, whoever's app it is in: Android tells of it without a permission. */
    private fun listenForCalls(on: Boolean) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return // then it is looked at every minute
        val audio = getSystemService(AUDIO_SERVICE) as AudioManager
        if (on) {
            val ear = AudioManager.OnModeChangedListener { lookForCall() }
            callEar = ear
            audio.addOnModeChangedListener(mainExecutor, ear)
        } else {
            (callEar as? AudioManager.OnModeChangedListener)?.let(audio::removeOnModeChangedListener)
            callEar = null
        }
    }

    private fun lookForCall() {
        val now = (getSystemService(AUDIO_SERVICE) as AudioManager).mode != AudioManager.MODE_NORMAL
        if (now == calling) return
        if (inHand) FloatingLife.tick(this, counts = !appInFront && !calling) // what was before it counts, what is in it doesn't
        calling = now
        if (card == null && arc == null) stepAside()
    }

    /** The phone is in somebody's hand: on, and open. */
    private fun pickUp() {
        main.removeCallbacks(inHandNow)
        if (inHand) return
        inHand = true
        val first = FloatingLife.pickedUp(this)
        main.postDelayed(minute, FloatingLife.MINUTE)
        when (FloatingLife.pickBack(this)) {
            FloatingLife.Back.RESTED -> {
                FloatingAsks.grow(this)
                return welcomeBack(true)
            }
            FloatingLife.Back.EARLY -> return welcomeBack(false)
            else -> {}
        }
        getUp()
        if (FloatingLife.liveliness(this) == "still") return
        main.postDelayed({
            when {
                !mayStep() -> {}
                first -> outing("wave")
                FloatingLife.isSearching(this) -> {
                    FloatingLife.sawSearching(this)
                    if (mayRemark()) remark("search") else outing("search")
                }
            }
        }, slow(1500))
    }

    /** The screen went off: what it was in the middle of is over, but its sleep isn't. */
    private fun putAsleep() {
        if (inHand) FloatingLife.tick(this, counts = !appInFront && !calling)
        inHand = false
        offer = null
        waking = false
        main.removeCallbacks(minute)
        main.removeCallbacks(inHandNow)
        shake.stop()
        dropTag()
        dropPlant()
        lying?.rest()
        val body = orb ?: return
        val at = orbAt ?: return
        if (lying != null || inward == 0 || badge || hiding) return
        inward = 0
        gliding?.cancel()
        place(at)
        windows.updateViewLayout(body, at)
    }

    /**
     * Once a minute while the screen is on: counts the time, and looks whether there is something to do.
     * Nothing of it runs while the phone isn't in use.
     */
    private fun everyMinute() {
        main.removeCallbacks(minute)
        if (!inHand || !isAwake()) return
        val open = !isLocked()
        FloatingLife.tick(this, counts = open && !appInFront && !calling)
        main.postDelayed(minute, FloatingLife.MINUTE)
        if (!open || appInFront) return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) lookForCall()
        if (hiding != hid) {
            hid = hiding // the prayer it went away for is over
            if (card == null && arc == null) stepAside()
        }
        if (lying != null && !waking && System.currentTimeMillis() - laidAt > 3 * FloatingLife.MINUTE) {
            // Still in the hand: then not now.
            FloatingLife.forgetRest(this)
            getUp()
            rested()
        }
        if (!mayStep()) return
        when {
            FloatingLife.isLong(this) && mayRemark(aboutPhone = true) -> speakOfPhone()
            FloatingLife.isMissed(this) && mayRemark() -> {
                FloatingLife.saidMissed(this)
                remark("missed")
            }
            FloatingLife.mayJoin(this) -> {
                FloatingLife.wentOut(this, joined = true)
                outing("phone")
            }
            FloatingLife.mayWalk(this) -> {
                FloatingLife.wentOut(this)
                outing(pastime())
            }
        }
    }

    /** Nothing else is going on, and it isn't the time of a prayer. */
    private fun mayStep(): Boolean {
        if (orb == null || !isFree() || !isAwake() || isLocked() || FloatingAsks.isQuiet(this) || FloatingAsks.isGone(this)) return false
        val moment = FloatingMoment.now(this)
        return !moment.out && moment.id !in listOf("adhan", "urgent", "praying", "after")
    }

    private fun mayRemark(aboutPhone: Boolean = false) = !FloatingAsks.wordless(this) && FloatingLife.mayTalk(this, aboutPhone)

    /** What it does on a walk, by the hour. */
    private fun pastime(): String {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        return when {
            FloatingMoment.isNight(this) -> "nap"
            hour < 10 -> listOf("stretch", "wave").random()
            FloatingAsks.fasting(this) -> listOf("stretch", "search", "read").random()
            else -> listOf("stretch", "search", "tea", "read").random()
        }
    }

    /** On its own feet, at an even pace, to [to] dp from where it stands at the edge. */
    private fun walk(to: Int, then: () -> Unit) {
        val body = orb ?: return
        val at = orbAt ?: return
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        straighten(200)
        body.sign.visibility = View.GONE
        body.actor.turned = to < inward
        inward = to
        shake.listen(20_000)
        val x = edge(atLeft, false)
        // As far as its steps are long, so its feet don't slide.
        val ms = (abs(x - at.x) / density / STRIDE * 1000).toLong().coerceIn(200, 2500)
        body.actor.play("stroll", 1000)
        glide(x, home(), ms, 0f, even = true) {
            body.actor.turned = false
            body.actor.rest()
            then()
        }
    }

    /** Out from the edge, does something, and home again: a few seconds, without a word. */
    private fun outing(name: String) {
        if (!FloatingActs.mayMove(this)) return
        val home = {
            walk(0) {
                showSign()
                tuckAway()
                liveIn(LIFE)
            }
        }
        walk(OUT) {
            if (name == "nap") {
                lieDown()
                main.postDelayed({
                    if (lying != null && !FloatingLife.isResting(this)) {
                        getUp()
                        home()
                    }
                }, slow(7000))
            } else {
                orb?.actor?.play(name, then = home)
            }
        }
    }

    /** The small things it does without leaving the edge. */
    private fun stir() {
        val actor = orb?.actor ?: return
        val side = if (atLeft) 1 else -1
        when ((0..3).random()) {
            // Looks further in, and draws back.
            0 -> actor.animate().rotation(13f * side).translationX(-dp(12).toFloat() * side).setDuration(420).setInterpolator(DecelerateInterpolator()).withEndAction {
                main.postDelayed({ if (actor.leaning != null) leanBack(actor, 420) }, slow(1100))
            }.start()
            // Hides, and pops out again.
            1 -> actor.animate().translationX(-dp(66).toFloat() * side).setDuration(260).setInterpolator(AccelerateInterpolator()).withEndAction {
                main.postDelayed({ if (actor.leaning != null) leanBack(actor, 380, 2.2f) }, slow(900))
            }.start()
            else -> actor.play("peek")
        }
    }

    private fun leanBack(actor: Actor, ms: Long, spring: Float = 0f) {
        val side = if (atLeft) 1 else -1
        actor.animate().rotation(27f * side).translationX(-dp(28).toFloat() * side).setDuration(ms)
            .setInterpolator(if (spring > 0) OvershootInterpolator(spring) else DecelerateInterpolator()).start()
    }

    /** Shaken: its head goes round. */
    private fun dizzy() {
        val actor = orb?.actor ?: return
        if (question != null || card != null || arc != null || lying != null || waking || hiding || target != null || badge) return
        main.removeCallbacks(tuck)
        actor.play("dizzy", 2) { if (offer == null) rested() }
    }

    // ------------------------------------------ what it says by itself

    /** Long on the phone: the first time in a day it asks to turn it over, later something else that is small. */
    private fun speakOfPhone() {
        val kind = suggestion()
        if (kind != "flip") return remark(kind, aboutPhone = true)
        FloatingLife.said(this, "flip", aboutPhone = true)
        FloatingLife.wentOut(this, joined = true)
        // It comes out and stretches first, as one who has sat too long.
        walk(STAND) { orb?.actor?.play("stretch") { if (orb != null && !hiding && keysTop == 0 && card == null && question == null) askToTurnOver() } }
    }

    /** The first that fits now and isn't what it said last. */
    private fun suggestion(): String {
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        val prayer = FloatingAsks.comingPrayer(this)
        val last = FloatingLife.lastKind(this)
        return listOfNotNull(
            "late".takeIf { FloatingMoment.isNight(this) },
            "wudu".takeIf { prayer != null && prayer.first - System.currentTimeMillis() < 15 * FloatingLife.MINUTE },
            "flip".takeIf { FloatingLife.phoneToday(this) == 0 },
            "water".takeIf { mayDrink() && FloatingMoment.isThirsty(this) },
            "step".takeIf { FloatingCoach.word(this, "stepFor") == FloatingCoach.today() },
            "family".takeIf { hour in 16..21 },
            "stretch", "flip",
        ).first { it != last }
    }

    private fun askToTurnOver() {
        val minutes = FloatingLife.used(this) / FloatingLife.MINUTE / 5 * 5
        val words = FloatingMoment.say(this, "say_flip").replace("{m}", FloatingMoment.span(this, System.currentTimeMillis() + (minutes - 1) * FloatingLife.MINUTE + 1000))
        val shown = showPaper(15_000) { note ->
            note.addText(words)
            note.addView(
                row().apply {
                    val yes = { addButton(FloatingCoach.picture(context, "flip_yes"), FloatingCoach.word(context, "flip_yes")) { turnOver() } }
                    val later = { addButton(FloatingCoach.picture(context, "flip_later"), FloatingCoach.word(context, "flip_later")) { allRight() } }
                    // The first of the two where reading begins.
                    if (FloatingCoach.word(context, "locale").startsWith("ar")) { later(); yes() } else { yes(); later() }
                },
                wide(),
            )
        }
        if (!shown) return rested()
        offer = "flip"
        buzzSoftly()
    }

    /** «Let's»: glad, and then it lies down under its blanket until the phone is picked up again. */
    private fun turnOver() {
        offer = null
        FloatingLife.taken(this)
        FloatingLife.putDown(this)
        laidAt = System.currentTimeMillis()
        closeQuestion()
        main.removeCallbacks(tuck)
        orb?.actor?.play("jump") { if (FloatingLife.isResting(this)) lieDown() }
    }

    /** «A little more»: then a little more. It sits down with its tea and says nothing else this time. */
    private fun allRight() {
        offer = null
        FloatingLife.taken(this)
        closeQuestion()
        main.removeCallbacks(tuck)
        orb?.actor?.play("thumb") {
            if (FloatingAsks.fasting(this)) rested()
            else orb?.actor?.play("tea", 2) { rested() }
        }
    }

    /** A few words on a slip beside it, and what it does as it says them. */
    private fun remark(kind: String, aboutPhone: Boolean = false) {
        val prayer = FloatingAsks.comingPrayer(this)?.second
        val name = if (kind == "wudu") "life_wudu_$prayer" else "life_$kind"
        val picture = FloatingCoach.picture(this, name) ?: return // still being drawn by the app
        comeOut()
        orb?.sign?.visibility = View.GONE
        putTag(picture, FloatingCoach.word(this, name), 12_000, late = {
            leftAlone()
            showSign()
            rested()
        }) { takeUp(kind) } ?: return rested()
        FloatingLife.said(this, kind, aboutPhone)
        offer = kind
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        val act = when (kind) { "wudu" -> "watch"; "late" -> "sleepy"; "family" -> "call"; "step" -> "come"; "missed" -> "jump"; else -> kind }
        orb?.actor?.play(act, if (act == "water" || act == "stretch") 1 else 2)
    }

    /** What it said is taken up, by a tap on its words or on itself. */
    private fun takeUp(kind: String) {
        offer = null
        FloatingLife.taken(this)
        dropTag()
        val actor = orb?.actor ?: return
        showSign()
        when (kind) {
            "water" -> showPaper(10_000) { drink(it) }
            "search" -> offerMenu()
            "step" -> goTo("yesterday")
            "missed" -> goTo("")
            "late" -> if (!offerGoodNight()) rested()
            "family" -> {
                actor.play("jump") { rested() }
                try {
                    startActivity(Intent(Intent.ACTION_DIAL).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                } catch (e: Exception) {
                    Log.w("FloatingCoach", "no dialler: ${e.message}")
                }
            }
            "wudu" -> actor.play("wudu") { rested() }
            else -> actor.play("stretch") { actor.play("thumb") { rested() } }
        }
    }

    /** Nobody answered. True if there was something to answer. */
    private fun leftAlone(): Boolean {
        if (offer == null) return false
        offer = null
        FloatingLife.ignored(this)
        return true
    }

    private fun buzzSoftly() {
        orb?.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
    }

    // -------------------------------------------------- the phone put down

    /** On the floor where it stood, the blanket pulled up to its chin. */
    private fun lieDown(quickly: Boolean = false) {
        getUp()
        val body = orb ?: return
        val at = orbAt ?: return
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        val wide = dp(113)
        val high = wide * Actor.LYING_HIGH / Actor.LYING_WIDE
        val view = Actor(this, lying = true).apply {
            contentDescription = FloatingCoach.word(context, "orbLabel")
            setOnClickListener {
                // Woken: then it isn't time to rest.
                if (waking) return@setOnClickListener
                FloatingLife.forgetRest(context)
                getUp()
                orb?.actor?.play("stretch") { rested() }
            }
        }
        val place = WindowManager.LayoutParams(
            wide, high, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            x = (at.x + (orbWide - wide) / 2).coerceIn(dp(4), resources.displayMetrics.widthPixels - wide - dp(4))
            y = home() + dp(97) - high * 77 / Actor.LYING_HIGH
        }
        if (!add(view, place)) return
        lying = view
        main.postDelayed({ if (lying === view) body.visibility = View.INVISIBLE }, if (quickly) 0 else 40)
        if (quickly) return
        view.play("cover", stay = true) { view.play("asleep", 30) }
    }

    private fun getUp() {
        val view = lying ?: return
        lying = null
        orb?.visibility = View.VISIBLE
        try { windows.removeView(view) } catch (_: Exception) {}
    }

    /** It wakes as the phone is picked up. After ten minutes there is a leaf that wasn't there. */
    private fun welcomeBack(rested: Boolean) {
        if (orb == null || hiding || FloatingAsks.isGone(this)) return getUp()
        waking = true
        main.postDelayed({ goHome() }, slow(20_000)) // whatever came between
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        if (lying == null) {
            // The phone closed it meanwhile.
            inward = STAND
            straighten(0)
            orbAt?.let { at ->
                place(at)
                windows.updateViewLayout(orb, at)
            }
            lieDown(quickly = true)
        }
        main.postDelayed({
            if (!waking) return@postDelayed
            getUp()
            val actor = orb?.actor ?: return@postDelayed
            actor.play("stretch") {
                if (!waking) return@play
                if (rested) {
                    showPlant()
                    actor.play("point") { actor.play("jump") { goHome() } }
                } else {
                    FloatingCoach.picture(this, "life_seed")?.let { putTag(it, FloatingCoach.word(this, "life_seed"), 5000) { dropTag() } }
                    actor.play("thumb") { main.postDelayed({ goHome() }, slow(3000)) }
                }
            }
        }, slow(900))
    }

    private fun goHome() {
        if (!waking) return
        waking = false
        walk(0) {
            showSign()
            rested()
        }
    }

    /** Its plant beside it, with one more leaf than before. */
    private fun showPlant() {
        dropPlant()
        val all = FloatingLife.leaves(this).coerceAtLeast(1)
        val stage = (all - 1) % FloatingLife.LEAVES + 1
        val before = FloatingCoach.picture(this, "pot_${stage - 1}") ?: return
        val after = FloatingCoach.picture(this, "pot_$stage") ?: return
        val wide = dp(108)
        val high = dp(168)
        val pot = ImageView(this).apply { setImageBitmap(before) }
        val potHigh = dp(82)
        val potWide = potHigh * before.width / before.height
        val name = if (stage == FloatingLife.LEAVES) "life_grown" else "life_leaf"
        val view = FrameLayout(this).apply {
            clipChildren = false
            contentDescription = FloatingCoach.word(context, name)
            setOnClickListener { goTo("garden") }
            addView(pot, FrameLayout.LayoutParams(potWide, potHigh, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin = dp(40) })
            FloatingCoach.picture(context, name)?.let { slip ->
                addView(
                    ImageView(context).apply {
                        setImageBitmap(slip)
                        alpha = 0f
                        animate().alpha(1f).setStartDelay(1100).setDuration(260).start()
                    },
                    FrameLayout.LayoutParams(minOf(wide, dp(36) * slip.width / slip.height), dp(36), Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL),
                )
            }
        }
        val at = WindowManager.LayoutParams(
            wide, high, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            val beside = orbWide + dp(inward) - dp(14)
            x = if (atLeft) beside else resources.displayMetrics.widthPixels - beside - wide
            y = home() + dp(98) + dp(40) - high
        }
        if (!add(view, at)) return
        plant = view
        pot.pivotX = potWide / 2f
        pot.pivotY = potHigh.toFloat()
        pot.scaleX = 0f
        pot.scaleY = 0f
        pot.animate().scaleX(1f).scaleY(1f).setDuration(420).setInterpolator(OvershootInterpolator(1.8f)).withEndAction {
            // A breath, and the leaf is there.
            pot.animate().scaleX(1.08f).scaleY(0.9f).setStartDelay(350).setDuration(160).withEndAction {
                pot.setImageBitmap(after)
                pot.animate().scaleX(1f).scaleY(1f).setStartDelay(0).setDuration(380).setInterpolator(OvershootInterpolator(3f)).start()
                for (i in 0..2) addHeart(view, i)
            }.start()
        }.start()
        main.postDelayed({ if (plant === view) dropPlant() }, slow(7500))
    }

    private fun addHeart(into: FrameLayout, i: Int) {
        val picture = FloatingCoach.picture(this, "heart") ?: return
        val side = dp(18 + 4 * i)
        val heart = ImageView(this).apply {
            setImageBitmap(picture)
            alpha = 0f
        }
        into.addView(heart, FrameLayout.LayoutParams(side, side, Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL).apply { bottomMargin = dp(108) })
        heart.translationX = dp(listOf(-24, 18, -4)[i]).toFloat()
        heart.animate().alpha(1f).translationY(-dp(24).toFloat()).setStartDelay(i * 260L).setDuration(520).setInterpolator(DecelerateInterpolator()).withEndAction {
            heart.animate().alpha(0f).translationY(-dp(46).toFloat()).setStartDelay(0).setDuration(620).start()
        }.start()
    }

    private fun dropPlant() {
        val view = plant ?: return
        plant = null
        view.animate().alpha(0f).setDuration(220).withEndAction { try { windows.removeView(view) } catch (_: Exception) {} }.start()
    }

    private fun add(view: View, at: WindowManager.LayoutParams): Boolean = try {
        windows.addView(view, at)
        true
    } catch (e: Exception) {
        // The permission was taken back, or this phone has no room for it.
        Log.w("FloatingCoach", "window refused: ${e.message}")
        false
    }

    private fun removeOrb() {
        leaving = false
        offer = null
        waking = false
        inward = 0
        shake.stop()
        dropPlant()
        getUp()
        main.removeCallbacks(putAway)
        shine(false)
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        gliding?.cancel()
        orb?.let { windows.removeView(it) }
        tag?.let { windows.removeView(it) }
        tag = null
        door?.let { windows.removeView(it) }
        probe?.let { windows.removeView(it) }
        door = null
        probe = null
        full = false
        keysTop = 0
        target = null
        orb = null
        orbAt = null
        badge = false
        counting = null
        main.removeCallbacks(tap)
        tapped = false
    }

    /**
     * Picked up by a finger it hangs from it and swings; let go, it flies to the edge it was thrown
     * at and lands on its feet. Dropped on the ✕, which pulls it in, it goes away.
     */
    @SuppressLint("ClickableViewAccessibility") // a tap still goes through performClick
    private fun drag(view: Body, at: WindowManager.LayoutParams) {
        val slop = ViewConfiguration.get(this).scaledTouchSlop
        var fromX = 0f
        var fromY = 0f
        var startX = 0
        var startY = 0
        var moving = false
        val off = IntArray(2) // from the window's own place to the screen's
        var speed: VelocityTracker? = null
        var held = false
        var patted = false // rubbed to and fro, as one strokes a head
        var turns = 0
        var lastX = 0f
        var way = 0
        val hold = Runnable {
            held = true
            view.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
            view.animate().scaleX(1f).scaleY(1f).setDuration(200).setInterpolator(OvershootInterpolator(3f)).start()
            view.performLongClick()
        }
        view.setOnTouchListener { v, e ->
            // The window moves with the finger, so only the screen's own coordinates tell the speed.
            val seen = MotionEvent.obtain(e).apply { offsetLocation(e.rawX - e.x, e.rawY - e.y) }
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    main.removeCallbacks(tuck)
                    gliding?.cancel()
                    speed = VelocityTracker.obtain().apply { addMovement(seen) }
                    fromX = e.rawX
                    fromY = e.rawY
                    v.getLocationOnScreen(off)
                    off[0] -= at.x
                    off[1] -= at.y
                    startX = at.x
                    startY = at.y
                    moving = false
                    held = false
                    patted = false
                    turns = 0
                    way = 0
                    lastX = e.rawX
                    main.postDelayed(hold, ViewConfiguration.getLongPressTimeout().toLong())
                    v.animate().scaleX(0.92f).scaleY(0.92f).setDuration(90).start()
                }
                MotionEvent.ACTION_MOVE -> {
                    speed?.addMovement(seen)
                    val dx = e.rawX - fromX
                    val dy = e.rawY - fromY
                    if (!moving && (abs(dx) > slop || abs(dy) > slop)) main.removeCallbacks(hold)
                    if (!moving && !held && abs(e.rawX - lastX) > dp(4)) {
                        val to = if (e.rawX > lastX) 1 else -1
                        if (way != 0 && to != way) turns++
                        way = to
                        lastX = e.rawX
                        if (turns >= 2 && !patted && !badge && question == null) {
                            patted = true
                            main.removeCallbacks(hold)
                            pat(view)
                        }
                    }
                    // A little further than a tap, so that it can also be stroked.
                    if (!moving && !patted && !held && !badge && hypot(dx, dy) > maxOf(slop, dp(22))) {
                        moving = true
                        inward = 0
                        offer = null
                        waking = false
                        main.removeCallbacks(hold)
                        dropTag()
                        closeQuestion()
                        main.removeCallbacks(tuck)
                        main.removeCallbacks(live)
                        v.tick()
                        v.animate().scaleX(1f).scaleY(1f).setDuration(140).start()
                        view.actor.animate().cancel()
                        view.actor.leaning = null
                        main.removeCallbacks(putAway)
                        shine(false)
                        view.actor.pivotX = view.actor.width / 2f
                        view.actor.pivotY = view.actor.height * 0.12f
                        view.actor.rotation = 0f
                        view.actor.translationX = 0f
                        view.actor.play("held", 1000)
                        showTarget()
                    }
                    if (moving) {
                        val over = overTarget(e)
                        if (over !== caught) {
                            caught?.animate()?.scaleX(1f)?.scaleY(1f)?.setDuration(140)?.start()
                            over?.animate()?.scaleX(1.2f)?.scaleY(1.2f)?.setDuration(140)?.start()
                            caught = over
                            v.tick()
                            v.animate().scaleX(if (over != null) 0.65f else 1f).scaleY(if (over != null) 0.65f else 1f).setDuration(140).start()
                        }
                        val spot = over?.let(::middleOf)
                        // From behind the edge it comes under the finger, not beside it.
                        val pulled = minOf(1f, hypot(dx, dy) / dp(60))
                        at.x = if (spot != null) spot[0] - off[0] - orbWide / 2 else (startX + dx + (fromX - off[0] - orbWide / 2 - startX) * pulled).roundToInt()
                        at.y = if (spot != null) spot[1] - off[1] - orbHigh / 2 else startY + dy.roundToInt()
                        windows.updateViewLayout(v, at)
                        speed?.computeCurrentVelocity(1000)
                        val swing = ((speed?.xVelocity ?: 0f) / density / 60).coerceIn(-16f, 16f)
                        view.actor.rotation += (swing - view.actor.rotation) * 0.25f
                    }
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    main.removeCallbacks(hold)
                    if (caught !== away) v.animate().scaleX(1f).scaleY(1f).setDuration(200).setInterpolator(OvershootInterpolator(3f)).start()
                    speed?.computeCurrentVelocity(1000)
                    val vx = speed?.xVelocity ?: 0f
                    val vy = speed?.yVelocity ?: 0f
                    speed?.recycle()
                    speed = null
                    when {
                        held && !moving -> {}
                        patted -> main.postDelayed({ if (offer == null) rested() }, slow(1200))
                        !moving && e.actionMasked == MotionEvent.ACTION_UP -> tapped()
                        !moving -> rested()
                        caught != null && caught === away -> goAway(view)
                        caught != null -> {
                            removeTarget()
                            // Home first, then to sleep.
                            place(at)
                            windows.updateViewLayout(v, at)
                            view.actor.animate().rotation(0f).setDuration(200).start()
                            sleep()
                        }
                        // Thrown down: asleep at its edge until the next prayer.
                        vy > dp(1600) && vy > abs(vx) * 1.5f -> {
                            removeTarget()
                            place(at)
                            windows.updateViewLayout(v, at)
                            view.actor.animate().rotation(0f).setDuration(200).start()
                            sleep()
                        }
                        else -> {
                            removeTarget()
                            land(view, at, vx, vy)
                        }
                    }
                }
            }
            seen.recycle()
            true
        }
    }

    /** Stroked: it leans into the finger, and hearts go up. */
    private fun pat(view: Body) {
        if (leaving || lying != null || waking || hiding) return
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        view.animate().scaleX(1f).scaleY(1f).setDuration(140).start()
        if (view.actor.leaning != null) comeOut()
        view.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
        view.sign.visibility = View.GONE
        view.actor.play("patted", 2) {
            showSign()
            if (offer == null) rested()
        }
        for (i in 0..2) {
            val picture = FloatingCoach.picture(this, "heart") ?: return
            val heart = ImageView(this).apply {
                setImageBitmap(picture)
                alpha = 0f
            }
            val side = dp(13 + 2 * i)
            view.addView(heart, FrameLayout.LayoutParams(side, side, Gravity.TOP or Gravity.CENTER_HORIZONTAL).apply { topMargin = dp(26) })
            heart.translationX = dp(listOf(-27, 25, -18)[i]).toFloat()
            heart.animate().alpha(1f).translationY(-dp(12).toFloat()).setStartDelay(200 + i * 420L).setDuration(460).withEndAction {
                heart.animate().alpha(0f).translationY(-dp(25).toFloat()).setStartDelay(0).setDuration(460).withEndAction { view.removeView(heart) }.start()
            }.start()
        }
    }

    /** One tap opens its page, two write down what it is about. While dhikr is counted, each is one more. */
    private fun tapped() {
        counting?.let { return it() }
        if (badge) {
            orb?.performClick()
        } else if (tapped) {
            tapped = false
            main.removeCallbacks(tap)
            logNow()
        } else {
            tapped = true
            main.postDelayed(tap, 240)
        }
    }

    private fun land(view: Body, at: WindowManager.LayoutParams, vx: Float, vy: Float) {
        val m = resources.displayMetrics
        val left = at.x + orbWide / 2 + vx * 0.18f < m.widthPixels / 2
        val y = inside((at.y + vy * 0.12f).roundToInt())
        FloatingCoach.prefs(this).edit().putBoolean("left", left).putFloat("height", y.toFloat() / m.heightPixels).apply()
        showSign()
        view.actor.animate().rotation(0f).setDuration(300).start()
        glide(edge(left, false), y, 420, 1.3f) {
            view.actor.pivotY = view.actor.height.toFloat()
            view.actor.scaleY = 0.84f
            view.actor.scaleX = 1.1f
            view.actor.animate().scaleX(1f).scaleY(1f).setDuration(320).setInterpolator(OvershootInterpolator(3f)).start()
            view.tick()
            view.actor.rest()
        }
        rested()
        lookForQuestion(6000)
    }

    private fun goAway(view: Body) {
        view.animate().scaleX(0f).scaleY(0f).rotation(40f).setDuration(220).setInterpolator(AccelerateInterpolator()).start()
        main.postDelayed({
            removeTarget()
            hideForGood()
        }, slow(230))
    }

    /** A bed to sleep in, and the way out. They are there before the coach is, so it stays in front of them. */
    private fun addDoor() {
        if (door != null) return
        val view = FrameLayout(this).apply {
            visibility = View.GONE
            addView(ImageView(context).apply { contentDescription = FloatingCoach.word(context, "bed") }, FrameLayout.LayoutParams(dp(64), dp(64), Gravity.CENTER_VERTICAL or Gravity.LEFT).apply { leftMargin = dp(18) })
            addView(
                ImageView(context).apply {
                    setImageResource(R.drawable.floating_away)
                    contentDescription = FloatingCoach.word(context, "hideLabel")
                },
                FrameLayout.LayoutParams(dp(64), dp(64), Gravity.CENTER_VERTICAL or Gravity.RIGHT).apply { rightMargin = dp(18) },
            )
        }
        val at = WindowManager.LayoutParams(
            dp(250), dp(100), overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            y = dp(36)
        }
        if (add(view, at)) door = view
    }

    private fun showTarget() {
        val view = door ?: return
        if (target != null) return
        caught = null
        target = view
        (bed as? ImageView)?.apply {
            setImageBitmap(FloatingCoach.picture(context, "bed"))
            visibility = if (FloatingAsks.isQuiet(context)) View.INVISIBLE else View.VISIBLE
        }
        view.animate().cancel()
        view.alpha = 1f
        view.visibility = View.VISIBLE
        for (i in 0 until view.childCount) view.getChildAt(i).apply {
            scaleX = 1f
            scaleY = 1f
            translationY = dp(80).toFloat()
            animate().translationY(0f).setDuration(260).setInterpolator(OvershootInterpolator(1.4f)).start()
        }
    }

    private val bed get() = door?.getChildAt(0)
    private val away get() = door?.getChildAt(1)

    /** Of something on the screen that doesn't move. */
    private fun middleOf(t: View): IntArray {
        val spot = IntArray(2)
        t.getLocationOnScreen(spot)
        return intArrayOf(spot[0] + t.width / 2, spot[1] + t.height / 2)
    }

    private fun overTarget(e: MotionEvent): View? {
        if ((target ?: return null).width == 0) return null
        return listOfNotNull(bed, away).firstOrNull {
            val spot = middleOf(it)
            it.visibility == View.VISIBLE && hypot(e.rawX - spot[0], e.rawY - spot[1]) < dp(if (caught === it) 78 else 58)
        }
    }

    private fun removeTarget() {
        val gone = target ?: return
        target = null
        gone.animate().alpha(0f).setDuration(140).start()
        main.postDelayed({ if (target == null) gone.visibility = View.GONE }, slow(160))
    }

    // --------------------------------------------------------------- the page

    private fun openCard() {
        if (card != null) return
        closeQuestion(quickly = true)
        val (picture, words) = FloatingCoach.page(this)
        if (picture == null) return openApp()

        val metrics = resources.displayMetrics
        val page = ImageView(this).apply {
            setImageBitmap(picture)
            adjustViewBounds = true
            contentDescription = words
            isFocusable = true
        }
        val sheets = column().apply {
            addView(page, wide())
        }
        val quiet = FloatingAsks.isQuiet(this)
        val waiting = if (quiet) null else FloatingAsks.open(this).firstOrNull()
        val paper = object : ScrollView(this) {
            override fun onMeasure(w: Int, h: Int) =
                super.onMeasure(w, View.MeasureSpec.makeMeasureSpec((metrics.heightPixels * if (waiting == null) 0.34f else 0.24f).toInt(), View.MeasureSpec.AT_MOST))
        }.apply {
            isVerticalScrollBarEnabled = false
            addView(sheets, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT))
        }
        val buttons = LinearLayout(this).apply {
            gravity = Gravity.CENTER
            addButton(FloatingCoach.hideLabel(context), FloatingCoach.word(context, "hideLabel")) { closeCard(); hideForGood() }
        }
        val actor = Actor(this).apply {
            // Poke it and it does something.
            setOnClickListener {
                it.tick()
                play(listOf("jump", "wave", "thumb", "stretch").random()) { play("calm", 1000) }
            }
        }
        val things = FloatingCoach.word(this, "quick").split(',').filter { it.isNotEmpty() && !(it == "water" && FloatingAsks.fasting(this)) }
        val moment = FloatingMoment.now(this)
        val now = when {
            waiting != null -> null
            moment.id == "water" -> "water"
            moment.id in listOf("idle", "rest", "light", "all") -> "talk".takeIf { it in things }
            else -> null
        }
        val line = when (moment.id) {
            "move" -> FloatingMoment.sport(this) ?: ""
            else -> FloatingMoment.say(this, "say_${moment.id}")
        }
        // Everything else waits behind the one thing that fits the moment.
        val rest = column().apply {
            visibility = View.GONE
            addView(paper, wide())
            addQuick(actor, things - setOfNotNull(now))
            addView(buttons, wide())
        }
        val column = sheet().apply {
            isClickable = true // a tap on the paper itself doesn't close it
            if (waiting != null) {
                val top = column()
                fill(top, waiting, null)
                addView(top, wide())
            }
            else addText(line)
            if (moment.id !in listOf("adhan", "urgent", "window")) comingUp()?.let { addView(it, wide()) }
            if (quiet) {
                addView(row().apply { addButton(FloatingCoach.picture(context, "quiet_end"), FloatingCoach.word(context, "quiet_end")) { wake() } }, wide())
            }
            if (now != null) addQuick(actor, listOf(now), true)
            val go = when (moment.id) { "after" -> "go_tasbih"; "move" -> "go_move"; "night" -> "go_night"; else -> null }
            if (go != null && waiting == null) {
                addView(
                    row().apply {
                        addButton(FloatingCoach.picture(context, go), FloatingCoach.word(context, go), dp(62)) {
                            when (go) {
                                "go_tasbih" -> {
                                    closeCard()
                                    main.postDelayed({ showPaper(60_000) { note -> count(note) } }, slow(500))
                                }
                                "go_move" -> goTo("corner:fitness")
                                else -> goTo("azkar_sleep")
                            }
                        }
                    },
                    wide(),
                )
            }
            if (FloatingAsks.isResting(context)) {
                addView(
                    row().apply {
                        addButton(FloatingCoach.picture(context, "rest_end"), FloatingAsks.restWords(context).lastOrNull() ?: "") {
                            FloatingAsks.endRest(context)
                            closeCard()
                            lookForQuestion(1500)
                        }
                    },
                    wide(),
                )
            }
            val more = row()
            more.addButton(FloatingCoach.openLabel(context), FloatingCoach.word(context, "openLabel")) { goTo(placeOf(moment)) }
            more.addButton(FloatingCoach.picture(context, "more"), FloatingCoach.word(context, "more")) {
                // Answered here and not on the drawn page yet.
                for (name in FloatingAsks.notOnPage(context, FloatingCoach.today())) sheets.addPicture(name, null)
                it.visibility = View.GONE
                rest.visibility = View.VISIBLE
                rest.stagger()
                page.sendAccessibilityEvent(AccessibilityEvent.TYPE_VIEW_FOCUSED)
                actor.play("jump") { actor.play("calm", 1000) }
            }
            if (more.childCount < 2) rest.visibility = View.VISIBLE
            addView(more, wide())
            addView(rest, wide())
        }
        val screen = object : FrameLayout(this) {
            override fun dispatchKeyEvent(event: KeyEvent): Boolean {
                if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                    if (event.action == KeyEvent.ACTION_UP) closeCard()
                    return true
                }
                return super.dispatchKeyEvent(event)
            }

            override fun onAttachedToWindow() {
                super.onAttachedToWindow()
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    findOnBackInvokedDispatcher()?.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT) { closeCard() }
                }
            }
        }.apply {
            isFocusableInTouchMode = true
            setOnClickListener { closeCard() }
            addView(View(context).apply { setBackgroundColor(Color.argb(120, 30, 24, 12)) }, FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT)
            // The coach stands on its page.
            val stage = this@FloatingCoachService.column().apply {
                clipChildren = false
                clipToPadding = false
                addView(column, LinearLayout.LayoutParams(pageWidth, LinearLayout.LayoutParams.WRAP_CONTENT))
                addView(actor, 0, LinearLayout.LayoutParams(dp(84), dp(127)).apply { bottomMargin = -dp(23) })
                actor.elevation = OVER
            }
            clipChildren = false
            addView(stage, FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.CENTER))
        }
        val at = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, overlayType(),
            WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
            PixelFormat.TRANSLUCENT,
        ).apply {
            // Behind the bars at the top and bottom too.
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                fitInsetsTypes = 0
                layoutInDisplayCutoutMode = WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
            }
        }
        if (!add(screen, at)) return
        card = screen
        hero = actor
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        screen.requestFocus()
        screen.getChildAt(0).apply {
            alpha = 0f
            animate().alpha(1f).setDuration(220).start()
        }
        val opens = FloatingPaper.can(this)
        if (!opens) column.stagger()
        screen.viewTreeObserver.addOnPreDrawListener(object : ViewTreeObserver.OnPreDrawListener {
            override fun onPreDraw(): Boolean {
                screen.viewTreeObserver.removeOnPreDrawListener(this)
                // It jumps from the edge of the screen onto the page, which opens under its feet.
                orb?.visibility = View.INVISIBLE
                val (x, y, size) = fromOrb(actor)
                actor.translationX = x
                actor.translationY = y
                actor.scaleX = size
                actor.scaleY = size
                actor.animate().translationX(0f).scaleX(1f).scaleY(1f).setDuration(380).setInterpolator(DecelerateInterpolator()).start()
                ObjectAnimator.ofFloat(actor, View.TRANSLATION_Y, y, 0f).setDuration(380).apply { interpolator = OvershootInterpolator(1.6f) }.start()
                if (!opens || !paperIn(screen, column, true) { column.alpha = 1f }) unfold(column, column.width / 2f, 0f)
                return true
            }
        })
        actor.play(if (waiting == null) "wave" else "come") { actor.play("calm", 1000) }
    }

    /** The page's paper, behind the coach: it opens under its feet, or is crumpled and goes home with it. */
    private fun paperIn(screen: FrameLayout, column: View, opening: Boolean, then: () -> Unit): Boolean {
        val picture = FloatingPaper.pictureOf(column) ?: return false
        val spot = IntArray(2)
        column.getLocationOnScreen(spot)
        val middle = PointF(spot[0] + column.width / 2f, spot[1] + column.height / 2f)
        val from = if (opening) PointF(middle.x, spot[1].toFloat()) else handOnScreen(false) ?: return false
        val paper = FloatingPaper(this, picture, FloatingPaper.isHoly(column), middle, from)
        column.alpha = 0f
        screen.addView(paper, 1, FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.MATCH_PARENT))
        paper.play(opening, if (opening) 140 else 0) {
            then()
            if (opening) main.post { screen.removeView(paper) }
        }
        return true
    }

    /** The next prayer, and how long there is until it. */
    private fun comingUp(): View? {
        val (time, name) = FloatingAsks.nextPrayer(this) ?: return null
        return TextView(this).apply {
            text = FloatingCoach.word(context, "comingUp").replace("{p}", name)
                .replace("{t}", FloatingMoment.span(context, time))
            textSize = 19f
            includeFontPadding = false
            minHeight = dp(34)
            typeface = hand
            gravity = Gravity.CENTER
            setTextColor(Color.rgb(150, 98, 30))
            setPadding(0, dp(4), 0, 0)
        }
    }

    /** How far and how big the coach at the edge is, seen from the one on the page. */
    private fun fromOrb(actor: View): Triple<Float, Float, Float> {
        val body = orb ?: return Triple(0f, 0f, 1f)
        val from = IntArray(2)
        body.getLocationOnScreen(from)
        val spot = IntArray(2)
        (actor.parent as View).getLocationOnScreen(spot)
        return Triple(
            from[0] + orbWide / 2f - (spot[0] + actor.left + actor.width / 2f),
            from[1] + orbHigh / 2f - (spot[1] + actor.top + actor.height / 2f),
            dp(94).toFloat() / actor.height,
        )
    }

    /** Things to do right here, without opening the app; [alone] is the one for this moment, with a word about it. */
    private fun LinearLayout.addQuick(actor: Actor, things: List<String>, alone: Boolean = false) {
        if (things.isEmpty()) return
        val row = row()
        for (thing in things) {
            val large = if (alone) FloatingCoach.picture(context, "now_$thing") else null
            val picture = large ?: FloatingCoach.picture(context, "quick_$thing") ?: continue
            val wide = if (large != null) dp(88) * large.width / large.height else dp(92)
            val high = dp(if (large != null) 88 else 86)
            val cell = FrameLayout(context).apply {
                addView(ImageView(context).apply { setImageBitmap(picture) }, FrameLayout.LayoutParams(wide, high))
                contentDescription = FloatingCoach.word(context, if (large != null) "now_$thing" else "quick_$thing")
                springy()
            }
            val count = TextView(context).apply {
                textSize = 13f
                gravity = Gravity.CENTER
                setTextColor(Color.WHITE)
                typeface = Typeface.DEFAULT_BOLD
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(Color.rgb(47, 111, 143))
                    setStroke(dp(2), Color.rgb(255, 253, 246))
                }
            }
            var offerBack = {}
            fun drunk() {
                val cups = FloatingAsks.cups(context)
                count.text = cups.toString()
                count.visibility = if (cups == 0) View.GONE else View.VISIBLE
            }
            if (thing == "water") {
                val back = ImageView(context).apply {
                    setImageBitmap(FloatingCoach.picture(context, "undo_cup"))
                    contentDescription = FloatingCoach.word(context, "undo")
                    visibility = View.GONE
                    springy()
                }
                val gone = Runnable { back.visibility = View.GONE }
                back.setOnClickListener {
                    it.tick()
                    FloatingAsks.undrink(context)
                    drunk()
                    actor.play("thumb") { actor.play("calm", 1000) }
                    main.removeCallbacks(gone)
                    gone.run()
                }
                offerBack = {
                    back.visibility = View.VISIBLE
                    back.scaleX = 0f
                    back.scaleY = 0f
                    back.animate().scaleX(1f).scaleY(1f).setDuration(260).setInterpolator(OvershootInterpolator(2f)).start()
                    main.removeCallbacks(gone)
                    main.postDelayed(gone, slow(6000))
                }
                cell.addView(back, FrameLayout.LayoutParams(dp(36), dp(36), Gravity.TOP or Gravity.LEFT))
                cell.addView(count, FrameLayout.LayoutParams(dp(26), dp(26), Gravity.TOP or Gravity.RIGHT))
                drunk()
            }
            cell.setOnClickListener {
                it.tick()
                if (thing != "water") {
                    val morning = Calendar.getInstance().get(Calendar.HOUR_OF_DAY) in 4..13
                    FloatingAsks.openLater(context, if (thing == "talk") "coach" else if (morning) "azkar_morning" else "azkar_evening")
                    closeCard()
                    openApp()
                    return@setOnClickListener
                }
                FloatingAsks.drink(context)
                untold = true
                drunk()
                offerBack()
                count.scaleX = 0.4f
                count.scaleY = 0.4f
                count.animate().scaleX(1f).scaleY(1f).setDuration(320).setInterpolator(OvershootInterpolator(4f)).start()
                actor.play("water") { actor.play("calm", 1000) }
            }
            row.addView(cell, LinearLayout.LayoutParams(wide, high).apply { setMargins(dp(4), 0, dp(4), 0) })
        }
        addView(row, wide())
    }

    private fun LinearLayout.addButton(picture: Bitmap?, label: String, height: Int = dp(58), onTap: (View) -> Unit) {
        if (picture == null) {
            if (label.isEmpty()) return
            addView(
                plain(label, dp(14)).apply { setOnClickListener { onTap(it) } },
                LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, height).apply { setMargins(dp(3), 0, dp(3), 0) },
            )
            return
        }
        addView(
            ImageView(context).apply {
                setImageBitmap(picture)
                contentDescription = label
                springy()
                setOnClickListener {
                    it.tick()
                    onTap(it)
                }
            },
            LinearLayout.LayoutParams(height * picture.width / picture.height, height).apply { setMargins(dp(3), 0, dp(3), 0) },
        )
    }

    private fun closeCard() {
        arcGone()
        val open = card ?: return
        card = null
        val actor = hero ?: return
        hero = null
        tellNow()
        lookForQuestion(4 * 60_000)
        // The page is crumpled up and the coach jumps back to its edge with it.
        open.isEnabled = false
        val stage = actor.parent as ViewGroup
        val page = stage.getChildAt(1)
        (open.getChildAt(1) as? FloatingPaper)?.let(open::removeView) // closed before it was open
        var gone = false
        val away = {
            if (!gone) {
                gone = true
                orb?.visibility = View.VISIBLE
                windows.removeView(open)
            }
        }
        open.getChildAt(0).animate().alpha(0f).setDuration(FOLD).start()
        val crumples = !full && page.alpha == 1f && FloatingPaper.can(this) && paperIn(open, page, false, away)
        if (!crumples) page.animate().scaleX(0.3f).scaleY(0.2f).alpha(0f).setStartDelay(0).setDuration(FOLD).setInterpolator(AccelerateInterpolator()).start()
        val (x, y, size) = fromOrb(actor)
        actor.animate().translationX(x).translationY(y).scaleX(size).scaleY(size).setStartDelay(0)
            .setDuration(if (crumples) FloatingPaper.CLOSING - 80 else FOLD).setInterpolator(DecelerateInterpolator()).start()
        // The paper calls it itself; this is for when it can't.
        main.postDelayed(away, if (crumples) slow(2 * FloatingPaper.CLOSING) else slow(FOLD) + 20)
        if (hiding) return stepAside()
        comeOut()
        rested()
    }

    private fun appIntent() = Intent(this, MainActivity::class.java)
        .setAction(Intent.ACTION_MAIN)
        .addCategory(Intent.CATEGORY_LAUNCHER)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)

    private fun openApp() = startActivity(appIntent())

    // ------------------------------------------- the notice Android asks for

    private fun note(): Notification {
        val title = FloatingCoach.word(this, "noteTitle").ifEmpty { getString(applicationInfo.labelRes.takeIf { it != 0 } ?: R.string.widget_name) }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            (getSystemService(NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(
                NotificationChannel(CHANNEL, title, NotificationManager.IMPORTANCE_MIN).apply { setShowBadge(false) },
            )
            Notification.Builder(this, CHANNEL)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(this).setPriority(Notification.PRIORITY_MIN)
        }
        val fixed = PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        val hide = PendingIntent.getService(this, 1, Intent(this, FloatingCoachService::class.java).setAction(HIDE), fixed)
        return builder
            .setSmallIcon(R.drawable.floating_note)
            .setContentTitle(title)
            .setContentIntent(PendingIntent.getActivity(this, 0, appIntent(), fixed))
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, FloatingCoach.word(this, "hideLabel").ifEmpty { "✕" }, hide).build())
            .build()
    }
}
