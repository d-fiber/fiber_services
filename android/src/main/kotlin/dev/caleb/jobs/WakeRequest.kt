package dev.caleb.jobs

internal data class WakeRequest(val mask: Int, val atMillis: Long, val isExpedited: Boolean) {
    companion object {
        fun listOf(plan: Map<*, *>?): List<WakeRequest> {
            val wakes = plan?.get("wakes") as? List<*> ?: return emptyList()
            return wakes.mapNotNull { wake ->
                val message = wake as? Map<*, *> ?: return@mapNotNull null
                val mask = (message["mask"] as? Number)?.toInt() ?: return@mapNotNull null
                val at = (message["at"] as? Number)?.toLong() ?: return@mapNotNull null
                WakeRequest(mask, at, message["isExpedited"] == true)
            }
        }
    }
}
