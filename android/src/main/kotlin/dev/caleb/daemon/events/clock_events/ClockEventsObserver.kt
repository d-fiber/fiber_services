package dev.caleb.daemon.events.clock_events

import android.content.Context
import android.content.Intent
import dev.caleb.daemon.core.SystemBroadcasts

internal class ClockEventsObserver(
    context: Context,
    private val onChange: () -> Unit,
) {
    private val broadcasts = SystemBroadcasts(
        context,
        listOf(Intent.ACTION_TIME_CHANGED, Intent.ACTION_TIMEZONE_CHANGED),
    ) { onChange() }

    fun start() = broadcasts.start()

    fun stop() = broadcasts.stop()
}
