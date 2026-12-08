package dev.caleb.daemon.parts.thermal

import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.os.SystemClock
import dev.caleb.daemon.bridge.ThermalMessage
import dev.caleb.daemon.bridge.ThermalStateMessage
import dev.caleb.daemon.core.BackgroundWork
import kotlin.math.roundToLong

internal class ThermalObserver(
    private val context: Context,
    private val onChange: () -> Unit,
) {
    private val power = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private var listener: Any? = null
    private var trackedHeadroom: Double? = null
    private var headroomRequestedAt = 0L
    private val headroomTick = object : Runnable {
        override fun run() {
            if (listener == null) return
            refreshHeadroom()
            mainHandler.postDelayed(this, HEADROOM_INTERVAL_MS)
        }
    }

    fun current(): ThermalMessage = ThermalMessage(state = currentState(), headroom = trackedHeadroom)

    fun start() {
        val manager = power ?: return
        if (listener != null || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        val created = object : PowerManager.OnThermalStatusChangedListener {
            override fun onThermalStatusChanged(status: Int) {
                if (listener !== this) return
                statusChanged(status)
                onChange()
            }
        }
        listener = created
        try {
            manager.addThermalStatusListener(context.mainExecutor, created)
        } catch (error: RuntimeException) {
            listener = null
            return
        }
        statusChanged(currentStatus())
    }

    fun stop() {
        val registered = listener ?: return
        listener = null
        trackedHeadroom = null
        headroomRequestedAt = 0L
        mainHandler.removeCallbacks(headroomTick)
        val manager = power ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return
        try {
            manager.removeThermalStatusListener(registered as PowerManager.OnThermalStatusChangedListener)
        } catch (error: IllegalArgumentException) {
        }
    }

    private fun currentState(): ThermalStateMessage {
        if (power == null || Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return ThermalStateMessage.UNKNOWN
        return thermalStateOf(currentStatus())
    }

    private fun currentStatus(): Int {
        val manager = power ?: return THERMAL_STATUS_UNAVAILABLE
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return THERMAL_STATUS_UNAVAILABLE
        return try {
            manager.currentThermalStatus
        } catch (error: RuntimeException) {
            THERMAL_STATUS_UNAVAILABLE
        }
    }

    private fun statusChanged(status: Int) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        mainHandler.removeCallbacks(headroomTick)
        refreshHeadroom()
        if (status >= PowerManager.THERMAL_STATUS_LIGHT) {
            mainHandler.postDelayed(headroomTick, HEADROOM_INTERVAL_MS)
        }
    }

    private fun refreshHeadroom() {
        val manager = power ?: return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return
        val now = SystemClock.elapsedRealtime()
        if (headroomRequestedAt != 0L && now - headroomRequestedAt < HEADROOM_MIN_GAP_MS) return
        headroomRequestedAt = now
        val owner = listener
        BackgroundWork.run(
            work = {
                try {
                    manager.getThermalHeadroom(HEADROOM_FORECAST_SECONDS)
                } catch (error: RuntimeException) {
                    Float.NaN
                }
            },
            onResult = { value ->
                if (owner != null && listener === owner) {
                    trackedHeadroom = headroomOf(value)
                    onChange()
                }
            },
        )
    }

    private companion object {
        const val THERMAL_STATUS_UNAVAILABLE = -1
        const val HEADROOM_FORECAST_SECONDS = 10
        const val HEADROOM_MIN_GAP_MS = 10_000L
        const val HEADROOM_INTERVAL_MS = 10_000L
    }
}

internal fun thermalStateOf(status: Int): ThermalStateMessage = when (status) {
    PowerManager.THERMAL_STATUS_NONE -> ThermalStateMessage.NOMINAL
    PowerManager.THERMAL_STATUS_LIGHT,
    PowerManager.THERMAL_STATUS_MODERATE -> ThermalStateMessage.FAIR
    PowerManager.THERMAL_STATUS_SEVERE -> ThermalStateMessage.SERIOUS
    PowerManager.THERMAL_STATUS_CRITICAL,
    PowerManager.THERMAL_STATUS_EMERGENCY,
    PowerManager.THERMAL_STATUS_SHUTDOWN -> ThermalStateMessage.CRITICAL
    else -> ThermalStateMessage.UNKNOWN
}

internal fun headroomOf(value: Float): Double? {
    if (value.isNaN() || value < 0f) return null
    return (value * 100.0).roundToLong() / 100.0
}
