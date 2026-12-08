package dev.caleb.daemon.parts.audio

import android.content.Context
import dev.caleb.daemon.bridge.AudioFlutterApi
import dev.caleb.daemon.bridge.AudioHostApi
import dev.caleb.daemon.bridge.AudioMessage
import dev.caleb.daemon.core.PartChanges
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope

internal class AudioBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    scope: CoroutineScope,
) : AudioHostApi, DaemonPart {
    private val flutterApi = AudioFlutterApi(messenger)
    private val changes = PartChanges("audio", scope, ::read) { flutterApi.changed(it) }
    private val observer = AudioObserver(context, changes::publish)

    override fun read(): AudioMessage? = observer.current()

    override fun listen(isListening: Boolean): AudioMessage? {
        if (isListening) {
            observer.start()
            changes.start()
        } else {
            changes.stop()
            observer.stop()
        }
        return changes.lastSent
    }

    override fun setUp() = AudioHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        AudioHostApi.setUp(messenger, null)
    }
}
