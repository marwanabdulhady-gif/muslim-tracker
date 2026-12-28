package com.marwanabdulhady.korrasti

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.Settings
import android.view.View
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

/** The pictures the coach's acts are made of: one for each act, with all its frames. Drawn by floating_acts.dart. */
object FloatingActs {
    const val COLUMNS = 6
    const val FRAMES = 30

    // They are big, so only the last few are kept.
    private val kept = object : LinkedHashMap<String, Bitmap>(4, 0.75f, true) {
        override fun removeEldestEntry(eldest: MutableMap.MutableEntry<String, Bitmap>?) = size > 3
    }
    private val main = Handler(Looper.getMainLooper())
    private val reader = ThreadPoolExecutor(1, 1, 5, TimeUnit.SECONDS, LinkedBlockingQueue()).apply { allowCoreThreadTimeOut(true) }

    fun get(context: Context, act: String, then: (Bitmap?) -> Unit) {
        kept[act]?.let { return then(it) }
        reader.execute {
            val sheet = FloatingCoach.picture(context, "act_$act")
            main.post {
                if (sheet != null) kept[act] = sheet
                then(sheet)
            }
        }
    }

    fun forget() = kept.clear()

    /** How long a frame stays. */
    fun hold(act: String): Long = when (act) {
        "calm", "read", "sleepy", "dua", "pray", "tasbih", "rest", "write", "mat" -> 200
        "rug", "wudu" -> 130
        "held" -> 60
        else -> 85
    }

    /** How slow the user set animations to be: 1 as made, 0 for none. */
    fun slow(context: Context) = Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f)

    /** Not when the user turned animations off, or the phone is saving its battery. */
    fun mayMove(context: Context): Boolean =
        slow(context) > 0 && !(context.getSystemService(Context.POWER_SERVICE) as PowerManager).isPowerSaveMode
}

/** The coach: stands still, and turns the frames of one act like a flip book when it has something to do. */
class Actor(context: Context) : View(context) {
    private val paint = Paint(Paint.FILTER_BITMAP_FLAG)
    private val from = Rect()
    private val to = Rect()
    private var still: Bitmap? = FloatingCoach.orb(context)
    private var sheet: Bitmap? = null
    private var act: String? = null
    private var frame = 0
    private var rounds = 1
    private var then: (() -> Unit)? = null
    private val turn = Runnable { next() }

    /** Does [act] this many times, then [then], or stands still. */
    fun play(act: String, times: Int = 1, then: (() -> Unit)? = null) {
        removeCallbacks(turn)
        this.act = act
        if (!FloatingActs.mayMove(context)) {
            rest()
            // Saving the battery, it still stirs a little; with animations off, not at all.
            if (FloatingActs.slow(context) > 0) nudge(act)
            if (then != null) postDelayed({ then() }, 600)
            return
        }
        FloatingActs.get(context, act) { drawn ->
            if (this.act != act) return@get // something else came up
            if (drawn == null) {
                // Its frames are still being drawn by the app: it moves as it can meanwhile.
                rest()
                nudge(act)
                if (then != null) postDelayed({ then() }, 700)
                return@get
            }
            sheet = drawn
            frame = 0
            rounds = times
            this.then = then
            invalidate()
            removeCallbacks(turn)
            postDelayed(turn, hold(act))
        }
    }

    private fun hold(act: String) = (FloatingActs.hold(act) * FloatingActs.slow(context)).toLong()

    /** A hop, a sway or a breath of the standing picture, for when the act's frames aren't there. */
    private fun nudge(act: String) {
        if (act == "calm" || act == "sleepy" || act == "rest") {
            animate().scaleY(1.04f).scaleX(0.98f).setDuration(420).setInterpolator(android.view.animation.AccelerateDecelerateInterpolator()).withEndAction { animate().scaleY(1f).scaleX(1f).setDuration(420).start() }.start()
            return
        }
        val up = -resources.displayMetrics.density * if (act == "jump" || act == "cheer" || act == "hurry") 16 else 8
        animate().translationY(up).setDuration(180).setInterpolator(android.view.animation.DecelerateInterpolator())
            .withEndAction {
                animate().translationY(0f).setDuration(260).setInterpolator(android.view.animation.BounceInterpolator()).start()
            }.start()
    }

    private fun next() {
        val now = act ?: return
        frame++
        if (frame == FloatingActs.FRAMES) {
            rounds--
            if (rounds == 0) {
                val after = then
                rest()
                after?.invoke()
                return
            }
            frame = 0
        }
        invalidate()
        postDelayed(turn, hold(now))
    }

    fun rest() {
        removeCallbacks(turn)
        act = null
        then = null
        sheet = null
        invalidate()
    }

    /** The app drew the coach again. */
    fun redraw() {
        still = FloatingCoach.orb(context)
        invalidate()
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        rest()
    }

    override fun onDraw(canvas: Canvas) {
        to.set(0, 0, width, height)
        val s = sheet
        if (s == null) {
            still?.let { canvas.drawBitmap(it, null, to, paint) }
            return
        }
        val w = s.width / FloatingActs.COLUMNS
        val h = s.height / (FloatingActs.FRAMES / FloatingActs.COLUMNS)
        val x = frame % FloatingActs.COLUMNS * w
        val y = frame / FloatingActs.COLUMNS * h
        from.set(x, y, x + w, y + h)
        canvas.drawBitmap(s, from, to, paint)
    }
}
