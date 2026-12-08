package dev.caleb.daemon.core

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class PartChangesTest {
    private var current: Int? = 1
    private val sent = mutableListOf<Int>()
    private val changes = PartChanges(
        name = "test",
        scope = CoroutineScope(Dispatchers.Unconfined),
        read = { current },
        send = { sent.add(it) },
    )

    @Test
    fun publish_sendsNothingWhileNotListening() {
        current = 2
        changes.publish()

        assertFalse(changes.isListening)
        assertEquals(emptyList<Int>(), sent)
    }

    @Test
    fun start_takesTheBaselineWithoutSendingIt() {
        changes.start()
        changes.publish()

        assertTrue(changes.isListening)
        assertEquals(emptyList<Int>(), sent)
    }

    @Test
    fun publish_sendsOnlyTheValuesThatDiffer() {
        changes.start()
        current = 2
        changes.publish()
        changes.publish()
        current = 3
        changes.publish()

        assertEquals(listOf(2, 3), sent)
    }

    @Test
    fun publish_skipsAFailedRead() {
        changes.start()
        current = null
        changes.publish()
        current = 1
        changes.publish()

        assertEquals(emptyList<Int>(), sent)
    }

    @Test
    fun stop_endsTheSending() {
        changes.start()
        changes.stop()
        current = 2
        changes.publish()

        assertFalse(changes.isListening)
        assertEquals(emptyList<Int>(), sent)
    }
}
