package com.marwanabdulhady.korrasti

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import kotlin.math.abs
import kotlin.math.sqrt

/**
 * Feels the phone being shaken. It listens only for the few seconds the coach stands out on the screen, and
 * needs no permission.
 */
class FloatingShake(private val context: Context, private val shaken: () -> Unit) : SensorEventListener {
    private val main = Handler(Looper.getMainLooper())
    private val over = Runnable { stop() }
    private var on = false
    private val jolts = ArrayDeque<Long>()

    fun listen(ms: Long) {
        main.removeCallbacks(over)
        main.postDelayed(over, ms)
        if (on) return
        val sensors = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return
        jolts.clear()
        on = sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    fun stop() {
        main.removeCallbacks(over)
        if (!on) return
        on = false
        (context.getSystemService(Context.SENSOR_SERVICE) as SensorManager).unregisterListener(this)
    }

    override fun onSensorChanged(event: SensorEvent) {
        val (x, y, z) = event.values
        felt(sqrt(x * x + y * y + z * z), event.timestamp / 1_000_000)
    }

    /** Four hard jolts within a second or so, not one knock on a table. */
    fun felt(force: Float, at: Long) {
        if (abs(force - SensorManager.GRAVITY_EARTH) < 9f) return
        if (jolts.isNotEmpty() && at - jolts.last() < 90) return
        jolts.addLast(at)
        while (at - jolts.first() > 1300) jolts.removeFirst()
        if (jolts.size < 4) return
        jolts.clear()
        main.post { if (on) shaken() }
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
