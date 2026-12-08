package dev.caleb.daemon.parts.data_saver

import android.content.Context
import dev.caleb.daemon.bridge.DataSaverFlutterApi
import dev.caleb.daemon.bridge.DataSaverHostApi
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class DataSaverBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : DataSaverHostApi, DaemonPart {
    private val flutterApi = DataSaverFlutterApi(messenger)
    private val changes = PartChanges("data_saver", scope, ::read) { flutterApi.changed(it) }
    private val observer = DataSaverObserver(context, changes::publish)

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

    override fun setUp() = DataSaverHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        DataSaverHostApi.setUp(messenger, null)
    }
}
