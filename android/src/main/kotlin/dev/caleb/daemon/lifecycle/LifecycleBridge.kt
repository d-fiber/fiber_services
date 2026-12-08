package dev.caleb.daemon.lifecycle

import dev.caleb.daemon.bridge.LifecycleHostApi
import io.flutter.plugin.common.BinaryMessenger

internal class LifecycleBridge(
    private val messenger: BinaryMessenger,
    private val resetParts: () -> Unit,
) : LifecycleHostApi {
    override fun reset() = resetParts()

    fun setUp() = LifecycleHostApi.setUp(messenger, this)

    fun tearDown() = LifecycleHostApi.setUp(messenger, null)
}
