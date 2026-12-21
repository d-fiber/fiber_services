package dev.caleb.blackbox

import dev.caleb.blackbox.bridge.CrashHostApi
import io.flutter.embedding.engine.plugins.FlutterPlugin

class BlackboxPlugin : FlutterPlugin, CrashHostApi {
    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        CrashFile.install(binding.applicationContext.filesDir)
        CrashHostApi.setUp(binding.binaryMessenger, this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        CrashHostApi.setUp(binding.binaryMessenger, null)
    }

    override fun takePending(): String? = CrashFile.takePending()

    override fun keepContext(context: String) = CrashFile.keepContext(context)
}
