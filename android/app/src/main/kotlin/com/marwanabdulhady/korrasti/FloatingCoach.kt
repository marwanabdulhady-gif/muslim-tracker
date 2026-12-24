package com.marwanabdulhady.korrasti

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
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.Rect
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
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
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
        if (word(context, "art") != art) prefs(context).edit().putString("art", art).remove("drawn").apply()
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
    }

    private lateinit var windows: WindowManager
    private val main = Handler(Looper.getMainLooper())
    private var orb: Orb? = null
    private var orbAt: WindowManager.LayoutParams? = null
    private var card: FrameLayout? = null
    private var target: ImageView? = null

    private var question: LinearLayout? = null
    private val ask = Runnable { askNow() }
    private val onTime = Runnable { askNow() }
    private val hush = Runnable { closeQuestion() }

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent?) {
            when (intent?.action) {
                Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED -> waitForQuestion()
                Intent.ACTION_SCREEN_OFF -> {
                    closeCard()
                    closeQuestion()
                    main.removeCallbacks(onTime)
                }
                else -> {
                    closeCard()
                    closeQuestion()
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
        closeQuestion()
        closeCard()
        removeOrb()
        removeTarget()
        super.onDestroy()
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        closeCard()
        closeQuestion()
        val at = orbAt ?: return
        settle(at, atLeft = FloatingCoach.prefs(this).getBoolean("left", true))
    }

    /** Shows what should be showing now, with the newest pictures. */
    fun refresh() {
        if (!FloatingCoach.isOn(this)) {
            stopSelf()
            return
        }
        if (appInFront) {
            main.removeCallbacks(ask)
            closeQuestion()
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
        orb?.let {
            it.waiting = FloatingAsks.open(this).isNotEmpty()
            it.invalidate()
        }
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

    /** Asks beside the button, without covering or stopping what the user is doing. */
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
        val now = FloatingAsks.due(this) ?: return
        val verse = if (FloatingAsks.rounds(this, now) > 0) FloatingAsks.nextVerse(this, now, FloatingAsks.tone(this, now)) else null
        val column = column()
        fill(column, now, verse)
        val m = resources.displayMetrics
        val at = WindowManager.LayoutParams(
            pageWidth, WindowManager.LayoutParams.WRAP_CONTENT, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = (orbAt?.y ?: 0) + orbSize + dp(6)
        }
        column.addOnLayoutChangeListener { v, _, _, _, _, _, _, _, _ ->
            // Near the bottom of the screen it goes above the button instead.
            val orbY = orbAt?.y ?: return@addOnLayoutChangeListener
            val below = orbY + orbSize + dp(6)
            val y = if (below + v.height + dp(40) <= m.heightPixels) below else (orbY - v.height - dp(6)).coerceAtLeast(dp(30))
            if (y != at.y && question === v) {
                at.y = y
                main.post { if (question === v) windows.updateViewLayout(v, at) }
            }
        }
        if (!add(column, at)) return
        question = column
        FloatingAsks.asked(this, now)
        FloatingAsks.removeNotice(this)
        unfold(column)
        buzz()
        hushIn(60_000)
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

    private fun closeQuestion() {
        main.removeCallbacks(hush)
        val open = question ?: return
        question = null
        main.post { windows.removeView(open) }
        lookForQuestion(4 * 60_000) // something else may be waiting its turn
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
                addButton(FloatingCoach.picture(context, "yes_${ask.about}"), ask.yes) {
                    FloatingAsks.answer(context, ask, tone)
                    reply(into, listOf("done_${ask.key}_$tone"), 3500)
                }
                if (ask.together.isNotEmpty()) {
                    addButton(FloatingCoach.picture(context, "together"), ask.together) {
                        FloatingAsks.asked(context, ask)
                        FloatingAsks.openLater(context, ask.key)
                        closeQuestion()
                        closeCard()
                        openApp()
                    }
                }
                addButton(FloatingCoach.picture(context, "not_yet"), ask.later) {
                    FloatingAsks.later(context, ask)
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
        for (n in names) into.addPicture(n, null)
        into.setOnClickListener {
            closeQuestion()
            closeCard()
        }
        orb?.let {
            it.waiting = FloatingAsks.open(this).isNotEmpty()
            it.invalidate()
        }
        FloatingAsks.setAlarm(this)
        if (into === question) hushIn(ms)
    }

    private val pageWidth get() = minOf(dp(330), resources.displayMetrics.widthPixels - dp(32))

    private fun column() = LinearLayout(this).apply {
        orientation = LinearLayout.VERTICAL
        gravity = Gravity.CENTER_HORIZONTAL
    }

    private fun row() = LinearLayout(this).apply { gravity = Gravity.CENTER }

    private fun wide() = LinearLayout.LayoutParams(pageWidth, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = dp(6) }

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
            },
            wide(),
        )
    }

    /** Words whose picture isn't drawn yet. */
    private fun plain(words: String, pad: Int) = TextView(this).apply {
        text = words
        textSize = 16f
        gravity = Gravity.CENTER
        setTextColor(Color.rgb(48, 44, 40))
        setPadding(pad, pad / 2, pad, pad / 2)
        background = GradientDrawable().apply {
            setColor(Color.rgb(253, 250, 240))
            setStroke(dp(1), Color.rgb(200, 190, 170))
            cornerRadius = dp(14).toFloat()
        }
    }

    private fun unfold(view: View) {
        val left = FloatingCoach.prefs(this).getBoolean("left", true)
        view.pivotX = if (left) 0f else pageWidth.toFloat()
        view.pivotY = 0f
        view.scaleX = 0.7f
        view.scaleY = 0.7f
        view.alpha = 0f
        view.animate().scaleX(1f).scaleY(1f).alpha(1f).setDuration(260).setInterpolator(OvershootInterpolator(1.1f)).start()
    }

    // ------------------------------------------------------------- the button

    /** The coach's seal, with a dot while a question waits. */
    private class Orb(context: Context) : ImageView(context) {
        var waiting = false
        private val dot = Paint(Paint.ANTI_ALIAS_FLAG)

        override fun onDraw(canvas: Canvas) {
            super.onDraw(canvas)
            if (!waiting) return
            val r = width * 0.11f
            dot.color = Color.rgb(253, 250, 240)
            canvas.drawCircle(width - r * 1.5f, r * 1.5f, r * 1.3f, dot)
            dot.color = Color.rgb(192, 69, 52)
            canvas.drawCircle(width - r * 1.5f, r * 1.5f, r, dot)
        }
    }

    private val density get() = resources.displayMetrics.density
    private fun dp(v: Int) = (v * density).roundToInt()
    private val orbSize get() = dp(60)

    private fun overlayType() =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else @Suppress("DEPRECATION") WindowManager.LayoutParams.TYPE_PHONE

    private fun showOrb() {
        val picture = FloatingCoach.orb(this) ?: return
        orb?.let {
            it.setImageBitmap(picture)
            return
        }
        val view = Orb(this).apply {
            setImageBitmap(picture)
            contentDescription = FloatingCoach.word(this@FloatingCoachService, "orbLabel")
            setOnClickListener { openCard() }
            // It rests on the edge, where a swipe would otherwise mean "back".
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                addOnLayoutChangeListener { v, _, _, _, _, _, _, _, _ ->
                    v.systemGestureExclusionRects = listOf(Rect(0, 0, v.width, v.height))
                }
            }
        }
        val saved = FloatingCoach.prefs(this)
        val at = WindowManager.LayoutParams(
            orbSize, orbSize, overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.LEFT
            y = (saved.getFloat("height", 0.35f) * resources.displayMetrics.heightPixels).roundToInt()
        }
        place(at, saved.getBoolean("left", true))
        drag(view, at)
        if (!add(view, at)) return
        orb = view
        orbAt = at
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
        orb?.let { windows.removeView(it) }
        orb = null
        orbAt = null
    }

    private fun place(at: WindowManager.LayoutParams, atLeft: Boolean) {
        val m = resources.displayMetrics
        at.x = if (atLeft) dp(4) else m.widthPixels - orbSize - dp(4)
        at.y = at.y.coerceIn(dp(40), (m.heightPixels - orbSize - dp(40)).coerceAtLeast(dp(40)))
    }

    private fun settle(at: WindowManager.LayoutParams, atLeft: Boolean) {
        place(at, atLeft)
        orb?.let { windows.updateViewLayout(it, at) }
        FloatingCoach.prefs(this).edit()
            .putBoolean("left", atLeft)
            .putFloat("height", at.y.toFloat() / resources.displayMetrics.heightPixels)
            .apply()
    }

    /** Drag it anywhere; it rests at the nearer edge. Dropped on the ✕ it goes away. */
    @SuppressLint("ClickableViewAccessibility") // a tap still goes through performClick
    private fun drag(view: View, at: WindowManager.LayoutParams) {
        val slop = ViewConfiguration.get(this).scaledTouchSlop
        var fromX = 0f
        var fromY = 0f
        var startX = 0
        var startY = 0
        var moving = false
        view.setOnTouchListener { v, e ->
            when (e.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    fromX = e.rawX
                    fromY = e.rawY
                    startX = at.x
                    startY = at.y
                    moving = false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = e.rawX - fromX
                    val dy = e.rawY - fromY
                    if (!moving && (abs(dx) > slop || abs(dy) > slop)) {
                        moving = true
                        closeQuestion()
                        showTarget()
                    }
                    if (moving) {
                        at.x = startX + dx.roundToInt()
                        at.y = startY + dy.roundToInt()
                        windows.updateViewLayout(v, at)
                        target?.let { t ->
                            val s = if (overTarget(e)) 1.25f else 1f
                            t.scaleX = s
                            t.scaleY = s
                        }
                    }
                }
                MotionEvent.ACTION_UP -> {
                    val drop = moving && overTarget(e)
                    removeTarget()
                    when {
                        !moving -> v.performClick()
                        drop -> hideForGood()
                        else -> settle(at, atLeft = at.x + orbSize / 2 < resources.displayMetrics.widthPixels / 2)
                    }
                }
                MotionEvent.ACTION_CANCEL -> {
                    removeTarget()
                    if (moving) settle(at, atLeft = at.x + orbSize / 2 < resources.displayMetrics.widthPixels / 2)
                }
            }
            true
        }
    }

    private fun showTarget() {
        if (target != null) return
        val view = ImageView(this).apply {
            setImageResource(R.drawable.floating_away)
            contentDescription = FloatingCoach.word(this@FloatingCoachService, "hideLabel")
            val p = dp(14)
            setPadding(p, p, p, p)
        }
        val at = WindowManager.LayoutParams(
            dp(92), dp(92), overlayType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            y = dp(36)
        }
        if (add(view, at)) target = view
    }

    private fun overTarget(e: MotionEvent): Boolean {
        val t = target ?: return false
        val spot = IntArray(2)
        t.getLocationOnScreen(spot)
        return hypot(e.rawX - (spot[0] + t.width / 2f), e.rawY - (spot[1] + t.height / 2f)) < dp(64)
    }

    private fun removeTarget() {
        target?.let { windows.removeView(it) }
        target = null
    }

    // --------------------------------------------------------------- the page

    private fun openCard() {
        if (card != null) return
        closeQuestion()
        val (picture, words) = FloatingCoach.page(this)
        if (picture == null) return openApp()

        val metrics = resources.displayMetrics
        val width = pageWidth
        val page = ImageView(this).apply {
            setImageBitmap(picture)
            adjustViewBounds = true
            contentDescription = words
            isFocusable = true
        }
        val sheets = column().apply {
            addView(page, LinearLayout.LayoutParams(width, LinearLayout.LayoutParams.WRAP_CONTENT))
            // Answered here and not on the drawn page yet.
            for (name in FloatingAsks.notOnPage(context, FloatingCoach.today())) addPicture(name, null)
        }
        val waiting = FloatingAsks.open(this).firstOrNull()
        val paper = object : ScrollView(this) {
            override fun onMeasure(w: Int, h: Int) =
                super.onMeasure(w, View.MeasureSpec.makeMeasureSpec((metrics.heightPixels * if (waiting == null) 0.68f else 0.45f).toInt(), View.MeasureSpec.AT_MOST))
        }.apply {
            isVerticalScrollBarEnabled = false
            addView(sheets, FrameLayout.LayoutParams(width, FrameLayout.LayoutParams.WRAP_CONTENT))
        }
        val buttons = LinearLayout(this).apply {
            gravity = Gravity.CENTER
            addButton(FloatingCoach.openLabel(context), FloatingCoach.word(context, "openLabel")) { closeCard(); openApp() }
            addButton(FloatingCoach.hideLabel(context), FloatingCoach.word(context, "hideLabel")) { closeCard(); hideForGood() }
        }
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            isClickable = true // a tap on the paper itself doesn't close it
            if (waiting != null) {
                val top = column()
                fill(top, waiting, null)
                addView(top, wide())
            }
            addView(paper, LinearLayout.LayoutParams(width, LinearLayout.LayoutParams.WRAP_CONTENT))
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
            addView(buttons, LinearLayout.LayoutParams(width, LinearLayout.LayoutParams.WRAP_CONTENT).apply { topMargin = dp(8) })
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
            setBackgroundColor(Color.argb(110, 30, 24, 12))
            isFocusableInTouchMode = true
            setOnClickListener { closeCard() }
            addView(column, FrameLayout.LayoutParams(FrameLayout.LayoutParams.WRAP_CONTENT, FrameLayout.LayoutParams.WRAP_CONTENT, Gravity.CENTER))
        }
        val at = WindowManager.LayoutParams(
            WindowManager.LayoutParams.MATCH_PARENT, WindowManager.LayoutParams.MATCH_PARENT, overlayType(),
            0, PixelFormat.TRANSLUCENT,
        )
        if (!add(screen, at)) return
        card = screen
        orb?.visibility = View.INVISIBLE
        screen.requestFocus()
        page.sendAccessibilityEvent(AccessibilityEvent.TYPE_VIEW_FOCUSED)
        unfold(column)
    }

    private fun LinearLayout.addButton(picture: Bitmap?, label: String, onTap: () -> Unit) {
        val height = dp(48)
        if (picture == null) {
            if (label.isEmpty()) return
            addView(
                plain(label, dp(14)).apply { setOnClickListener { onTap() } },
                LinearLayout.LayoutParams(LinearLayout.LayoutParams.WRAP_CONTENT, height).apply { setMargins(dp(5), 0, dp(5), 0) },
            )
            return
        }
        addView(
            ImageView(context).apply {
                setImageBitmap(picture)
                contentDescription = label
                setOnClickListener { onTap() }
            },
            LinearLayout.LayoutParams(height * picture.width / picture.height, height).apply { setMargins(dp(5), 0, dp(5), 0) },
        )
    }

    private fun closeCard() {
        val open = card ?: return
        card = null
        orb?.visibility = View.VISIBLE
        lookForQuestion(4 * 60_000)
        // Not from inside its own touch or key event.
        main.post { windows.removeView(open) }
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
