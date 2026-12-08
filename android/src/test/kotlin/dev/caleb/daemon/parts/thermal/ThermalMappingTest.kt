package dev.caleb.daemon.parts.thermal

import android.os.PowerManager
import dev.caleb.daemon.bridge.ThermalStateMessage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

internal class ThermalMappingTest {
    @Test
    fun thermalStateOf_groupsTheStatuses() {
        assertEquals(ThermalStateMessage.NOMINAL, thermalStateOf(PowerManager.THERMAL_STATUS_NONE))
        assertEquals(ThermalStateMessage.FAIR, thermalStateOf(PowerManager.THERMAL_STATUS_LIGHT))
        assertEquals(ThermalStateMessage.FAIR, thermalStateOf(PowerManager.THERMAL_STATUS_MODERATE))
        assertEquals(ThermalStateMessage.SERIOUS, thermalStateOf(PowerManager.THERMAL_STATUS_SEVERE))
        assertEquals(ThermalStateMessage.CRITICAL, thermalStateOf(PowerManager.THERMAL_STATUS_CRITICAL))
        assertEquals(ThermalStateMessage.CRITICAL, thermalStateOf(PowerManager.THERMAL_STATUS_EMERGENCY))
        assertEquals(ThermalStateMessage.CRITICAL, thermalStateOf(PowerManager.THERMAL_STATUS_SHUTDOWN))
        assertEquals(ThermalStateMessage.UNKNOWN, thermalStateOf(-1))
    }

    @Test
    fun headroomOf_dropsTheUnavailableValues() {
        assertEquals(0.53, headroomOf(0.5321f))
        assertNull(headroomOf(Float.NaN))
        assertNull(headroomOf(-1f))
    }
}
