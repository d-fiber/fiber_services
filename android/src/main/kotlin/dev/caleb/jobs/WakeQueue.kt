package dev.caleb.jobs

internal interface WakeQueue {
    fun enqueue(request: WakeRequest, delayMillis: Long, isAfterRunning: Boolean)

    fun cancel(mask: Int)
}
