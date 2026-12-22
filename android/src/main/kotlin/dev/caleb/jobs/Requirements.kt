package dev.caleb.jobs

internal object Requirements {
    const val NETWORK = 1
    const val UNMETERED_NETWORK = 2
    const val CHARGING = 4
    const val BATTERY_NOT_LOW = 8
    const val STORAGE_NOT_LOW = 16

    fun has(mask: Int, requirement: Int): Boolean = mask and requirement != 0
}
