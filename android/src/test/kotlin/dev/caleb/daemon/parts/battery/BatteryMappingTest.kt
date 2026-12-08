package dev.caleb.daemon.parts.battery

import android.os.BatteryManager
import dev.caleb.daemon.bridge.BatteryStateMessage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

internal class BatteryMappingTest {
    @Test
    fun batteryPercent_scalesTheLevelToHundred() {
        assertEquals(50L, batteryPercent(level = 100, scale = 200))
        assertEquals(100L, batteryPercent(level = 100, scale = 100))
    }

    @Test
    fun batteryPercent_isNullWithoutValidValues() {
        assertNull(batteryPercent(level = -1, scale = 100))
        assertNull(batteryPercent(level = 50, scale = 0))
    }

    @Test
    fun batteryStateOf_mapsTheStatus() {
        assertEquals(
            BatteryStateMessage.NO_BATTERY,
            batteryStateOf(isPresent = false, status = BatteryManager.BATTERY_STATUS_CHARGING, isPluggedIn = true),
        )
        assertEquals(
            BatteryStateMessage.CHARGING,
            batteryStateOf(isPresent = true, status = BatteryManager.BATTERY_STATUS_CHARGING, isPluggedIn = true),
        )
        assertEquals(
            BatteryStateMessage.FULL,
            batteryStateOf(isPresent = true, status = BatteryManager.BATTERY_STATUS_FULL, isPluggedIn = true),
        )
        assertEquals(
            BatteryStateMessage.UNKNOWN,
            batteryStateOf(isPresent = true, status = BatteryManager.BATTERY_STATUS_UNKNOWN, isPluggedIn = false),
        )
    }

    @Test
    fun batteryStateOf_tellsNotChargingOnlyWhilePluggedIn() {
        assertEquals(
            BatteryStateMessage.NOT_CHARGING,
            batteryStateOf(isPresent = true, status = BatteryManager.BATTERY_STATUS_NOT_CHARGING, isPluggedIn = true),
        )
        assertEquals(
            BatteryStateMessage.DISCHARGING,
            batteryStateOf(isPresent = true, status = BatteryManager.BATTERY_STATUS_NOT_CHARGING, isPluggedIn = false),
        )
    }
}
