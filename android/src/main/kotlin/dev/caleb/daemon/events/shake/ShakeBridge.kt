package dev.caleb.daemon.events.shake

import android.content.Context
import android.util.Log
import dev.caleb.daemon.bridge.BridgeError
import dev.caleb.daemon.bridge.ShakeFlutterApi
import dev.caleb.daemon.bridge.ShakeHostApi
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

internal class ShakeBridge(
    context: Context,
    private val messenger: BinaryMessenger,
    private val scope: CoroutineScope,
) : ShakeHostApi, DaemonPart {
    private val flutterApi = ShakeFlutterApi(messenger)
    private val observer = ShakeObserver(context, ::shaken)
    private var isListening = false

    override fun listen(isListening: Boolean) {
        if (isListening == this.isListening) return
        this.isListening = isListening
        if (isListening) observer.start() else observer.stop()
    }

    override fun setUp() = ShakeHostApi.setUp(messenger, this)

    override fun reset() {
        listen(false)
    }

    override fun tearDown() {
        listen(false)
        ShakeHostApi.setUp(messenger, null)
    }

    private fun shaken() {
        if (!isListening) return
        scope.launch {
            try {
                flutterApi.shaken()
            } catch (error: BridgeError) {
                Log.w(TAG, "shake was not delivered: ${error.message}")
            }
        }
    }

    private companion object {
        const val TAG = "DaemonPlugin"
    }
}
