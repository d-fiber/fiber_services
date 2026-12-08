package dev.caleb.daemon.parts.storage

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import dev.caleb.daemon.bridge.StorageMessage
import dev.caleb.daemon.core.AppVisibility
import dev.caleb.daemon.core.BackgroundWork
import dev.caleb.daemon.core.roundedDownBytes

internal class StorageObserver(
    private val context: Context,
    private val onChange: () -> Unit,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val visibility = AppVisibility(context, ::visibilityChanged)
    private var isRunning = false
    private var trackedValue: StorageMessage? = null
    private val tick = object : Runnable {
        override fun run() {
            if (!isRunning) return
            refresh()
            mainHandler.postDelayed(this, INTERVAL_MS)
        }
    }

    fun current(): StorageMessage? = trackedValue ?: storageMessageOf(context)

    fun start() {
        if (isRunning) return
        isRunning = true
        trackedValue = storageMessageOf(context)
        visibility.start()
        if (visibility.isVisible) mainHandler.postDelayed(tick, INTERVAL_MS)
    }

    fun stop() {
        if (!isRunning) return
        isRunning = false
        trackedValue = null
        visibility.stop()
        mainHandler.removeCallbacks(tick)
    }

    private fun visibilityChanged(isVisible: Boolean) {
        if (!isRunning) return
        mainHandler.removeCallbacks(tick)
        if (isVisible) tick.run()
    }

    private fun refresh() {
        BackgroundWork.run(
            work = { storageMessageOf(context) },
            onResult = { value ->
                if (isRunning && value != null) {
                    trackedValue = value
                    onChange()
                }
            },
        )
    }

    private companion object {
        const val INTERVAL_MS = 60_000L
    }
}

private fun storageMessageOf(context: Context): StorageMessage? = try {
    val stats = StatFs(context.filesDir.path)
    StorageMessage(totalBytes = stats.totalBytes, freeBytes = roundedDownBytes(stats.availableBytes))
} catch (error: RuntimeException) {
    null
}
