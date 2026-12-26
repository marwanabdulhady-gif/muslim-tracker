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
import android.icu.text.MeasureFormat
import android.icu.util.Measure
import android.icu.util.MeasureUnit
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
        private const val LIFE = 25_000L // between the small things the coach does by itself
    }

    private lateinit var windows: WindowManager
    private val main = Handler(Looper.getMainLooper())
    private var orb: Body? = null
    private var orbAt: WindowManager.LayoutParams? = null
    private var card: FrameLayout? = null
    private var hero: Actor? = null // the coach on the open page
    private var door: FrameLayout? = null
    private var target: View? = null // the door, while it's open
    private var caught = false // held over the ✕
    private var gliding: ValueAnimator? = null

    private var question: Swipe? = null // the open note
    private var said: LinearLayout? = null // what is written on it
    private val flying = mutableSetOf<View>() // paper between it and the coach
    private var untold = false // answered, but it can still be taken back
    private val ask = Runnable { askNow() }
    private val onTime = Runnable { askNow() }
    private val hush = Runnable { closeQuestion() }
    private val tuck = Runnable { tuckAway() }
    private val live = Runnable { doSomething() }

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
                    FloatingActs.forget()
                }
                else -> {
                    closeCard()
                    closeQuestion()
                    liveIn(4000)
                    lookForQuestion(3000)
                    waitForQuestion()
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
        return START_STICKY
    }

    override fun onDestroy() {
        running = null
        unregisterReceiver(screen)
        main.removeCallbacks(ask)
        main.removeCallbacks(onTime)
        closeQuestion(quickly = true)
        closeCard()
        flying.toList().forEach(::land)
        removeOrb()
        removeTarget()
        super.onDestroy()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        closeCard()
        closeQuestion(quickly = true)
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
    private fun askNow() {
        FloatingAsks.setAlarm(this)
        if (appInFront || card != null || question != null || orb == null) return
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
        val now = FloatingAsks.due(this) ?: return
        if (full) return peek()
        val verse = if (FloatingAsks.rounds(this, now) > 0) FloatingAsks.nextVerse(this, now, FloatingAsks.tone(this, now)) else null
        val tone = FloatingAsks.tone(this, now)
        val note = sheet()
        fill(note, now, verse)
        if (!showNote(note)) return
        orb?.actor?.play(if (tone >= 3) "watch" else if (tone == 2) "come" else "wave", 2)
        FloatingAsks.asked(this, now)
        FloatingAsks.removeNotice(this)
        buzz()
        hushIn(60_000)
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
            if (flung) closeQuestion() else hushIn(20_000)
        }.apply {
            addView(box, FrameLayout.LayoutParams(pageWidth + 2 * air, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.CENTER_HORIZONTAL))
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
        comeOut()
        box.alpha = 0f
        box.viewTreeObserver.addOnPreDrawListener(object : ViewTreeObserver.OnPreDrawListener {
            override fun onPreDraw(): Boolean {
                box.viewTreeObserver.removeOnPreDrawListener(this)
                if (!FloatingPaper.can(this@FloatingCoachService) || !fly(note, true) { box.alpha = 1f }) {
                    unfold(box, if (atLeft) dp(50).toFloat() else pageWidth - dp(26).toFloat(), if (below) 0f else note.height.toFloat())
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
        into.addPicture("ask_${ask.key}_$line", ask.words[line])
        if (verse != null) into.addPicture(verse, null)
        into.addView(
            row().apply {
                addButton(FloatingCoach.picture(context, "yes_${ask.about}"), ask.yes, dp(62)) { box ->
                    FloatingAsks.answer(context, ask, tone, tell = false)
                    untold = true
                    // Glad along with them, in the way that suits it.
                    coach?.play(when (ask.about) { "prayer" -> "dua"; "quran" -> "read"; else -> "jump" })
                    // The box is ticked first, and seen ticked.
                    FloatingCoach.picture(context, "ticked_${ask.about}")?.let { (box as? ImageView)?.setImageBitmap(it) }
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
        into.addView(
            row().apply {
                if (ask.together.isNotEmpty()) {
                    addButton(FloatingCoach.picture(context, "together_${ask.about}"), ask.together) {
                        FloatingAsks.asked(context, ask)
                        FloatingAsks.openLater(context, if (ask.about == "azkar") ask.key else "together_${ask.about}")
                        closeQuestion()
                        closeCard()
                        openApp()
                    }
                }
                addButton(FloatingCoach.picture(context, "not_yet"), ask.later) {
                    FloatingAsks.later(context, ask)
                    coach?.play("thumb")
                    // Something good to hear on the way, unless it was just there.
                    reply(into, listOfNotNull("later_$tone", if (verse == null) FloatingAsks.nextVerse(context, ask, minOf(tone, 2)) else null), if (verse == null) 12_000 else 3500)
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

    /** What the coach says to a yes, and the way back from it. */
    private fun thank(into: LinearLayout, ask: Ask, tone: Int, verse: String?) {
        reply(into, listOf("done_${ask.key}_$tone"), 6000)
        into.addView(
            row().apply {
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
        into.stagger()
        into.setOnClickListener {
            closeQuestion()
            closeCard()
        }
        showSign()
        FloatingAsks.setAlarm(this)
        if (into === said) hushIn(ms)
    }

    private val pageWidth get() = minOf(dp(330), resources.displayMetrics.widthPixels - dp(32))

    private fun column() = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER_HORIZONTAL
    }

    private fun row() = LinearLayout(this).apply { gravity = Gravity.CENTER }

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
        orb?.let {
            it.actor.redraw()
            showQuiet()
            return
        }
        val view = Body(this, dp(62), dp(94), dp(27)).apply {
            contentDescription = FloatingCoach.word(this@FloatingCoachService, "orbLabel")
            setOnClickListener { openCard() }
            setOnLongClickListener {
                offerQuiet()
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
        if (!FloatingAsks.isQuiet(this)) view.actor.play("wave")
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

    private fun saw(whole: Boolean, keys: Int) {
        if (whole == full && keys == keysTop) return
        full = whole
        keysTop = keys
        if (card != null) return // its own window, not another app's
        // Not from inside the measuring of a window.
        main.post { stepAside() }
    }

    /** Behind the edge while something has the whole screen, above the keyboard while there is one. */
    private fun stepAside() {
        val body = orb ?: return
        if (full || keysTop > 0) closeQuestion(quickly = true)
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        if (full) {
            body.actor.rest()
            glide(if (atLeft) -orbWide else resources.displayMetrics.widthPixels, home(), 260, 0f)
        } else {
            tuckAway()
            if (keysTop == 0) {
                liveIn(LIFE)
                lookForQuestion(2500)
            }
        }
    }

    /** Looks in on a video with the card of what waits, says nothing, and leaves. */
    private fun peek() {
        val body = orb ?: return
        showSign()
        glide(edge(atLeft, true), home(), 420, 0f)
        body.actor.play("come")
        main.postDelayed({ if (full && card == null) stepAside() }, slow(5000))
        lookForQuestion(5 * 60_000)
    }

    // ------------------------------------------------------ a little quiet

    /** Held down: for how long should it leave the user alone? */
    private fun offerQuiet() {
        if (card != null) return
        closeQuestion(quickly = true)
        val note = sheet()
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
        if (!showNote(note)) return
        orb?.actor?.play(if (sleeping) "sleepy" else "thumb")
        hushIn(20_000)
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
        val to = if (FloatingAsks.isQuiet(this)) 0.55f else 1f
        if (body.actor.alpha != to) body.actor.animate().alpha(to).setDuration(300).start()
        showSign()
    }

    /** What the coach would like to ask about, as a card in its hand. */
    private fun showSign() {
        val body = orb ?: return
        val waiting = if (FloatingAsks.isQuiet(this)) null else FloatingAsks.open(this).firstOrNull()
        val picture = waiting?.let { FloatingCoach.picture(this, "sign_${it.about}") }
        (body.sign.layoutParams as FrameLayout.LayoutParams).apply {
            gravity = Gravity.BOTTOM or if (atLeft) Gravity.RIGHT else Gravity.LEFT
            setMargins(dp(6), 0, dp(6), dp(20))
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

    /** Where it stands: all of it, or [peeking] from behind the edge. */
    private fun edge(left: Boolean, peeking: Boolean): Int {
        val seen = if (peeking) dp(46) else orbWide - dp(4)
        return if (left) seen - orbWide else resources.displayMetrics.widthPixels - seen
    }

    private fun place(at: WindowManager.LayoutParams) {
        at.x = edge(atLeft, orb?.actor?.rotation?.let { it != 0f } ?: false)
        at.y = home()
    }

    /** The height the user left it at, or above the keyboard. */
    private fun home() = inside((FloatingCoach.prefs(this).getFloat("height", 0.35f) * resources.displayMetrics.heightPixels).roundToInt())

    private fun inside(y: Int): Int {
        val floor = if (keysTop > 0) keysTop - dp(84) else resources.displayMetrics.heightPixels
        return y.coerceIn(dp(40), (floor - orbHigh - dp(24)).coerceAtLeast(dp(40)))
    }

    private fun glide(x: Int, y: Int, ms: Long, spring: Float, then: () -> Unit = {}) {
        val at = orbAt ?: return
        gliding?.cancel()
        val fromX = at.x
        val fromY = at.y
        gliding = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = ms
            val along = if (spring > 0) OvershootInterpolator(spring) else DecelerateInterpolator()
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

    /** Steps out from behind the edge. */
    private fun comeOut() {
        main.removeCallbacks(tuck)
        orb?.actor?.animate()?.rotation(0f)?.setDuration(260)?.start()
        glide(edge(atLeft, false), home(), 360, 1.6f)
    }

    /** Out of the way when nobody needs it: half behind the edge, leaning in to look. */
    private fun tuckAway() {
        if (question != null || card != null || full) return
        val body = orb ?: return
        body.actor.pivotX = body.actor.width / 2f
        body.actor.pivotY = body.actor.height.toFloat()
        body.actor.animate().rotation(if (atLeft) 9f else -9f).setDuration(320).start()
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
        if (!(getSystemService(POWER_SERVICE) as PowerManager).isInteractive || question != null || card != null || full || keysTop > 0) return
        if (FloatingAsks.isQuiet(this)) {
            // Turns over in its sleep.
            body.actor.play("sleepy")
            return liveIn(4 * LIFE)
        }
        showQuiet() // it may have just ended
        val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
        val acts = when {
            FloatingAsks.open(this).firstOrNull()?.about == "prayer" -> listOf("pray", "come")
            FloatingAsks.open(this).isNotEmpty() -> listOf("watch", "come")
            hour < 5 || hour >= 23 -> listOf("sleepy")
            hour < 10 -> listOf("stretch", "calm", "wave")
            hour >= 17 && !FloatingAsks.fasting(this) -> listOf("tea", "calm", "read")
            else -> listOf("calm", "wave", "read")
        }
        val act = acts.random()
        if (act == "pray") {
            // All of it and its rug, with nothing in front.
            comeOut()
            body.sign.visibility = View.GONE
            body.actor.play(act) {
                showSign()
                rested()
            }
            return liveIn(2 * LIFE)
        }
        body.actor.play(act)
        liveIn(LIFE)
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
        main.removeCallbacks(tuck)
        main.removeCallbacks(live)
        gliding?.cancel()
        orb?.let { windows.removeView(it) }
        door?.let { windows.removeView(it) }
        probe?.let { windows.removeView(it) }
        door = null
        probe = null
        full = false
        keysTop = 0
        target = null
        orb = null
        orbAt = null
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
                    main.postDelayed(hold, ViewConfiguration.getLongPressTimeout().toLong())
                    v.animate().scaleX(0.92f).scaleY(0.92f).setDuration(90).start()
                }
                MotionEvent.ACTION_MOVE -> {
                    speed?.addMovement(seen)
                    val dx = e.rawX - fromX
                    val dy = e.rawY - fromY
                    if (!moving && (abs(dx) > slop || abs(dy) > slop)) {
                        moving = true
                        main.removeCallbacks(hold)
                        closeQuestion()
                        main.removeCallbacks(tuck)
                        main.removeCallbacks(live)
                        v.tick()
                        v.animate().scaleX(1f).scaleY(1f).setDuration(140).start()
                        view.actor.animate().cancel()
                        view.actor.pivotX = view.actor.width / 2f
                        view.actor.pivotY = view.actor.height * 0.12f
                        view.actor.rotation = 0f
                        view.actor.play("held", 1000)
                        showTarget()
                    }
                    if (moving) {
                        val over = overTarget(e)
                        if (over != caught) {
                            caught = over
                            v.tick()
                            door?.getChildAt(0)?.animate()?.scaleX(if (over) 1.2f else 1f)?.scaleY(if (over) 1.2f else 1f)?.setDuration(140)?.start()
                            v.animate().scaleX(if (over) 0.65f else 1f).scaleY(if (over) 0.65f else 1f).setDuration(140).start()
                        }
                        val spot = targetSpot()
                        // From behind the edge it comes under the finger, not beside it.
                        val pulled = minOf(1f, hypot(dx, dy) / dp(60))
                        at.x = if (over && spot != null) spot[0] - off[0] - orbWide / 2 else (startX + dx + (fromX - off[0] - orbWide / 2 - startX) * pulled).roundToInt()
                        at.y = if (over && spot != null) spot[1] - off[1] - orbHigh / 2 else startY + dy.roundToInt()
                        windows.updateViewLayout(v, at)
                        speed?.computeCurrentVelocity(1000)
                        val swing = ((speed?.xVelocity ?: 0f) / density / 60).coerceIn(-16f, 16f)
                        view.actor.rotation += (swing - view.actor.rotation) * 0.25f
                    }
                }
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    main.removeCallbacks(hold)
                    if (!caught) v.animate().scaleX(1f).scaleY(1f).setDuration(200).setInterpolator(OvershootInterpolator(3f)).start()
                    speed?.computeCurrentVelocity(1000)
                    val vx = speed?.xVelocity ?: 0f
                    val vy = speed?.yVelocity ?: 0f
                    speed?.recycle()
                    speed = null
                    when {
                        held && !moving -> {}
                        !moving && e.actionMasked == MotionEvent.ACTION_UP -> v.performClick()
                        !moving -> rested()
                        caught -> goAway(view)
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

    /** The way out. It's there before the coach is, so the coach stays in front of it. */
    private fun addDoor() {
        if (door != null) return
        val view = FrameLayout(this).apply {
            visibility = View.GONE
            addView(
                ImageView(context).apply {
                    setImageResource(R.drawable.floating_away)
                    contentDescription = FloatingCoach.word(context, "hideLabel")
                },
                FrameLayout.LayoutParams(dp(64), dp(64), Gravity.CENTER),
            )
        }
        val at = WindowManager.LayoutParams(
            dp(100), dp(100), overlayType(),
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
        caught = false
        target = view
        view.animate().cancel()
        view.alpha = 1f
        view.visibility = View.VISIBLE
        view.getChildAt(0).apply {
            scaleX = 1f
            scaleY = 1f
            translationY = dp(80).toFloat()
            animate().translationY(0f).setDuration(260).setInterpolator(OvershootInterpolator(1.4f)).start()
        }
    }

    private fun targetSpot(): IntArray? {
        val t = target ?: return null
        if (t.width == 0) return null
        val spot = IntArray(2)
        t.getLocationOnScreen(spot)
        return intArrayOf(spot[0] + t.width / 2, spot[1] + t.height / 2)
    }

    private fun overTarget(e: MotionEvent): Boolean {
        val spot = targetSpot() ?: return false
        return hypot(e.rawX - spot[0], e.rawY - spot[1]) < dp(if (caught) 88 else 72)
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
            addButton(FloatingCoach.openLabel(context), FloatingCoach.word(context, "openLabel")) { closeCard(); openApp() }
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
        val now = if (waiting == null && !quiet) FloatingAsks.fitsNow(this, things) else null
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
            comingUp()?.let { addView(it, wide()) }
            if (quiet) {
                addView(row().apply { addButton(FloatingCoach.picture(context, "quiet_end"), FloatingCoach.word(context, "quiet_end")) { wake() } }, wide())
            }
            if (now != null) addQuick(actor, listOf(now), true)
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
            more.addButton(FloatingCoach.picture(context, "more"), FloatingCoach.word(context, "more")) {
                // Answered here and not on the drawn page yet.
                for (name in FloatingAsks.notOnPage(context, FloatingCoach.today())) sheets.addPicture(name, null)
                more.visibility = View.GONE
                rest.visibility = View.VISIBLE
                rest.stagger()
                page.sendAccessibilityEvent(AccessibilityEvent.TYPE_VIEW_FOCUSED)
                actor.play("jump") { actor.play("calm", 1000) }
            }
            if (more.childCount == 0) rest.visibility = View.VISIBLE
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
        val minutes = ((time - System.currentTimeMillis()) / 60_000 + 1).toInt()
        val locale = Locale.forLanguageTag(FloatingCoach.word(this, "locale").ifEmpty { "en" })
        val left = listOfNotNull(
            Measure(minutes / 60, MeasureUnit.HOUR).takeIf { minutes >= 60 },
            Measure(minutes % 60, MeasureUnit.MINUTE).takeIf { minutes % 60 > 0 },
        )
        return TextView(this).apply {
            text = FloatingCoach.word(context, "comingUp").replace("{p}", name)
                .replace("{t}", MeasureFormat.getInstance(locale, MeasureFormat.FormatWidth.WIDE).formatMeasures(*left.toTypedArray()))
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
        if (full) return stepAside()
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
