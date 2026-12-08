package dev.caleb.daemon.parts.peripherals

import android.content.Context
import dev.caleb.daemon.bridge.PeripheralsFlutterApi
import dev.caleb.daemon.bridge.PeripheralsHostApi
import dev.caleb.daemon.bridge.PeripheralsMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class PeripheralsBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : PeripheralsHostApi, DaemonPart {
    private val flutterApi = PeripheralsFlutterApi(messenger)
    private val changes = PartChanges("peripherals", scope, ::read) { flutterApi.changed(it) }
    private val observer = PeripheralsObserver(context, changes::publish)

    override fun read(): PeripheralsMessage = observer.current()

    override fun listen(isListening: Boolean): PeripheralsMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = PeripheralsHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        PeripheralsHostApi.setUp(messenger, null)
    }
}
