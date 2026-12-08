package dev.caleb.daemon.parts.hdr

import android.view.Display
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class HdrMappingTest {
    @Test
    fun isHdrOf_needsASupportedHdrType() {
        assertTrue(isHdrOf(intArrayOf(Display.HdrCapabilities.HDR_TYPE_HDR10)))
        assertFalse(isHdrOf(intArrayOf()))
        assertFalse(isHdrOf(null))
    }
}
