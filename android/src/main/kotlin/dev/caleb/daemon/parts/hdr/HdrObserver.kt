package dev.caleb.daemon.parts.hdr

import android.content.Context
import android.hardware.display.DisplayManager
import android.os.Handler
import android.os.Looper
import android.view.Display

internal class HdrObserver(
    context: Context,
    private val onChange: () -> Unit,
) {
    private val displays = context.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private var displayListener: DisplayManager.DisplayListener? = null
    private val settled = Runnable {
        if (displayListener != null) onChange()
    }

    fun current(): Boolean? {
        val manager = displays ?: return null
        return try {
            val display = manager.getDisplay(Display.DEFAULT_DISPLAY) ?: return null
            isHdrOf(display.hdrCapabilities?.supportedHdrTypes)
        } catch (error: RuntimeException) {
            null
        }
    }

    fun start() {
        val manager = displays ?: return
        if (displayListener != null) return
        val created = object : DisplayManager.DisplayListener {
            override fun onDisplayAdded(displayId: Int) = Unit

            override fun onDisplayRemoved(displayId: Int) = Unit

            override fun onDisplayChanged(displayId: Int) {
                if (displayListener !== this || displayId != Display.DEFAULT_DISPLAY) return
                mainHandler.removeCallbacks(settled)
                mainHandler.postDelayed(settled, SETTLE_MS)
            }
        }
        displayListener = created
        try {
            manager.registerDisplayListener(created, mainHandler)
        } catch (error: RuntimeException) {
            displayListener = null
        }
    }

    fun stop() {
        val registered = displayListener ?: return
        displayListener = null
        mainHandler.removeCallbacks(settled)
        try {
            displays?.unregisterDisplayListener(registered)
        } catch (error: RuntimeException) {
        }
    }

    private companion object {
        const val SETTLE_MS = 500L
    }
}

internal fun isHdrOf(supportedHdrTypes: IntArray?): Boolean = supportedHdrTypes?.isNotEmpty() ?: false
