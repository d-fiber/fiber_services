package dev.caleb.daemon.events.clock_events

import android.content.Context
import android.util.Log
import dev.caleb.daemon.bridge.BridgeError
import dev.caleb.daemon.bridge.ClockEventsFlutterApi
import dev.caleb.daemon.bridge.ClockEventsHostApi
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

internal class ClockEventsBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    private val scope: CoroutineScope,
) : ClockEventsHostApi, DaemonPart {
    private val flutterApi = ClockEventsFlutterApi(messenger)
    private val observer = ClockEventsObserver(context, ::changed)
    private var isListening = false

    override fun listen(isListening: Boolean) {
        if (isListening == this.isListening) return
        this.isListening = isListening
        if (isListening) observer.start() else observer.stop()
    }

    override fun setUp() = ClockEventsHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        ClockEventsHostApi.setUp(messenger, null)
    }

    private fun changed() {
        if (!isListening) return
        scope.launch {
            try {
                flutterApi.changed()
            } catch (error: BridgeError) {
                Log.w(TAG, "clock change was not delivered: ${error.message}")
            }
        }
    }

    private companion object {
        const val TAG = "DaemonPlugin"
    }
}
