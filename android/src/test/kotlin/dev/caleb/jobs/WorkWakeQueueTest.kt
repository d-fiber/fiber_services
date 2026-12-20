package dev.caleb.jobs

import androidx.work.NetworkType
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class WorkWakeQueueTest {
    @Test
    fun nameOf_givesEachMaskItsOwnWork() {
        assertEquals("fiber_jobs.wake.0", WorkWakeQueue.nameOf(0))
        assertEquals("fiber_jobs.wake.5", WorkWakeQueue.nameOf(5))
    }

    @Test
    fun constraintsOf_prefersTheUnmeteredNetwork() {
        val constraints = WorkWakeQueue.constraintsOf(Requirements.NETWORK or Requirements.UNMETERED_NETWORK)

        assertEquals(NetworkType.UNMETERED, constraints.requiredNetworkType)
    }

    @Test
    fun constraintsOf_mapsEachRequirement() {
        val none = WorkWakeQueue.constraintsOf(0)
        val all = WorkWakeQueue.constraintsOf(
            Requirements.NETWORK or Requirements.CHARGING or Requirements.BATTERY_NOT_LOW or Requirements.STORAGE_NOT_LOW,
        )

        assertEquals(NetworkType.NOT_REQUIRED, none.requiredNetworkType)
        assertFalse(none.requiresCharging())
        assertEquals(NetworkType.CONNECTED, all.requiredNetworkType)
        assertTrue(all.requiresCharging())
        assertTrue(all.requiresBatteryNotLow())
        assertTrue(all.requiresStorageNotLow())
    }
}
