package dev.caleb.daemon.parts.battery

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import dev.caleb.daemon.bridge.BatteryMessage
import dev.caleb.daemon.bridge.BatteryStateMessage
import kotlin.math.roundToLong

internal class BatteryObserver(
    private val context: Context,
    private val onChange: () -> Unit,
) {
    private val power = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
    private var receiver: BroadcastReceiver? = null

    private var lastBatteryIntent: Intent? = null
    private var trackedPowerSaving: Boolean? = null

    fun current(): BatteryMessage {
        val intent = lastBatteryIntent ?: stickyBatteryIntent()
        return batteryMessageOf(intent, trackedPowerSaving ?: isPowerSaving())
    }

    fun start() {
        if (receiver != null) return
        val created = BatteryReceiver()
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_BATTERY_CHANGED)
            addAction(PowerManager.ACTION_POWER_SAVE_MODE_CHANGED)
        }
        try {
            lastBatteryIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.registerReceiver(created, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                context.registerReceiver(created, filter)
            }
            receiver = created
            trackedPowerSaving = isPowerSaving()
        } catch (error: RuntimeException) {
        }
    }

    fun stop() {
        val registered = receiver ?: return
        receiver = null
        lastBatteryIntent = null
        trackedPowerSaving = null
        try {
            context.unregisterReceiver(registered)
        } catch (error: IllegalArgumentException) {
        }
    }

    private fun stickyBatteryIntent(): Intent? = try {
        context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
    } catch (error: RuntimeException) {
        null
    }

    private fun isPowerSaving(): Boolean = try {
        power?.isPowerSaveMode ?: false
    } catch (error: RuntimeException) {
        false
    }

    private inner class BatteryReceiver : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (receiver !== this) return
            when (intent.action) {
                Intent.ACTION_BATTERY_CHANGED -> lastBatteryIntent = intent
                PowerManager.ACTION_POWER_SAVE_MODE_CHANGED -> trackedPowerSaving = isPowerSaving()
            }
            onChange()
        }
    }
}

internal fun batteryMessageOf(intent: Intent?, isPowerSaving: Boolean): BatteryMessage {
    if (intent == null) {
        return BatteryMessage(null, BatteryStateMessage.UNKNOWN, isPowerSaving)
    }
    val isPresent = intent.getBooleanExtra(BatteryManager.EXTRA_PRESENT, true)
    val status = intent.getIntExtra(BatteryManager.EXTRA_STATUS, BatteryManager.BATTERY_STATUS_UNKNOWN)
    val plugged = intent.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0)
    val level = intent.getIntExtra(BatteryManager.EXTRA_LEVEL, -1)
    val scale = intent.getIntExtra(BatteryManager.EXTRA_SCALE, -1)
    return BatteryMessage(
        level = if (isPresent) batteryPercent(level, scale) else null,
        state = batteryStateOf(isPresent, status, isPluggedIn = plugged != 0),
        isPowerSaving = isPowerSaving,
    )
}

internal fun batteryPercent(level: Int, scale: Int): Long? {
    if (level < 0 || scale <= 0) return null
    return (level * 100.0 / scale).roundToLong().coerceIn(0L, 100L)
}

internal fun batteryStateOf(isPresent: Boolean, status: Int, isPluggedIn: Boolean): BatteryStateMessage = when {
    !isPresent -> BatteryStateMessage.NO_BATTERY
    status == BatteryManager.BATTERY_STATUS_CHARGING -> BatteryStateMessage.CHARGING
    status == BatteryManager.BATTERY_STATUS_FULL -> BatteryStateMessage.FULL
    status == BatteryManager.BATTERY_STATUS_DISCHARGING -> BatteryStateMessage.DISCHARGING
    status == BatteryManager.BATTERY_STATUS_NOT_CHARGING && isPluggedIn -> BatteryStateMessage.NOT_CHARGING
    status == BatteryManager.BATTERY_STATUS_NOT_CHARGING -> BatteryStateMessage.DISCHARGING
    else -> BatteryStateMessage.UNKNOWN
}
