package dev.caleb.daemon.parts.region

import android.content.Context
import dev.caleb.daemon.bridge.RegionFlutterApi
import dev.caleb.daemon.bridge.RegionHostApi
import dev.caleb.daemon.bridge.RegionMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class RegionBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : RegionHostApi, DaemonPart {
    private val flutterApi = RegionFlutterApi(messenger)
    private val changes = PartChanges("region", scope, ::read) { flutterApi.changed(it) }
    private val observer = RegionObserver(context, changes::publish)

    override fun read(): RegionMessage = observer.current()

    override fun listen(isListening: Boolean): RegionMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = RegionHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        RegionHostApi.setUp(messenger, null)
    }
}
