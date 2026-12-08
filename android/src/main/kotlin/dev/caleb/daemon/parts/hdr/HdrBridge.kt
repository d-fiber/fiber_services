package dev.caleb.daemon.parts.hdr

import android.content.Context
import dev.caleb.daemon.bridge.HdrFlutterApi
import dev.caleb.daemon.bridge.HdrHostApi
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class HdrBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : HdrHostApi, DaemonPart {
    private val flutterApi = HdrFlutterApi(messenger)
    private val changes = PartChanges("hdr", scope, ::read) { flutterApi.changed(it) }
    private val observer = HdrObserver(context, changes::publish)

    override fun read(): Boolean? = observer.current()

    override fun listen(isListening: Boolean): Boolean? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = HdrHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        HdrHostApi.setUp(messenger, null)
    }
}
