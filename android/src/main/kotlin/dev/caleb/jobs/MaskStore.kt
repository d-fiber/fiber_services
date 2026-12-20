package dev.caleb.jobs

internal interface MaskStore {
    fun read(): Set<Int>

    fun write(masks: Set<Int>)
}
