package dev.caleb.jobs

import kotlin.test.Test
import kotlin.test.assertEquals

internal class DeviceConditionsTest {
    private fun mask(
        isOnline: Boolean = false,
        isUnmetered: Boolean = false,
        plugged: Int = 0,
        level: Int = 80,
        scale: Int = 100,
        freeBytes: Long = 50,
        totalBytes: Long = 100,
    ): Int = DeviceConditions.maskOf(isOnline, isUnmetered, plugged, level, scale, freeBytes, totalBytes)

    @Test
    fun maskOf_offersOnlyBatteryAndStorageOffline() {
        assertEquals(Requirements.BATTERY_NOT_LOW or Requirements.STORAGE_NOT_LOW, mask())
    }

    @Test
    fun maskOf_offersBothNetworksOnWifi() {
        val met = mask(isOnline = true, isUnmetered = true)

        assertEquals(Requirements.NETWORK or Requirements.UNMETERED_NETWORK, met and 3)
    }

    @Test
    fun maskOf_offersNoNetworkWithoutInternet() {
        assertEquals(0, mask(isUnmetered = true) and 3)
    }

    @Test
    fun maskOf_countsALowBatteryOnlyWhenNotCharging() {
        assertEquals(0, mask(level = 10) and Requirements.BATTERY_NOT_LOW)
        assertEquals(
            Requirements.CHARGING or Requirements.BATTERY_NOT_LOW,
            mask(level = 10, plugged = 1) and (Requirements.CHARGING or Requirements.BATTERY_NOT_LOW),
        )
    }

    @Test
    fun maskOf_tellsANearlyFullStorageIsLow() {
        assertEquals(0, mask(freeBytes = 4, totalBytes = 100) and Requirements.STORAGE_NOT_LOW)
    }
}
