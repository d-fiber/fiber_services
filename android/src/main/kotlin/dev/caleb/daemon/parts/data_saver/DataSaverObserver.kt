package dev.caleb.daemon.parts.data_saver

import android.content.Context
import android.net.ConnectivityManager
import dev.caleb.daemon.core.SystemBroadcasts

internal class DataSaverObserver(
    context: Context,
    private val onChange: () -> Unit,
) {
    private val connectivity =
        context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
    private val broadcasts = SystemBroadcasts(
        context,
        listOf(ConnectivityManager.ACTION_RESTRICT_BACKGROUND_CHANGED),
    ) { onChange() }

    fun current(): Boolean? {
        val manager = connectivity ?: return null
        return try {
            dataSaverOf(manager.restrictBackgroundStatus)
        } catch (error: RuntimeException) {
            null
        }
    }

    fun start() = broadcasts.start()

    fun stop() = broadcasts.stop()
}

internal fun dataSaverOf(status: Int): Boolean? = when (status) {
    ConnectivityManager.RESTRICT_BACKGROUND_STATUS_DISABLED -> false
    ConnectivityManager.RESTRICT_BACKGROUND_STATUS_ENABLED,
    ConnectivityManager.RESTRICT_BACKGROUND_STATUS_WHITELISTED -> true
    else -> null
}
