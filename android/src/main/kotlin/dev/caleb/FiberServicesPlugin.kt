package dev.caleb

import dev.caleb.blackbox.BlackboxPlugin
import dev.caleb.daemon.DaemonPlugin
import dev.caleb.jobs.JobsChannel
import dev.caleb.permissions.PermissionsPlugin
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

class FiberServicesPlugin : FlutterPlugin, ActivityAware {
    private val daemon = DaemonPlugin()
    private val blackbox = BlackboxPlugin()
    private val permissions = PermissionsPlugin()
    private var jobs: JobsChannel? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        blackbox.onAttachedToEngine(binding)
        daemon.onAttachedToEngine(binding)
        permissions.onAttachedToEngine(binding)
        jobs = JobsChannel(binding.applicationContext, binding.binaryMessenger)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        permissions.onDetachedFromEngine(binding)
        daemon.onDetachedFromEngine(binding)
        blackbox.onDetachedFromEngine(binding)
        jobs?.detach()
        jobs = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) = permissions.onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = permissions.onDetachedFromActivityForConfigChanges()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        permissions.onReattachedToActivityForConfigChanges(binding)

    override fun onDetachedFromActivity() = permissions.onDetachedFromActivity()
}
