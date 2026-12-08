package dev.caleb.daemon.parts.network

import android.content.Context
import android.net.ConnectivityManager
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkInfo
import android.os.Build
import android.os.Handler
import android.os.Looper
import dev.caleb.daemon.bridge.NetworkKindMessage
import dev.caleb.daemon.bridge.NetworkMessage
import dev.caleb.daemon.bridge.NetworkReachabilityMessage
import dev.caleb.daemon.core.SystemBroadcasts
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.withTimeoutOrNull

internal class NetworkObserver(
    context: Context,
    private val onChange: () -> Unit,
) {
    private val connectivity =
        context.getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private val dataSaverBroadcasts = SystemBroadcasts(
        context,
        listOf(ConnectivityManager.ACTION_RESTRICT_BACKGROUND_CHANGED),
    ) { dataSaverChanged() }
    @Suppress("DEPRECATION")
    private val legacyStateBroadcasts = if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
        SystemBroadcasts(context, listOf(ConnectivityManager.CONNECTIVITY_ACTION)) { legacyStateChanged() }
    } else {
        null
    }
    private var callback: ConnectivityManager.NetworkCallback? = null

    private var trackedNetwork: Network? = null
    private var trackedCapabilities: NetworkCapabilities? = null
    private var isBlocked = false
    private var isLegacySuspended = false
    private var wasValidated = false
    private var isConfirmed = false
    private var isDataSaverOn = false
    private val revalidations = mutableListOf<CompletableDeferred<Unit>>()

    fun current(): NetworkMessage {
        if (callback != null) {
            return networkMessageOf(
                capabilities = trackedCapabilities,
                isBlocked = isBlocked,
                isLegacySuspended = isLegacySuspended,
                wasValidated = wasValidated,
                isConfirmed = isConfirmed,
                isDataSaverOn = isDataSaverOn,
            )
        }
        val active = activeNetwork()
        return networkMessageOf(
            capabilities = active?.let(::capabilitiesOf),
            isBlocked = false,
            isLegacySuspended = readLegacySuspended(active),
            wasValidated = false,
            isConfirmed = false,
            isDataSaverOn = readDataSaver(),
        )
    }

    fun start() {
        val manager = connectivity ?: return
        if (callback != null) return
        val active = activeNetwork()
        trackedNetwork = active
        trackedCapabilities = active?.let(::capabilitiesOf)
        isBlocked = false
        isLegacySuspended = readLegacySuspended(active)
        isConfirmed = false
        wasValidated = trackedCapabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) ?: false
        isDataSaverOn = readDataSaver()
        val created = DefaultNetworkCallback(manager)
        callback = created
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                manager.registerDefaultNetworkCallback(created, mainHandler)
            } else {
                manager.registerDefaultNetworkCallback(created)
            }
        } catch (error: RuntimeException) {
            callback = null
            forgetTracking()
            return
        }
        dataSaverBroadcasts.start()
        legacyStateBroadcasts?.start()
    }

    fun stop() {
        dataSaverBroadcasts.stop()
        legacyStateBroadcasts?.stop()
        val registered = callback
        callback = null
        forgetTracking()
        finishRevalidations()
        if (registered == null) return
        try {
            connectivity?.unregisterNetworkCallback(registered)
        } catch (error: IllegalArgumentException) {
        }
    }

    suspend fun revalidate() {
        val network = trackedNetwork ?: activeNetwork() ?: return
        report(network, false)
        if (callback == null) return
        if (isConfirmed) {
            isConfirmed = false
            onChange()
        }
        val waiter = CompletableDeferred<Unit>()
        revalidations.add(waiter)
        try {
            withTimeoutOrNull(REVALIDATION_TIMEOUT_MS) { waiter.await() }
        } finally {
            revalidations.remove(waiter)
        }
    }

    fun confirm() {
        val network = trackedNetwork ?: activeNetwork() ?: return
        report(network, true)
        if (callback == null || isConfirmed) return
        isConfirmed = true
        onChange()
    }

    private fun forgetTracking() {
        trackedNetwork = null
        trackedCapabilities = null
        isBlocked = false
        isLegacySuspended = false
        wasValidated = false
        isConfirmed = false
        isDataSaverOn = false
    }

    private fun finishRevalidations() {
        if (revalidations.isEmpty()) return
        val waiting = revalidations.toList()
        revalidations.clear()
        waiting.forEach { it.complete(Unit) }
    }

    private fun activeNetwork(): Network? = try {
        connectivity?.activeNetwork
    } catch (error: SecurityException) {
        null
    }

    private fun capabilitiesOf(network: Network): NetworkCapabilities? = try {
        connectivity?.getNetworkCapabilities(network)
    } catch (error: SecurityException) {
        null
    }

    private fun readDataSaver(): Boolean {
        val manager = connectivity ?: return false
        return try {
            manager.restrictBackgroundStatus == ConnectivityManager.RESTRICT_BACKGROUND_STATUS_ENABLED
        } catch (error: RuntimeException) {
            false
        }
    }

    private fun report(network: Network, hasConnectivity: Boolean) {
        try {
            connectivity?.reportNetworkConnectivity(network, hasConnectivity)
        } catch (error: RuntimeException) {
        }
    }

    @Suppress("DEPRECATION")
    private fun readLegacySuspended(network: Network?): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P || network == null) return false
        return try {
            connectivity?.getNetworkInfo(network)?.state == NetworkInfo.State.SUSPENDED
        } catch (error: RuntimeException) {
            false
        }
    }

    private fun legacyStateChanged() {
        if (callback == null) return
        val suspended = readLegacySuspended(trackedNetwork)
        if (suspended == isLegacySuspended) return
        isLegacySuspended = suspended
        onChange()
    }

    private fun dataSaverChanged() {
        if (callback == null) return
        isDataSaverOn = readDataSaver()
        onChange()
    }

    private fun track(network: Network) {
        if (network == trackedNetwork) return
        trackedNetwork = network
        trackedCapabilities = null
        isBlocked = false
        isLegacySuspended = false
        wasValidated = false
        isConfirmed = false
    }

    private fun capabilitiesChanged(network: Network, capabilities: NetworkCapabilities?) {
        track(network)
        trackedCapabilities = capabilities
        isLegacySuspended = readLegacySuspended(network)
        if (capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true) {
            wasValidated = true
            isConfirmed = false
        }
        onChange()
        finishRevalidations()
    }

    private fun blockedChanged(network: Network, blocked: Boolean) {
        track(network)
        isBlocked = blocked
        onChange()
    }

    private fun lost(network: Network) {
        if (network != trackedNetwork) return
        trackedNetwork = null
        trackedCapabilities = null
        isBlocked = false
        isLegacySuspended = false
        wasValidated = false
        isConfirmed = false
        onChange()
        finishRevalidations()
    }

    private fun deliver(owner: ConnectivityManager.NetworkCallback, action: () -> Unit) {
        mainHandler.post {
            if (callback === owner) action()
        }
    }

    private inner class DefaultNetworkCallback(
        private val manager: ConnectivityManager,
    ) : ConnectivityManager.NetworkCallback() {
        override fun onAvailable(network: Network) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) return
            val capabilities = try {
                manager.getNetworkCapabilities(network)
            } catch (error: SecurityException) {
                null
            }
            deliver(this) { capabilitiesChanged(network, capabilities) }
        }

        override fun onCapabilitiesChanged(network: Network, capabilities: NetworkCapabilities) {
            deliver(this) { capabilitiesChanged(network, capabilities) }
        }

        override fun onBlockedStatusChanged(network: Network, blocked: Boolean) {
            deliver(this) { blockedChanged(network, blocked) }
        }

        override fun onLost(network: Network) {
            deliver(this) { lost(network) }
        }

        override fun onUnavailable() {
            deliver(this) { finishRevalidations() }
        }
    }

    private companion object {
        const val REVALIDATION_TIMEOUT_MS = 10_000L
    }
}

internal fun networkMessageOf(
    capabilities: NetworkCapabilities?,
    isBlocked: Boolean,
    isLegacySuspended: Boolean,
    wasValidated: Boolean,
    isConfirmed: Boolean,
    isDataSaverOn: Boolean,
): NetworkMessage {
    if (capabilities == null) {
        return NetworkMessage(
            kind = NetworkKindMessage.NONE,
            reachability = NetworkReachabilityMessage.OFFLINE,
            transports = 0L,
            isMetered = false,
            isConstrained = isBlocked,
        )
    }
    val bandwidth = capabilities.linkDownstreamBandwidthKbps
    val isMetered = isMeteredOf(capabilities::hasCapability, Build.VERSION.SDK_INT)
    return NetworkMessage(
        kind = networkKindOf(capabilities::hasTransport),
        reachability = reachabilityOf(
            hasCapability = capabilities::hasCapability,
            isBlocked = isBlocked,
            isSuspended = isSuspendedOf(
                hasCapability = capabilities::hasCapability,
                isLegacySuspended = isLegacySuspended,
                sdkInt = Build.VERSION.SDK_INT,
            ),
            wasValidated = wasValidated,
            isConfirmed = isConfirmed,
        ),
        transports = transportsOf(capabilities::hasTransport),
        isMetered = isMetered,
        isConstrained = isConstrainedOf(isBlocked, isDataSaverOn, isMetered),
        linkDownstreamKbps = if (bandwidth > 0) bandwidth.toLong() else null,
    )
}

internal fun transportsOf(hasTransport: (Int) -> Boolean): Long {
    var mask = 0L
    if (hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) mask = mask or 1L
    if (hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) mask = mask or 2L
    if (hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)) mask = mask or 4L
    if (hasTransport(NetworkCapabilities.TRANSPORT_VPN)) mask = mask or 8L
    if (OTHER_TRANSPORTS.any(hasTransport)) mask = mask or 16L
    return mask
}

private val OTHER_TRANSPORTS = intArrayOf(
    NetworkCapabilities.TRANSPORT_BLUETOOTH,
    NetworkCapabilities.TRANSPORT_WIFI_AWARE,
    NetworkCapabilities.TRANSPORT_LOWPAN,
    NetworkCapabilities.TRANSPORT_USB,
)

internal fun networkKindOf(hasTransport: (Int) -> Boolean): NetworkKindMessage = when {
    hasTransport(NetworkCapabilities.TRANSPORT_WIFI) -> NetworkKindMessage.WIFI
    hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR) -> NetworkKindMessage.CELLULAR
    hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET) -> NetworkKindMessage.ETHERNET
    else -> NetworkKindMessage.OTHER
}

internal fun isSuspendedOf(
    hasCapability: (Int) -> Boolean,
    isLegacySuspended: Boolean,
    sdkInt: Int,
): Boolean {
    if (sdkInt < Build.VERSION_CODES.P) return isLegacySuspended
    return !hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_SUSPENDED)
}

internal fun reachabilityOf(
    hasCapability: (Int) -> Boolean,
    isBlocked: Boolean,
    isSuspended: Boolean,
    wasValidated: Boolean,
    isConfirmed: Boolean,
): NetworkReachabilityMessage {
    if (isBlocked) return NetworkReachabilityMessage.OFFLINE
    if (hasCapability(NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL)) return NetworkReachabilityMessage.CAPTIVE
    if (!hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) return NetworkReachabilityMessage.OFFLINE
    if (isSuspended) return NetworkReachabilityMessage.WAITING
    if (hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)) return NetworkReachabilityMessage.ONLINE
    if (isConfirmed) return NetworkReachabilityMessage.ONLINE
    return if (wasValidated) NetworkReachabilityMessage.DEGRADED else NetworkReachabilityMessage.WAITING
}

internal fun isMeteredOf(hasCapability: (Int) -> Boolean, sdkInt: Int): Boolean {
    if (hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)) return false
    if (sdkInt >= Build.VERSION_CODES.R &&
        hasCapability(NetworkCapabilities.NET_CAPABILITY_TEMPORARILY_NOT_METERED)
    ) {
        return false
    }
    return true
}

internal fun isConstrainedOf(isBlocked: Boolean, isDataSaverOn: Boolean, isMetered: Boolean): Boolean =
    isBlocked || (isDataSaverOn && isMetered)
