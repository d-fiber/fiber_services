package dev.caleb.daemon.parts.thermal

import android.content.Context
import dev.caleb.daemon.bridge.ThermalFlutterApi
import dev.caleb.daemon.bridge.ThermalHostApi
import dev.caleb.daemon.bridge.ThermalMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class ThermalBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : ThermalHostApi, DaemonPart {
    private val flutterApi = ThermalFlutterApi(messenger)
    private val changes = PartChanges("thermal", scope, ::read) { flutterApi.changed(it) }
    private val observer = ThermalObserver(context, changes::publish)

    override fun read(): ThermalMessage = observer.current()

    override fun listen(isListening: Boolean): ThermalMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = ThermalHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        ThermalHostApi.setUp(messenger, null)
    }
}
