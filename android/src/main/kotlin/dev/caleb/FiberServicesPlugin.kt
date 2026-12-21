package dev.caleb

import dev.caleb.blackbox.BlackboxPlugin
import dev.caleb.daemon.DaemonPlugin
import io.flutter.embedding.engine.plugins.FlutterPlugin

class FiberServicesPlugin : FlutterPlugin {
    private val daemon = DaemonPlugin()
    private val blackbox = BlackboxPlugin()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        blackbox.onAttachedToEngine(binding)
        daemon.onAttachedToEngine(binding)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        daemon.onDetachedFromEngine(binding)
        blackbox.onDetachedFromEngine(binding)
    }
}
