package dev.caleb.daemon.events.shake

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorManager
import dev.caleb.daemon.core.AppVisibility
import dev.caleb.daemon.core.SensorFeed

internal class ShakeObserver(
    context: Context,
    private val onShake: () -> Unit,
) {
    private val feed = SensorFeed(
        context,
        { it.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) },
        ::measured,
        SensorManager.SENSOR_DELAY_UI,
    )
    private val visibility = AppVisibility(context, ::visibilityChanged)
    private var isRunning = false

    private val detector = ShakeDetector()

    fun start() {
        if (isRunning) return
        isRunning = true
        visibility.start()
        if (visibility.isVisible) startFeed()
    }

    fun stop() {
        if (!isRunning) return
        isRunning = false
        visibility.stop()
        feed.stop()
        detector.reset()
    }

    private fun visibilityChanged(isVisible: Boolean) {
        if (!isRunning) return
        if (isVisible) {
            startFeed()
        } else {
            feed.stop()
            detector.reset()
        }
    }

    private fun startFeed() {
        if (feed.isRunning) return
        detector.reset()
        feed.start()
    }

    private fun measured(values: FloatArray, timestampNanos: Long) {
        if (values.size < 3) return
        val magnitude = accelerationInG(values[0], values[1], values[2])
        if (detector.isShake(timestampNanos / NANOS_PER_MILLI, magnitude)) onShake()
    }

    private companion object {
        const val NANOS_PER_MILLI = 1_000_000L
    }
}
