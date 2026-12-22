package dev.caleb.jobs

internal class WakePlanner(private val queue: WakeQueue, private val masks: MaskStore) {
    private val running = mutableSetOf<Int>()
    private val pending = mutableMapOf<Int, WakeRequest?>()

    @Synchronized
    fun apply(wakes: List<WakeRequest>, nowMillis: Long) {
        val byMask = wakes.associateBy { it.mask }
        val known = masks.read()
        for (mask in known + byMask.keys) {
            val request = byMask[mask]
            when {
                mask in running -> pending[mask] = request
                request == null -> queue.cancel(mask)
                else -> queue.enqueue(request, delayOf(request, nowMillis), isAfterRunning = false)
            }
        }
        masks.write(byMask.keys + running.intersect(known))
    }

    @Synchronized
    fun startRunning(mask: Int) {
        running.add(mask)
        pending.remove(mask)
    }

    @Synchronized
    fun finishRunning(mask: Int, nowMillis: Long, isPlanKept: Boolean) {
        running.remove(mask)
        if (!pending.containsKey(mask)) return
        val request = pending.remove(mask)
        if (!isPlanKept) return
        if (request == null) {
            masks.write(masks.read() - mask)
        } else {
            queue.enqueue(request, delayOf(request, nowMillis), isAfterRunning = true)
        }
    }

    @Synchronized
    fun isRunning(mask: Int): Boolean = mask in running

    private fun delayOf(request: WakeRequest, nowMillis: Long): Long = maxOf(0L, request.atMillis - nowMillis)
}
