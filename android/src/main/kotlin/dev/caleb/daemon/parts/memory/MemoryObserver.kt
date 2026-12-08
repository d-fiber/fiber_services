package dev.caleb.daemon.parts.memory

import android.app.ActivityManager
import android.content.ComponentCallbacks2
import android.content.Context
import android.content.res.Configuration
import android.os.Handler
import android.os.Looper
import dev.caleb.daemon.bridge.MemoryMessage
import dev.caleb.daemon.bridge.MemoryPressureMessage
import dev.caleb.daemon.core.AppVisibility
import dev.caleb.daemon.core.roundedDownBytes

internal class MemoryObserver(
    private val context: Context,
    private val onChange: () -> Unit,
) {
    private val activity = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private val visibility = AppVisibility(context, ::visibilityChanged)
    private var callbacks: ComponentCallbacks2? = null
    private var totalBytes: Long? = null
    private var signaledPressure = MemoryPressureMessage.NORMAL
    private val calmDown = Runnable {
        if (callbacks == null) return@Runnable
        signaledPressure = MemoryPressureMessage.NORMAL
        onChange()
    }
    private val tick = object : Runnable {
        override fun run() {
            if (callbacks == null) return
            onChange()
            mainHandler.postDelayed(this, REFRESH_MS)
        }
    }

    fun current(): MemoryMessage? {
        val manager = activity ?: return null
        return try {
            val info = ActivityManager.MemoryInfo()
            manager.getMemoryInfo(info)
            val total = totalBytes ?: info.totalMem.also { totalBytes = it }
            MemoryMessage(
                totalBytes = total,
                availableBytes = availableBytesOf(info.availMem, info.threshold),
                pressure = pressureOf(signaledPressure, info.lowMemory),
            )
        } catch (error: RuntimeException) {
            null
        }
    }

    fun start() {
        if (callbacks != null) return
        val created = object : ComponentCallbacks2 {
            override fun onTrimMemory(level: Int) {
                if (callbacks !== this) return
                signaled(trimPressureOf(level) ?: return)
            }

            override fun onLowMemory() {
                if (callbacks === this) signaled(MemoryPressureMessage.CRITICAL)
            }

            override fun onConfigurationChanged(newConfig: Configuration) = Unit
        }
        callbacks = created
        signaledPressure = MemoryPressureMessage.NORMAL
        context.registerComponentCallbacks(created)
        visibility.start()
        if (visibility.isVisible) mainHandler.postDelayed(tick, REFRESH_MS)
    }

    fun stop() {
        val registered = callbacks ?: return
        callbacks = null
        signaledPressure = MemoryPressureMessage.NORMAL
        mainHandler.removeCallbacks(calmDown)
        mainHandler.removeCallbacks(tick)
        visibility.stop()
        context.unregisterComponentCallbacks(registered)
    }

    private fun visibilityChanged(isVisible: Boolean) {
        if (callbacks == null) return
        mainHandler.removeCallbacks(tick)
        if (isVisible) tick.run()
    }

    private fun signaled(pressure: MemoryPressureMessage) {
        signaledPressure = pressure
        mainHandler.removeCallbacks(calmDown)
        mainHandler.postDelayed(calmDown, CALM_DOWN_MS)
        onChange()
    }

    private companion object {
        const val CALM_DOWN_MS = 30_000L
        const val REFRESH_MS = 30_000L
    }
}

@Suppress("DEPRECATION")
internal fun trimPressureOf(level: Int): MemoryPressureMessage? = when (level) {
    ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW -> MemoryPressureMessage.WARNING
    ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL,
    ComponentCallbacks2.TRIM_MEMORY_COMPLETE -> MemoryPressureMessage.CRITICAL
    else -> null
}

internal fun availableBytesOf(availableMemory: Long, lowMemoryThreshold: Long): Long =
    roundedDownBytes(availableMemory - lowMemoryThreshold)

internal fun pressureOf(signaled: MemoryPressureMessage, isLowMemory: Boolean): MemoryPressureMessage =
    if (isLowMemory) MemoryPressureMessage.CRITICAL else signaled
