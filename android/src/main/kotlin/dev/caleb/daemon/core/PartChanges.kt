package dev.caleb.daemon.core

import android.util.Log
import dev.caleb.daemon.bridge.BridgeError
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch

internal class PartChanges<T : Any>(
    private val name: String,
    private val scope: CoroutineScope,
    private val read: () -> T?,
    private val send: suspend (T) -> Unit,
) {
    var isListening: Boolean = false
        private set

    var lastSent: T? = null
        private set

    fun start() {
        if (isListening) return
        isListening = true
        lastSent = read()
    }

    fun stop() {
        isListening = false
        lastSent = null
    }

    fun publish() {
        if (!isListening) return
        val value = read() ?: return
        if (value == lastSent) return
        lastSent = value
        scope.launch {
            try {
                send(value)
            } catch (error: BridgeError) {
                Log.w(TAG, "$name changed was not delivered: ${error.message}")
            }
        }
    }

    private companion object {
        const val TAG = "DaemonPlugin"
    }
}
