package dev.caleb.daemon.parts.memory

import android.content.Context
import dev.caleb.daemon.bridge.MemoryFlutterApi
import dev.caleb.daemon.bridge.MemoryHostApi
import dev.caleb.daemon.bridge.MemoryMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class MemoryBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : MemoryHostApi, DaemonPart {
    private val flutterApi = MemoryFlutterApi(messenger)
    private val changes = PartChanges("memory", scope, ::read) { flutterApi.changed(it) }
    private val observer = MemoryObserver(context, changes::publish)

    override fun read(): MemoryMessage? = observer.current()

    override fun listen(isListening: Boolean): MemoryMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = MemoryHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        MemoryHostApi.setUp(messenger, null)
    }
}
