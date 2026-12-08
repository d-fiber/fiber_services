package dev.caleb.daemon.identity

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

internal class IdentityMappingTest {
    @Test
    fun knownOrNull_dropsEmptyValues() {
        assertEquals("Pixel 9", knownOrNull("Pixel 9"))
        assertNull(knownOrNull(""))
        assertNull(knownOrNull(null))
    }
}
