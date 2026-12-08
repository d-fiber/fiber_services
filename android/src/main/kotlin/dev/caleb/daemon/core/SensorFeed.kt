package dev.caleb.daemon.core

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper

internal class SensorFeed(
    context: Context,
    private val sensorOf: (SensorManager) -> Sensor?,
    private val onValues: (FloatArray, Long) -> Unit,
    private val samplingPeriod: Int = SensorManager.SENSOR_DELAY_NORMAL,
) {
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private var listener: SensorEventListener? = null

    val sensor: Sensor? by lazy {
        val manager = sensors ?: return@lazy null
        try {
            sensorOf(manager)
        } catch (error: RuntimeException) {
            null
        }
    }

    val isRunning: Boolean
        get() = listener != null

    fun start() {
        val manager = sensors ?: return
        val target = sensor ?: return
        if (listener != null) return
        val created = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                if (listener !== this) return
                onValues(event.values, event.timestamp)
            }

            override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) = Unit
        }
        listener = created
        val isRegistered = try {
            manager.registerListener(created, target, samplingPeriod, mainHandler)
        } catch (error: RuntimeException) {
            false
        }
        if (!isRegistered) listener = null
    }

    fun stop() {
        val registered = listener ?: return
        listener = null
        try {
            sensors?.unregisterListener(registered)
        } catch (error: RuntimeException) {
        }
    }
}
