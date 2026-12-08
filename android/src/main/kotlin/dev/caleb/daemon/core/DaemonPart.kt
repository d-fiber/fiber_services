package dev.caleb.daemon.core

internal interface DaemonPart {
    fun setUp()

    fun reset() = Unit

    fun tearDown()
}
