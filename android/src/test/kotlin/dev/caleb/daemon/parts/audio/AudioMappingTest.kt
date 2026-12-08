package dev.caleb.daemon.parts.audio

import kotlin.test.Test
import kotlin.test.assertEquals

internal class AudioMappingTest {
    @Test
    fun audioVolumeOf_isZeroWithoutMaximum() {
        assertEquals(0.5, audioVolumeOf(volume = 5, maxVolume = 10))
        assertEquals(0.0, audioVolumeOf(volume = 5, maxVolume = 0))
    }
}
