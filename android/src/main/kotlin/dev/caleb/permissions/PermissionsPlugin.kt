package dev.caleb.permissions

import dev.caleb.permissions.bridge.PermissionsHostApi
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel

class PermissionsPlugin : FlutterPlugin, ActivityAware {
    private var scope: CoroutineScope? = null
    private var bridge: PermissionsBridge? = null
    private var binding: ActivityPluginBinding? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val created = CoroutineScope(SupervisorJob() + Dispatchers.Main)
        scope = created
        val bridge = PermissionsBridge(binding.applicationContext, binding.binaryMessenger, created)
        this.bridge = bridge
        PermissionsHostApi.setUp(binding.binaryMessenger, bridge)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        PermissionsHostApi.setUp(binding.binaryMessenger, null)
        bridge?.release()
        bridge = null
        scope?.cancel()
        scope = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        val bridge = bridge ?: return
        this.binding = binding
        binding.addRequestPermissionsResultListener(bridge)
        bridge.activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = onAttachedToActivity(binding)

    override fun onDetachedFromActivity() {
        val bridge = bridge ?: return
        binding?.removeRequestPermissionsResultListener(bridge)
        binding = null
        bridge.activity = null
    }
}
