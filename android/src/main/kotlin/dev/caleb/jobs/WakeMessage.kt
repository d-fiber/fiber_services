package dev.caleb.jobs

internal data class WakeMessage(val id: String, val deadlineMillis: Long, val startUntilMillis: Long, val met: Int) {
    fun toMap(): Map<String, Any> =
        mapOf("id" to id, "deadline" to deadlineMillis, "startUntil" to startUntilMillis, "met" to met)

    companion object {
        const val BUDGET_MILLIS = 10L * 60 * 1000
        const val LAST_START_MILLIS = 60L * 1000

        fun startingAt(id: String, nowMillis: Long, met: Int): WakeMessage {
            val deadline = nowMillis + BUDGET_MILLIS
            return WakeMessage(id, deadline, deadline - LAST_START_MILLIS, met)
        }
    }
}

internal data class WakeReport(val isDrained: Boolean, val isPaused: Boolean, val wakes: List<WakeRequest>) {
    companion object {
        val unavailable = WakeReport(isDrained = false, isPaused = false, wakes = emptyList())
        private val paused = WakeReport(isDrained = false, isPaused = true, wakes = emptyList())

        fun of(reply: Any?): WakeReport {
            val message = reply as? Map<*, *> ?: return unavailable
            return when (message["end"]) {
                "drained" -> WakeReport(isDrained = true, isPaused = false, wakes = WakeRequest.listOf(message))
                "paused" -> paused
                else -> unavailable
            }
        }
    }
}
