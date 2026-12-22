package dev.caleb

import dev.caleb.blackbox.BlackboxPlugin
import dev.caleb.daemon.DaemonPlugin
import dev.caleb.permissions.PermissionsPlugin
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

class FiberServicesPlugin : FlutterPlugin, ActivityAware {
    private val daemon = DaemonPlugin()
    private val blackbox = BlackboxPlugin()
    private val permissions = PermissionsPlugin()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        blackbox.onAttachedToEngine(binding)
        daemon.onAttachedToEngine(binding)
        permissions.onAttachedToEngine(binding)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        permissions.onDetachedFromEngine(binding)
        daemon.onDetachedFromEngine(binding)
        blackbox.onDetachedFromEngine(binding)
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) = permissions.onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = permissions.onDetachedFromActivityForConfigChanges()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        permissions.onReattachedToActivityForConfigChanges(binding)

    override fun onDetachedFromActivity() = permissions.onDetachedFromActivity()
}
