package dev.caleb.daemon.parts.storage

import android.content.Context
import dev.caleb.daemon.bridge.StorageFlutterApi
import dev.caleb.daemon.bridge.StorageHostApi
import dev.caleb.daemon.bridge.StorageMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class StorageBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : StorageHostApi, DaemonPart {
    private val flutterApi = StorageFlutterApi(messenger)
    private val changes = PartChanges("storage", scope, ::read) { flutterApi.changed(it) }
    private val observer = StorageObserver(context, changes::publish)

    override fun read(): StorageMessage? = observer.current()

    override fun listen(isListening: Boolean): StorageMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = StorageHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        StorageHostApi.setUp(messenger, null)
    }
}
