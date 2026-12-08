package dev.caleb.daemon.core

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build

internal class SystemBroadcasts(
    private val context: Context,
    private val actions: List<String>,
    private val onReceive: (Intent) -> Unit,
) {
    private var receiver: BroadcastReceiver? = null

    fun start() {
        if (receiver != null) return
        val created = Receiver()
        val filter = IntentFilter().apply { actions.forEach(::addAction) }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.registerReceiver(created, filter, Context.RECEIVER_NOT_EXPORTED)
            } else {
                context.registerReceiver(created, filter)
            }
            receiver = created
        } catch (error: RuntimeException) {
        }
    }

    fun stop() {
        val registered = receiver ?: return
        receiver = null
        try {
            context.unregisterReceiver(registered)
        } catch (error: IllegalArgumentException) {
        }
    }

    private inner class Receiver : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            if (receiver !== this) return
            this@SystemBroadcasts.onReceive(intent)
        }
    }
}
