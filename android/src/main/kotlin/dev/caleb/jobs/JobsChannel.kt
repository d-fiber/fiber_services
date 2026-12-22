package dev.caleb.jobs

import android.content.Context
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

internal class JobsChannel(context: Context, messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val context = context.applicationContext
    private val channel = MethodChannel(messenger, NAME)

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val arguments = call.arguments as? Map<*, *>
        when (call.method) {
            "setEntryPoint" -> {
                val library = arguments?.get("library") as? String
                val name = arguments?.get("name") as? String
                if (library == null || name == null) {
                    result.error("invalid", "setEntryPoint needs a library and a name.", null)
                    return
                }
                val diagnostics = arguments?.get("diagnostics") as? String
                WakeSettings(context).saveEntryPoint(WakeSettings.EntryPoint(library, name, diagnostics))
                result.success(null)
            }
            "schedule" -> {
                Wakes.planner(context).apply(WakeRequest.listOf(arguments), System.currentTimeMillis())
                result.success(null)
            }
            "ready" -> {
                WakeHost.ready(channel, arguments?.get("isApp") == true)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun detach() {
        channel.setMethodCallHandler(null)
        WakeHost.forget(channel)
    }

    private companion object {
        const val NAME = "fiber_services/jobs"
    }
}
