package dev.caleb

import dev.caleb.daemon.DaemonPlugin
import dev.caleb.jobs.JobsChannel
import io.flutter.embedding.engine.plugins.FlutterPlugin

class FiberServicesPlugin : FlutterPlugin {
    private val daemon = DaemonPlugin()
    private var jobs: JobsChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        daemon.onAttachedToEngine(binding)
        jobs = JobsChannel(binding.applicationContext, binding.binaryMessenger)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        daemon.onDetachedFromEngine(binding)
        jobs?.detach()
        jobs = null
    }
}
