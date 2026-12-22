package dev.caleb.jobs

import kotlin.test.Test
import kotlin.test.assertEquals

internal class WakePlannerTest {
    private val queue = RecordingQueue()
    private val masks = MemoryMasks()
    private val planner = WakePlanner(queue, masks)

    @Test
    fun apply_enqueuesAWakeAfterTheTimeLeftBeforeIt() {
        planner.apply(listOf(WakeRequest(mask = 1, atMillis = 5_000, isExpedited = false)), nowMillis = 2_000)

        assertEquals(listOf("enqueue 1 in 3000 replace"), queue.calls)
        assertEquals(setOf(1), masks.read())
    }

    @Test
    fun apply_enqueuesAWakeAlreadyDueAtOnce() {
        planner.apply(listOf(WakeRequest(mask = 0, atMillis = 1_000, isExpedited = true)), nowMillis = 2_000)

        assertEquals(listOf("enqueue 0 in 0 replace"), queue.calls)
    }

    @Test
    fun apply_cancelsAndForgetsAMaskThePlanDropped() {
        planner.apply(listOf(WakeRequest(mask = 1, atMillis = 0, isExpedited = false)), nowMillis = 0)
        queue.calls.clear()

        planner.apply(emptyList(), nowMillis = 0)

        assertEquals(listOf("cancel 1"), queue.calls)
        assertEquals(emptySet(), masks.read())
    }

    @Test
    fun finishRunning_chainsThePlanOfTheMaskAfterItsWake() {
        planner.apply(listOf(WakeRequest(mask = 1, atMillis = 0, isExpedited = false)), nowMillis = 0)
        planner.startRunning(1)
        queue.calls.clear()

        planner.apply(listOf(WakeRequest(mask = 1, atMillis = 9_000, isExpedited = false)), nowMillis = 1_000)
        planner.finishRunning(1, nowMillis = 4_000, isPlanKept = true)

        assertEquals(listOf("enqueue 1 in 5000 after"), queue.calls)
        assertEquals(setOf(1), masks.read())
    }

    @Test
    fun finishRunning_keepsOnlyTheLastPlanOfTheMask() {
        planner.startRunning(2)

        planner.apply(listOf(WakeRequest(mask = 2, atMillis = 1_000, isExpedited = false)), nowMillis = 0)
        planner.apply(listOf(WakeRequest(mask = 2, atMillis = 7_000, isExpedited = false)), nowMillis = 0)
        planner.finishRunning(2, nowMillis = 0, isPlanKept = true)

        assertEquals(listOf("enqueue 2 in 7000 after"), queue.calls)
    }

    @Test
    fun finishRunning_forgetsAMaskThePlanDroppedWhileItRan() {
        planner.apply(listOf(WakeRequest(mask = 4, atMillis = 0, isExpedited = false)), nowMillis = 0)
        planner.startRunning(4)
        queue.calls.clear()

        planner.apply(emptyList(), nowMillis = 0)
        val whileRunning = masks.read()
        planner.finishRunning(4, nowMillis = 0, isPlanKept = true)

        assertEquals(emptyList(), queue.calls)
        assertEquals(setOf(4), whileRunning)
        assertEquals(emptySet(), masks.read())
    }

    @Test
    fun finishRunning_enqueuesNothingWithoutThePlan() {
        planner.startRunning(1)
        planner.apply(listOf(WakeRequest(mask = 1, atMillis = 0, isExpedited = false)), nowMillis = 0)

        planner.finishRunning(1, nowMillis = 0, isPlanKept = false)

        assertEquals(emptyList(), queue.calls)
    }

    @Test
    fun apply_schedulesTheOtherMasksWhileOneRuns() {
        planner.startRunning(1)

        planner.apply(
            listOf(
                WakeRequest(mask = 1, atMillis = 0, isExpedited = false),
                WakeRequest(mask = 2, atMillis = 0, isExpedited = false),
            ),
            nowMillis = 0,
        )

        assertEquals(listOf("enqueue 2 in 0 replace"), queue.calls)
    }

    private class RecordingQueue : WakeQueue {
        val calls = mutableListOf<String>()

        override fun enqueue(request: WakeRequest, delayMillis: Long, isAfterRunning: Boolean) {
            calls.add("enqueue ${request.mask} in $delayMillis ${if (isAfterRunning) "after" else "replace"}")
        }

        override fun cancel(mask: Int) {
            calls.add("cancel $mask")
        }
    }

    private class MemoryMasks : MaskStore {
        private var masks = emptySet<Int>()

        override fun read(): Set<Int> = masks

        override fun write(masks: Set<Int>) {
            this.masks = masks
        }
    }
}
