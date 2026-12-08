package dev.caleb.daemon.parts.region

import android.content.Context
import android.content.Intent
import dev.caleb.daemon.bridge.RegionMessage
import dev.caleb.daemon.core.SystemBroadcasts
import java.util.TimeZone

internal class RegionObserver(
    context: Context,
    private val onChange: () -> Unit,
) {
    private val broadcasts = SystemBroadcasts(
        context,
        listOf(Intent.ACTION_TIMEZONE_CHANGED),
        ::received,
    )

    private var trackedTimeZoneId: String? = null

    fun current(): RegionMessage = RegionMessage(timeZoneId = trackedTimeZoneId ?: defaultTimeZoneId())

    fun start() = broadcasts.start()

    fun stop() {
        broadcasts.stop()
        trackedTimeZoneId = null
    }

    private fun received(intent: Intent) {
        trackedTimeZoneId = intent.getStringExtra(EXTRA_TIME_ZONE)?.takeUnless { it.isBlank() }
        onChange()
    }

    private companion object {
        const val EXTRA_TIME_ZONE = "time-zone"
    }
}

private fun defaultTimeZoneId(): String = try {
    TimeZone.getDefault().id.orEmpty()
} catch (error: RuntimeException) {
    ""
}
