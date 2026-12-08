package dev.caleb.daemon.parts.battery

import android.content.Context
import dev.caleb.daemon.bridge.BatteryFlutterApi
import dev.caleb.daemon.bridge.BatteryHostApi
import dev.caleb.daemon.bridge.BatteryMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class BatteryBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : BatteryHostApi, DaemonPart {
    private val flutterApi = BatteryFlutterApi(messenger)
    private val changes = PartChanges("battery", scope, ::read) { flutterApi.changed(it) }
    private val observer = BatteryObserver(context, changes::publish)

    override fun read(): BatteryMessage = observer.current()

    override fun listen(isListening: Boolean): BatteryMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = BatteryHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        BatteryHostApi.setUp(messenger, null)
    }
}
