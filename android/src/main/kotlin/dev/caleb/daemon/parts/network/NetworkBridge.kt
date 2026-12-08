package dev.caleb.daemon.parts.network

import android.content.Context
import dev.caleb.daemon.bridge.NetworkFlutterApi
import dev.caleb.daemon.bridge.NetworkHostApi
import dev.caleb.daemon.bridge.NetworkMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class NetworkBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : NetworkHostApi, DaemonPart {
    private val flutterApi = NetworkFlutterApi(messenger)
    private val changes = PartChanges("network", scope, ::read) { flutterApi.changed(it) }
    private val observer = NetworkObserver(context, changes::publish)

    var probeUrl: String? = null
        private set

    override fun read(): NetworkMessage = observer.current()

    override fun listen(isListening: Boolean): NetworkMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setProbeUrl(url: String?) {
        probeUrl = url
    }

    override suspend fun revalidate(): NetworkMessage {
        observer.revalidate()
        changes.publish()
        return read()
    }

    override fun confirm() = observer.confirm()

    override fun setUp() = NetworkHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        NetworkHostApi.setUp(messenger, null)
    }
}
