package com.marwanabdulhady.korrasti

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapShader
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.PointF
import android.graphics.RadialGradient
import android.graphics.Shader
import android.os.Build
import android.view.View
import android.view.ViewGroup
import android.view.animation.LinearInterpolator
import android.widget.TextView
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.random.Random

/**
 * A picture of a note as real paper: it comes out of the coach's hand as a ball and opens, and is
 * crumpled back into it. Paper with a verse, a hadith or a holy name on it is never crumpled: it is
 * folded like a letter.
 *
 * [middle] and [hand] are points of the screen.
 */
@SuppressLint("ViewConstructor")
class FloatingPaper(
    context: Context,
    private val picture: Bitmap,
    private val folds: Boolean,
    private val middle: PointF,
    private val hand: PointF,
) : View(context) {
    companion object {
        const val OPENING = 580L
        const val CLOSING = 460L

        private val HOLY = Regex("الله|لله|ربنا|ربك|ربي|يا رب|النبي|الرسول|Allah|Prophet|Lord")

        /** Drawing it needs Android 10; and not when animations are off or the battery is being saved. */
        fun can(context: Context) = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && FloatingActs.mayMove(context)

        /** Whether something written in [view] must not be crumpled. A verse's picture is tagged with [VERSE]. */
        fun isHoly(view: View): Boolean = view.visibility == VISIBLE && (
            view.tag == VERSE ||
                HOLY.containsMatchIn(view.contentDescription ?: "") ||
                (view is TextView && HOLY.containsMatchIn(view.text)) ||
                (view is ViewGroup && (0 until view.childCount).any { isHoly(view.getChildAt(it)) })
            )

        const val VERSE = "verse"

        /** What [view] looks like, once everything in it has come in. */
        fun pictureOf(view: View): Bitmap? {
            if (view.width == 0 || view.height == 0) return null
            val b = Bitmap.createBitmap(view.width, view.height, Bitmap.Config.ARGB_8888)
            view.draw(Canvas(b))
            return b
        }

        private fun smooth(x: Float): Float = x.coerceIn(0f, 1f).let { it * it * (3 - 2 * it) }
    }

    private val dp = resources.displayMetrics.density
    private val wide = picture.width.toFloat()
    private val high = picture.height.toFloat()

    // Where the creases are: a grid pushed about, each square cut in two.
    private val cell = max(27 * dp, sqrt(wide * high / 130))
    private val across = if (folds) 2 else max(5, (wide / cell).roundToInt())
    private val down = if (folds) 3 else max(3, (high / cell).roundToInt())
    private val points = (across + 1) * (down + 1)
    private val px = FloatArray(points)
    private val py = FloatArray(points)
    private val bump = FloatArray(points)
    private val late = FloatArray(points)
    private val ball = Array(3) { FloatArray(points) }

    private val corners = IntArray(across * down * 6)
    private val order = IntArray(corners.size / 3) { it }
    private val depth = FloatArray(order.size)

    private val x = FloatArray(points)
    private val y = FloatArray(points)
    private val z = FloatArray(points)
    private val at = FloatArray(corners.size * 2)
    private val from = FloatArray(corners.size * 2)
    private val shades = IntArray(corners.size)

    private val paint = Paint(Paint.FILTER_BITMAP_FLAG or Paint.ANTI_ALIAS_FLAG).apply {
        shader = BitmapShader(picture, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP)
    }
    private val shadow = Paint().apply {
        shader = RadialGradient(0f, 0f, 1f, intArrayOf(Color.argb(110, 0, 0, 0), Color.argb(80, 0, 0, 0), 0), floatArrayOf(0f, .6f, 1f), Shader.TileMode.CLAMP)
    }

    /** 0 in the hand, 1 open. */
    private var open = 0f
    private var running: ValueAnimator? = null
    private val here = IntArray(2)

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        val dice = Random(picture.width * 31 + picture.height)
        fun some(size: Float) = (dice.nextFloat() * 2 - 1) * size
        for (j in 0..down) for (i in 0..across) {
            val k = j * (across + 1) + i
            px[k] = wide * i / across + if (!folds && i in 1 until across) some(.38f) * wide / across else 0f
            py[k] = high * j / down + if (!folds && j in 1 until down) some(.38f) * high / down else 0f
            bump[k] = some(1f)
            val cx = (px[k] - wide / 2) / (wide / 2)
            val cy = (py[k] - high / 2) / (high / 2)
            late[k] = .6f * hypot(cx, cy) / 1.42f + .4f * dice.nextFloat()
            val bx = cx * 1.1f + some(.9f)
            val by = cy * 1.1f + some(.9f)
            val bz = -.9f + 1.1f * max(abs(cx), abs(cy)) + some(.9f)
            val far = max(.01f, sqrt(bx * bx + by * by + bz * bz)) / (.95f + some(.09f))
            ball[0][k] = bx / far
            ball[1][k] = by / far
            ball[2][k] = bz / far
        }
        var c = 0
        for (j in 0 until down) for (i in 0 until across) {
            val a = j * (across + 1) + i
            val b = a + 1
            val d = a + across + 1
            val e = d + 1
            for (k in if (folds || dice.nextBoolean()) intArrayOf(a, b, e, a, e, d) else intArrayOf(a, b, d, b, e, d)) corners[c++] = k
        }
    }

    fun play(opening: Boolean, wait: Long = 0, then: () -> Unit) {
        open = if (opening) 0f else 1f
        running = ValueAnimator.ofFloat(0f, 1f).apply {
            // A letter takes its time.
            duration = ((if (opening) OPENING else CLOSING) * if (folds) 1.35f else 1f).toLong()
            startDelay = wait
            interpolator = LinearInterpolator()
            addUpdateListener {
                val t = it.animatedValue as Float
                open = if (opening) 1 - (1 - t).pow(1.5f) else 1 - t.pow(1.35f)
                invalidate()
            }
            addListener(object : AnimatorListenerAdapter() {
                private var stopped = false
                override fun onAnimationCancel(animation: Animator) {
                    stopped = true
                }

                override fun onAnimationEnd(animation: Animator) {
                    if (!stopped) then()
                }
            })
            start()
        }
    }

    override fun onDetachedFromWindow() {
        running?.cancel()
        super.onDetachedFromWindow()
    }

    private fun crumple() {
        val round = 16 * dp
        val waves = sin(PI.toFloat() * open).coerceAtLeast(0f)
        val rough = waves.pow(.8f) * 14 * dp + if (open > .5f) (1 - smooth((open - .8f) / .2f)) * 4.5f * dp else 0f
        val drawnIn = 1 - .1f * waves
        for (k in 0 until points) {
            val flat = smooth(open * 1.45f - .45f * late[k])
            x[k] = (px[k] - wide / 2) * drawnIn * flat + ball[0][k] * round * (1 - flat)
            y[k] = (py[k] - high / 2) * drawnIn * flat + ball[1][k] * round * (1 - flat)
            z[k] = bump[k] * rough * flat + ball[2][k] * round * (1 - flat)
        }
    }

    private fun fold() {
        // The top flap opens first, then the bottom one.
        val u = (open - .3f) / .7f
        val top = PI.toFloat() * .985f * (1 - smooth((u - .15f) / .5f))
        val bottom = PI.toFloat() * .985f * (1 - smooth((u - .45f) / .55f))
        val part = high / 3
        val size = .16f + .84f * smooth(open / .4f)
        for (k in 0 until points) {
            x[k] = (px[k] - wide / 2) * size
            when (k / (across + 1)) {
                0 -> {
                    y[k] = (-part / 2 - part * cos(top)) * size
                    z[k] = (part * sin(top) + if (top > .1f) dp else 0f) * size
                }
                3 -> {
                    y[k] = (part / 2 + part * cos(bottom)) * size
                    z[k] = (part * sin(bottom) + if (bottom > .1f) 2 * dp else 0f) * size
                }
                else -> {
                    y[k] = (if (k / (across + 1) == 1) -part / 2 else part / 2) * size
                    z[k] = 0f
                }
            }
        }
    }

    override fun onDraw(canvas: Canvas) {
        if (folds) fold() else crumple()
        getLocationOnScreen(here)
        val gone = smooth(if (folds) open / .4f else open * 1.35f)
        val cx = hand.x + (middle.x - hand.x) * gone - here[0]
        val cy = hand.y + (middle.y - hand.y) * gone - here[1] - 28 * dp * sin(PI.toFloat() * gone)

        // The furthest pieces first. The order hardly changes from one frame to the next.
        for (t in order.indices) depth[t] = z[corners[t * 3]] + z[corners[t * 3 + 1]] + z[corners[t * 3 + 2]]
        for (i in 1 until order.size) {
            val t = order[i]
            var j = i - 1
            while (j >= 0 && depth[order[j]] > depth[t]) {
                order[j + 1] = order[j]
                j--
            }
            order[j + 1] = t
        }

        var left = 0f
        var right = 0f
        var above = 0f
        var under = 0f
        val eye = 750 * dp
        for ((i, t) in order.withIndex()) {
            val a = corners[t * 3]
            val b = corners[t * 3 + 1]
            val c = corners[t * 3 + 2]
            val ux = x[b] - x[a]
            val uy = y[b] - y[a]
            val uz = z[b] - z[a]
            val vx = x[c] - x[a]
            val vy = y[c] - y[a]
            val vz = z[c] - z[a]
            var nx = uy * vz - uz * vy
            var ny = uz * vx - ux * vz
            var nz = ux * vy - uy * vx
            val front = nz > 0
            val long = max(.001f, sqrt(nx * nx + ny * ny + nz * nz)) * if (front) 1 else -1
            nx /= long
            ny /= long
            nz /= long
            // Light from the top left. Open paper is as bright as the note itself.
            val dark = (.62f * (.66f - (-.45f * nx - .6f * ny + .66f * nz) / .996f)).coerceIn(0f, .3f) + if (front) 0f else .05f
            val shade = Color.rgb(
                (255 * (1 - dark * .86f)).toInt(),
                (255 * (1 - dark * 1.06f)).toInt(),
                (255 * (1 - dark * 1.35f)).toInt(),
            )
            for (n in 0..2) {
                val k = corners[t * 3 + n]
                val o = i * 3 + n
                val near = eye / (eye - z[k])
                val sx = x[k] * near
                val sy = y[k] * near
                at[o * 2] = cx + sx
                at[o * 2 + 1] = cy + sy
                left = minOf(left, sx)
                right = maxOf(right, sx)
                above = minOf(above, sy)
                under = maxOf(under, sy)
                // The back of the paper has nothing on it: a spot over the first line, clear of the tape.
                from[o * 2] = if (front) px[k] else wide / 2
                from[o * 2 + 1] = if (front) py[k] else 24 * dp
                shades[o] = shade
            }
        }

        canvas.save()
        canvas.translate(cx + (left + right) / 2, cy + (above + under) / 2 + 5 * dp)
        canvas.scale((right - left) * .56f, (under - above) * .6f)
        canvas.drawCircle(0f, 0f, 1f, shadow)
        canvas.restore()
        canvas.drawVertices(Canvas.VertexMode.TRIANGLES, at.size, at, 0, from, 0, shades, 0, null, 0, 0, paint)
    }
}
