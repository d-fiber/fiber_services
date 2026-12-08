package dev.caleb.daemon.parts.memory

import android.content.ComponentCallbacks2
import dev.caleb.daemon.bridge.MemoryPressureMessage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

internal class MemoryMappingTest {
    @Suppress("DEPRECATION")
    @Test
    fun trimPressureOf_mapsTheRunningLevels() {
        assertEquals(MemoryPressureMessage.WARNING, trimPressureOf(ComponentCallbacks2.TRIM_MEMORY_RUNNING_LOW))
        assertEquals(MemoryPressureMessage.CRITICAL, trimPressureOf(ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL))
        assertEquals(MemoryPressureMessage.CRITICAL, trimPressureOf(ComponentCallbacks2.TRIM_MEMORY_COMPLETE))
        assertNull(trimPressureOf(ComponentCallbacks2.TRIM_MEMORY_UI_HIDDEN))
        assertNull(trimPressureOf(ComponentCallbacks2.TRIM_MEMORY_RUNNING_MODERATE))
    }

    @Test
    fun availableBytesOf_keepsWhatIsLeftAboveTheLowMemoryThreshold() {
        val mebibyte = 1024L * 1024L
        assertEquals(1_000L * mebibyte, availableBytesOf(1_250L * mebibyte, 226L * mebibyte))
        assertEquals(0L, availableBytesOf(200L * mebibyte, 226L * mebibyte))
        assertEquals(0L, availableBytesOf(0L, 0L))
    }

    @Test
    fun pressureOf_isCriticalWhileTheSystemIsLowOnMemory() {
        assertEquals(MemoryPressureMessage.CRITICAL, pressureOf(MemoryPressureMessage.NORMAL, isLowMemory = true))
        assertEquals(MemoryPressureMessage.WARNING, pressureOf(MemoryPressureMessage.WARNING, isLowMemory = false))
    }
}
