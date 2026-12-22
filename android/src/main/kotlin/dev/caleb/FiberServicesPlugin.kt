package dev.caleb

import dev.caleb.blackbox.BlackboxPlugin
import dev.caleb.daemon.DaemonPlugin
import dev.caleb.jobs.JobsChannel
import io.flutter.embedding.engine.plugins.FlutterPlugin

class FiberServicesPlugin : FlutterPlugin {
    private val daemon = DaemonPlugin()
    private val blackbox = BlackboxPlugin()
    private var jobs: JobsChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        blackbox.onAttachedToEngine(binding)
        daemon.onAttachedToEngine(binding)
        jobs = JobsChannel(binding.applicationContext, binding.binaryMessenger)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        daemon.onDetachedFromEngine(binding)
        blackbox.onDetachedFromEngine(binding)
        jobs?.detach()
        jobs = null
    }
}
