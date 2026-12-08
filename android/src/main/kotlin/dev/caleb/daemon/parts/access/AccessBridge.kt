package dev.caleb.daemon.parts.access

import android.content.Context
import dev.caleb.daemon.bridge.AccessFlutterApi
import dev.caleb.daemon.bridge.AccessHostApi
import dev.caleb.daemon.bridge.AccessMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class AccessBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : AccessHostApi, DaemonPart {
    private val flutterApi = AccessFlutterApi(messenger)
    private val changes = PartChanges("access", scope, ::current) { flutterApi.changed(it) }
    private val observer = AccessObserver(context, changes::publish)

    override suspend fun read(): AccessMessage? = current()

    override fun listen(isListening: Boolean): AccessMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = AccessHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        AccessHostApi.setUp(messenger, null)
    }

    private fun current(): AccessMessage? = observer.current()
}
