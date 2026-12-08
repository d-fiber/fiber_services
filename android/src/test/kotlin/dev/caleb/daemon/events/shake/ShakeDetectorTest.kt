package dev.caleb.daemon.events.shake

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class ShakeDetectorTest {
    @Test
    fun accelerationInG_dividesTheNormByGravity() {
        assertEquals(1.0, accelerationInG(0f, 0f, 9.81f), 1e-6)
        assertEquals(5.0, accelerationInG(3f * 9.81f, 4f * 9.81f, 0f), 1e-5)
    }

    @Test
    fun isShake_needsTwoJoltsWithinTheWindow() {
        val detector = ShakeDetector()

        assertFalse(detector.isShake(0, 3.0))
        assertFalse(detector.isShake(100, 1.0))
        assertTrue(detector.isShake(400, 3.0))
    }

    @Test
    fun isShake_ignoresJoltsTooFarApart() {
        val detector = ShakeDetector()

        assertFalse(detector.isShake(0, 3.0))
        assertFalse(detector.isShake(100, 1.0))
        assertFalse(detector.isShake(600, 3.0))
        assertFalse(detector.isShake(700, 1.0))
        assertTrue(detector.isShake(1000, 3.0))
    }

    @Test
    fun isShake_ignoresMagnitudesAtTheThreshold() {
        val detector = ShakeDetector()

        assertFalse(detector.isShake(0, 2.5))
        assertFalse(detector.isShake(100, 1.0))
        assertFalse(detector.isShake(200, 2.5))
    }

    @Test
    fun isShake_countsOneJoltPerCrossing() {
        val detector = ShakeDetector()

        assertFalse(detector.isShake(0, 3.0))
        assertFalse(detector.isShake(20, 3.5))
        assertFalse(detector.isShake(40, 3.0))
        assertFalse(detector.isShake(60, 1.0))
        assertTrue(detector.isShake(80, 3.0))
    }

    @Test
    fun isShake_ignoresJoltsDuringTheCooldown() {
        val detector = ShakeDetector()
        detector.isShake(0, 3.0)
        detector.isShake(50, 1.0)
        assertTrue(detector.isShake(100, 3.0))

        assertFalse(detector.isShake(200, 1.0))
        assertFalse(detector.isShake(300, 3.0))
        assertFalse(detector.isShake(400, 1.0))
        assertFalse(detector.isShake(500, 3.0))
        assertFalse(detector.isShake(1050, 1.0))
        assertFalse(detector.isShake(1100, 3.0))
        assertFalse(detector.isShake(1150, 1.0))
        assertTrue(detector.isShake(1200, 3.0))
    }

    @Test
    fun reset_forgetsJoltsAndCooldown() {
        val detector = ShakeDetector()
        detector.isShake(0, 3.0)
        detector.isShake(50, 1.0)
        assertTrue(detector.isShake(100, 3.0))

        detector.reset()

        assertFalse(detector.isShake(200, 3.0))
        assertFalse(detector.isShake(250, 1.0))
        assertTrue(detector.isShake(300, 3.0))
    }
}
