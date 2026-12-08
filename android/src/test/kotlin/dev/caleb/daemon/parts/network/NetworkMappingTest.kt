package dev.caleb.daemon.parts.network

import android.net.NetworkCapabilities
import android.os.Build
import dev.caleb.daemon.bridge.NetworkKindMessage
import dev.caleb.daemon.bridge.NetworkReachabilityMessage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class NetworkMappingTest {
    private val internet = NetworkCapabilities.NET_CAPABILITY_INTERNET
    private val validated = NetworkCapabilities.NET_CAPABILITY_VALIDATED
    private val notSuspended = NetworkCapabilities.NET_CAPABILITY_NOT_SUSPENDED
    private val captive = NetworkCapabilities.NET_CAPABILITY_CAPTIVE_PORTAL

    private fun reachability(
        vararg capabilities: Int,
        isBlocked: Boolean = false,
        wasValidated: Boolean = false,
        isConfirmed: Boolean = false,
        isLegacySuspended: Boolean = false,
        sdkInt: Int = Build.VERSION_CODES.R,
    ) = reachabilityOf(
        hasCapability = capabilities.toSet()::contains,
        isBlocked = isBlocked,
        isSuspended = isSuspendedOf(
            hasCapability = capabilities.toSet()::contains,
            isLegacySuspended = isLegacySuspended,
            sdkInt = sdkInt,
        ),
        wasValidated = wasValidated,
        isConfirmed = isConfirmed,
    )

    @Test
    fun networkKindOf_readsTheTransportUnderAVpn() {
        val transports = setOf(NetworkCapabilities.TRANSPORT_VPN, NetworkCapabilities.TRANSPORT_WIFI)

        assertEquals(NetworkKindMessage.WIFI, networkKindOf(transports::contains))
    }

    @Test
    fun networkKindOf_mapsEachTransport() {
        assertEquals(NetworkKindMessage.WIFI, networkKindOf { it == NetworkCapabilities.TRANSPORT_WIFI })
        assertEquals(NetworkKindMessage.CELLULAR, networkKindOf { it == NetworkCapabilities.TRANSPORT_CELLULAR })
        assertEquals(NetworkKindMessage.ETHERNET, networkKindOf { it == NetworkCapabilities.TRANSPORT_ETHERNET })
        assertEquals(NetworkKindMessage.OTHER, networkKindOf { it == NetworkCapabilities.TRANSPORT_BLUETOOTH })
        assertEquals(NetworkKindMessage.OTHER, networkKindOf { false })
    }

    @Test
    fun transportsOf_setsOneBitPerTransport() {
        val transports = setOf(NetworkCapabilities.TRANSPORT_VPN, NetworkCapabilities.TRANSPORT_WIFI)

        assertEquals(9L, transportsOf(transports::contains))
        assertEquals(16L, transportsOf { it == NetworkCapabilities.TRANSPORT_USB })
        assertEquals(0L, transportsOf { false })
    }

    @Test
    fun reachabilityOf_followsTheValidationOfTheSystem() {
        assertEquals(NetworkReachabilityMessage.ONLINE, reachability(internet, validated, notSuspended))
        assertEquals(NetworkReachabilityMessage.WAITING, reachability(internet, notSuspended))
        assertEquals(
            NetworkReachabilityMessage.DEGRADED,
            reachability(internet, notSuspended, wasValidated = true),
        )
        assertEquals(NetworkReachabilityMessage.OFFLINE, reachability(validated, notSuspended))
    }

    @Test
    fun reachabilityOf_putsCaptiveAndBlockedFirst() {
        assertEquals(NetworkReachabilityMessage.CAPTIVE, reachability(internet, captive, notSuspended))
        assertEquals(
            NetworkReachabilityMessage.OFFLINE,
            reachability(internet, validated, notSuspended, isBlocked = true),
        )
    }

    @Test
    fun reachabilityOf_waitsWhileTheLinkIsSuspendedFromAndroid9() {
        assertEquals(NetworkReachabilityMessage.WAITING, reachability(internet, validated))
        assertEquals(
            NetworkReachabilityMessage.WAITING,
            reachability(internet, validated, sdkInt = Build.VERSION_CODES.P),
        )
        assertEquals(
            NetworkReachabilityMessage.WAITING,
            reachability(internet, validated, isConfirmed = true),
        )
        assertEquals(
            NetworkReachabilityMessage.ONLINE,
            reachability(internet, validated, notSuspended, sdkInt = Build.VERSION_CODES.P),
        )
    }

    @Test
    fun reachabilityOf_readsTheLegacyStateBeforeAndroid9() {
        assertEquals(
            NetworkReachabilityMessage.ONLINE,
            reachability(internet, validated, sdkInt = Build.VERSION_CODES.O_MR1),
        )
        assertEquals(
            NetworkReachabilityMessage.WAITING,
            reachability(internet, validated, isLegacySuspended = true, sdkInt = Build.VERSION_CODES.N),
        )
        assertEquals(
            NetworkReachabilityMessage.ONLINE,
            reachability(internet, validated, notSuspended, isLegacySuspended = true, sdkInt = Build.VERSION_CODES.P),
        )
    }

    @Test
    fun reachabilityOf_trustsAConfirmationOnlyOverWaitingOrDegraded() {
        assertEquals(
            NetworkReachabilityMessage.ONLINE,
            reachability(internet, notSuspended, isConfirmed = true),
        )
        assertEquals(
            NetworkReachabilityMessage.ONLINE,
            reachability(internet, notSuspended, wasValidated = true, isConfirmed = true),
        )
        assertEquals(
            NetworkReachabilityMessage.CAPTIVE,
            reachability(internet, captive, notSuspended, isConfirmed = true),
        )
        assertEquals(
            NetworkReachabilityMessage.OFFLINE,
            reachability(internet, validated, notSuspended, isBlocked = true, isConfirmed = true),
        )
    }

    @Test
    fun isMeteredOf_readsTheMeteredCapabilities() {
        assertTrue(isMeteredOf({ false }, Build.VERSION_CODES.R))
        assertFalse(isMeteredOf({ it == NetworkCapabilities.NET_CAPABILITY_NOT_METERED }, Build.VERSION_CODES.R))
        val temporarily = NetworkCapabilities.NET_CAPABILITY_TEMPORARILY_NOT_METERED
        assertFalse(isMeteredOf({ it == temporarily }, Build.VERSION_CODES.R))
        assertTrue(isMeteredOf({ it == temporarily }, Build.VERSION_CODES.Q))
    }

    @Test
    fun isConstrainedOf_appliesDataSaverOnlyToMeteredNetworks() {
        assertTrue(isConstrainedOf(isBlocked = true, isDataSaverOn = false, isMetered = false))
        assertTrue(isConstrainedOf(isBlocked = false, isDataSaverOn = true, isMetered = true))
        assertFalse(isConstrainedOf(isBlocked = false, isDataSaverOn = true, isMetered = false))
        assertFalse(isConstrainedOf(isBlocked = false, isDataSaverOn = false, isMetered = true))
    }
}
