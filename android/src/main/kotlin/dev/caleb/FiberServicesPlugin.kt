package dev.caleb

import dev.caleb.daemon.DaemonPlugin
import io.flutter.embedding.engine.plugins.FlutterPlugin

class FiberServicesPlugin : FlutterPlugin {
    private val daemon = DaemonPlugin()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        daemon.onAttachedToEngine(binding)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        daemon.onDetachedFromEngine(binding)
    }
}
