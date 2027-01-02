package com.marwanabdulhady.korrasti

import android.animation.ObjectAnimator
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PathMeasure
import android.graphics.PointF
import android.graphics.RadialGradient
import android.graphics.Shader
import android.os.Build
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.KeyEvent
import android.view.View
import android.view.animation.AccelerateInterpolator
import android.view.animation.DecelerateInterpolator
import android.view.animation.OvershootInterpolator
import android.widget.FrameLayout
import android.widget.ImageView
import android.window.OnBackInvokedDispatcher
import kotlin.math.hypot
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * The coach held down: a string of four lanterns hangs around it, one for each door of «خفّف عنك»,
 * and a slip to be left in quiet. A tap anywhere else takes it all down again.
 *
 * It covers the screen only while it is open. The pictures come from floating_arc.dart.
 *
 * @param onLeft whether the coach stands at the left edge; [from] is its middle on the screen
 */
@SuppressLint("ViewConstructor")
class FloatingArc(
    context: Context,
    private val onLeft: Boolean,
    private val from: PointF,
    private val pick: (String) -> Unit,
    private val quiet: () -> Unit,
    private val away: () -> Unit,
) : FrameLayout(context) {
    companion object {
        /** In the app's own order. */
        val DOORS = listOf("whispers", "anger", "slip", "worry")

        /** Where each lantern hangs from, seen from the coach's middle: how far into the screen, how far down. */
        private val HOOKS = listOf(58 to -172, 116 to -86, 116 to 6, 58 to 94)
        private const val LANTERN = 60
        private const val OPEN = 900L
        private const val CLOSE = 260L

        /** Whether the app has drawn what it takes. */
        fun ready(context: Context) = DOORS.all { FloatingCoach.has(context, "lantern_$it") && FloatingCoach.has(context, "door_$it") }
    }

    private class Lantern(val box: FrameLayout, val lit: ImageView, val name: View, val hook: PointF, var light: Float = 0f)

    private val density = resources.displayMetrics.density
    private fun dp(v: Int) = v * density
    private val inward = if (onLeft) 1 else -1
    private val lanterns = mutableListOf<Lantern>()
    private val string = Line(context)
    private val coach = Actor(context).apply { mirrored = { !onLeft } }
    private var hush: View? = null
    private var out = 0f // how far the string is out, 0 to 1
    private var moving: ValueAnimator? = null
    private var leaving = false
    private var middle = PointF()

    init {
        isFocusableInTouchMode = true
        clipChildren = false
        setOnClickListener { close() }
        addView(string, LayoutParams(LayoutParams.MATCH_PARENT, LayoutParams.MATCH_PARENT))
    }

    override fun onSizeChanged(w: Int, h: Int, oldW: Int, oldH: Int) {
        super.onSizeChanged(w, h, oldW, oldH)
        if (oldW == 0 && w > 0) post { build() }
    }

    @SuppressLint("RtlHardcoded") // where things hang has nothing to do with the language
    private fun put(view: View, x: Float, y: Float, w: Int, h: Int) =
        addView(view, LayoutParams(w, h, Gravity.LEFT or Gravity.TOP).apply { leftMargin = (x - w / 2f).roundToInt(); topMargin = y.roundToInt() })

    private fun picture(name: String, high: Int): Pair<ImageView, Int>? {
        val drawn = FloatingCoach.picture(context, name) ?: return null
        return ImageView(context).apply { setImageBitmap(drawn) } to high * drawn.width / drawn.height
    }

    private fun build() {
        if (leaving || lanterns.isNotEmpty()) return
        val spot = IntArray(2).also(::getLocationOnScreen)
        // It makes room for the whole string, when it stands near the top or the bottom.
        val x = if (onLeft) dp(39) else width - dp(39)
        val y = (from.y - spot[1]).coerceIn(dp(228), (height - dp(214)).coerceAtLeast(dp(228)))
        middle = PointF(x, y)
        for ((i, door) in DOORS.withIndex()) {
            val hook = PointF(x + inward * dp(HOOKS[i].first), y + dp(HOOKS[i].second))
            val words = FloatingCoach.word(context, "door_$door")
            val side = dp(LANTERN).roundToInt()
            val lit = ImageView(context).apply { setImageBitmap(FloatingCoach.picture(context, "lantern_$door")); alpha = 0f }
            val box = FrameLayout(context).apply {
                FloatingCoach.picture(context, "lantern_${door}_dark")?.let { dark -> addView(ImageView(context).apply { setImageBitmap(dark) }, side, side) }
                addView(lit, side, side)
                pivotX = side / 2f
                pivotY = dp(4)
                scaleX = 0f
                scaleY = 0f
                contentDescription = words
                setOnClickListener { choose(it, door) }
            }
            put(box, hook.x, hook.y - dp(3), side, side)
            val (name, wide) = picture("door_$door", dp(30).roundToInt()) ?: continue
            name.alpha = 0f
            name.importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO // the lantern says it
            name.setOnClickListener { choose(box, door) }
            put(name, hook.x.coerceIn(wide / 2f + dp(6), width - wide / 2f - dp(6)), hook.y + dp(LANTERN - 7), wide, dp(30).roundToInt())
            lanterns += Lantern(box, lit, name, hook)
        }
        picture("arc_quiet", dp(30).roundToInt())?.let { (slip, wide) ->
            slip.alpha = 0f
            slip.contentDescription = FloatingCoach.word(context, "arc_quiet")
            slip.setOnClickListener {
                it.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                close(quiet)
            }
            put(slip, if (onLeft) wide / 2f + dp(6) else width - wide / 2f - dp(6), y + dp(52), wide, dp(30).roundToInt())
            hush = slip
        }
        put(coach, x, y - dp(47), dp(62).roundToInt(), dp(94).roundToInt())
        // From where it stood at the edge.
        coach.translationX = from.x - spot[0] - x
        coach.translationY = from.y - spot[1] - y
        coach.animate().translationX(0f).translationY(0f).setDuration(260).setInterpolator(DecelerateInterpolator()).start()
        coach.play("show", 1000)
        string.hang()
        turn(1f, OPEN)
    }

    private fun turn(to: Float, ms: Long, then: () -> Unit = {}) {
        moving?.cancel()
        var over = false
        moving = ValueAnimator.ofFloat(out, to).apply {
            duration = ms
            interpolator = if (to > 0) DecelerateInterpolator(1.4f) else AccelerateInterpolator()
            addUpdateListener {
                show(it.animatedValue as Float)
                if (it.animatedFraction == 1f && !over) {
                    over = true
                    then()
                }
            }
            start()
        }
    }

    /** The string comes out from the edge, and each lantern is hung, lit and named as it gets there. */
    private fun show(now: Float) {
        out = now
        for ((i, l) in lanterns.withIndex()) {
            val since = now * 1.35f - (i + 1) * 0.2f
            val size = (since * 4).coerceIn(0f, 1f)
            if (l.box.scaleX == 0f && size > 0 && !leaving) sway(l.box, if (i % 2 == 0) 9f else -9f)
            l.box.scaleX = size
            l.box.scaleY = size
            l.light = ((since - 0.15f) * 4).coerceIn(0f, 1f)
            l.lit.alpha = l.light
            l.name.alpha = ((since - 0.2f) * 4).coerceIn(0f, 1f)
        }
        hush?.alpha = ((now - 0.8f) * 5).coerceIn(0f, 1f)
        string.invalidate()
    }

    private fun sway(box: View, by: Float) =
        ObjectAnimator.ofFloat(box, View.ROTATION, by, 0f).setDuration(1100).apply { interpolator = OvershootInterpolator(3.4f) }.start()

    private fun choose(box: View, door: String) {
        if (leaving || out < 0.6f) return
        box.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
        sway(box, 8f)
        close { pick(door) }
    }

    /** Takes it down, then [then]. Once only. */
    fun close(then: () -> Unit = {}) {
        if (leaving) return
        leaving = true
        coach.animate().translationX(from.x - middle.x).translationY(from.y - middle.y).setDuration(CLOSE).setInterpolator(AccelerateInterpolator()).start()
        if (lanterns.isEmpty()) {
            away()
            then()
            return
        }
        turn(0f, CLOSE) {
            post {
                away()
                then()
            }
        }
    }

    override fun dispatchKeyEvent(event: KeyEvent): Boolean {
        if (event.keyCode != KeyEvent.KEYCODE_BACK) return super.dispatchKeyEvent(event)
        if (event.action == KeyEvent.ACTION_UP) close()
        return true
    }

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            findOnBackInvokedDispatcher()?.registerOnBackInvokedCallback(OnBackInvokedDispatcher.PRIORITY_DEFAULT) { close() }
        }
    }

    override fun onDetachedFromWindow() {
        super.onDetachedFromWindow()
        moving?.cancel()
    }

    /** The shade over the app behind, the string itself, and the light around each lantern. */
    private inner class Line(context: Context) : View(context) {
        private val whole = Path()
        private val part = Path()
        private val measure = PathMeasure()
        private val pen = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE; strokeCap = Paint.Cap.ROUND; strokeJoin = Paint.Join.ROUND }
        private val light = Paint(Paint.ANTI_ALIAS_FLAG)
        private var glow: RadialGradient? = null
        private val night = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY).let { it < 6 || it >= 18 }

        fun hang() {
            val edge = if (onLeft) 0f else width.toFloat()
            val points = listOf(PointF(edge - inward * dp(6), middle.y - dp(190))) + lanterns.map { it.hook } + PointF(edge - inward * dp(6), middle.y + dp(122))
            val smooth = Path().apply { moveTo(points[0].x, points[0].y) }
            for (i in 1 until points.size) {
                val (a, b) = points[i - 1] to points[i]
                val bulge = dp(if (i == 1 || i == points.size - 1) 2 else 11)
                smooth.quadTo((a.x + b.x) / 2 + inward * bulge, (a.y + b.y) / 2 + dp(8), b.x, b.y)
            }
            // By hand, so not quite even.
            measure.setPath(smooth, false)
            val at = FloatArray(2)
            val way = FloatArray(2)
            val steps = (measure.length / dp(4)).roundToInt().coerceAtLeast(2)
            whole.reset()
            for (i in 0..steps) {
                measure.getPosTan(measure.length * i / steps, at, way)
                val off = (sin(i * 0.9) + 0.6 * sin(i * 2.1 + 1)).toFloat() * dp(1) * 0.28f / hypot(way[0], way[1]).coerceAtLeast(0.01f)
                if (i == 0) whole.moveTo(at[0], at[1]) else whole.lineTo(at[0] - way[1] * off, at[1] + way[0] * off)
            }
            measure.setPath(whole, false)
            glow = RadialGradient(0f, 0f, dp(58), intArrayOf(Color.argb(118, 255, 210, 122), Color.argb(51, 255, 210, 122), Color.argb(0, 255, 210, 122)), floatArrayOf(0f, 0.45f, 1f), Shader.TileMode.CLAMP)
        }

        override fun onDraw(canvas: Canvas) {
            canvas.drawColor(Color.argb((out * if (night) 76 else 69).roundToInt(), 26, 30, 48))
            light.shader = glow ?: return
            for (l in lanterns) if (l.light > 0) {
                canvas.save()
                canvas.translate(l.hook.x, l.hook.y + dp(33))
                light.alpha = (255 * l.light).roundToInt()
                canvas.drawCircle(0f, 0f, dp(58), light)
                canvas.restore()
            }
            if (out <= 0) return
            part.reset()
            measure.getSegment(0f, measure.length * out, part, true)
            for ((color, wide) in listOf(Color.rgb(140, 130, 114) to 6f, Color.rgb(255, 253, 246) to 5f, Color.rgb(138, 90, 52) to 2f, Color.rgb(192, 138, 85) to 0.7f)) {
                pen.color = color
                pen.strokeWidth = wide * density
                canvas.drawPath(part, pen)
            }
        }
    }
}
