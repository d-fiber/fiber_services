package dev.caleb.jobs

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class WakeMessageTest {
    @Test
    fun startingAt_startsAttemptsUntilAMinuteBeforeTheEnd() {
        val wake = WakeMessage.startingAt(id = "w", nowMillis = 1_000, met = 3)

        assertEquals(1_000 + 600_000L, wake.deadlineMillis)
        assertEquals(1_000 + 540_000L, wake.startUntilMillis)
        assertEquals(mapOf("id" to "w", "deadline" to 601_000L, "startUntil" to 541_000L, "met" to 3), wake.toMap())
    }

    @Test
    fun startingAt_carriesTheOptionsOfTheDiagnosticsOfTheApp() {
        val wake = WakeMessage.startingAt(id = "w", nowMillis = 1_000, met = 3, diagnostics = "{\"log\":{}}")

        assertEquals("{\"log\":{}}", wake.toMap()["diagnostics"])
    }

    @Test
    fun reportOf_readsThePlanOfADrainedWake() {
        val report = WakeReport.of(
            mapOf("end" to "drained", "wakes" to listOf(mapOf("mask" to 1, "at" to 42L, "isExpedited" to true))),
        )

        assertTrue(report.isDrained)
        assertEquals(listOf(WakeRequest(mask = 1, atMillis = 42, isExpedited = true)), report.wakes)
    }

    @Test
    fun reportOf_tellsTheAppPausedItsJobs() {
        val report = WakeReport.of(mapOf("end" to "paused"))

        assertTrue(report.isPaused)
        assertFalse(report.isDrained)
    }

    @Test
    fun reportOf_triesLaterOnAnUnavailableOrBrokenReply() {
        assertFalse(WakeReport.of(mapOf("end" to "unavailable")).isDrained)
        assertFalse(WakeReport.of(null).isDrained)
        assertFalse(WakeReport.of("drained").isDrained)
    }

    @Test
    fun wakesOf_skipsTheWakesItCannotRead() {
        val wakes = WakeRequest.listOf(
            mapOf("wakes" to listOf(mapOf("mask" to 2, "at" to 7), mapOf("mask" to "x", "at" to 1), "broken")),
        )

        assertEquals(listOf(WakeRequest(mask = 2, atMillis = 7, isExpedited = false)), wakes)
        assertEquals(emptyList(), WakeRequest.listOf(null))
    }
}
