package dev.caleb.daemon

import dev.caleb.daemon.core.DaemonPart
import dev.caleb.daemon.events.clock_events.ClockEventsBridge
import dev.caleb.daemon.events.shake.ShakeBridge
import dev.caleb.daemon.identity.IdentityBridge
import dev.caleb.daemon.lifecycle.LifecycleBridge
import dev.caleb.daemon.parts.access.AccessBridge
import dev.caleb.daemon.parts.audio.AudioBridge
import dev.caleb.daemon.parts.battery.BatteryBridge
import dev.caleb.daemon.parts.data_saver.DataSaverBridge
import dev.caleb.daemon.parts.hdr.HdrBridge
import dev.caleb.daemon.parts.memory.MemoryBridge
import dev.caleb.daemon.parts.network.NetworkBridge
import dev.caleb.daemon.parts.peripherals.PeripheralsBridge
import dev.caleb.daemon.parts.region.RegionBridge
import dev.caleb.daemon.parts.storage.StorageBridge
import dev.caleb.daemon.parts.thermal.ThermalBridge
import io.flutter.embedding.engine.plugins.FlutterPlugin
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel

class DaemonPlugin : FlutterPlugin {
    private var scope: CoroutineScope? = null
    private var parts: List<DaemonPart> = emptyList()
    private var lifecycle: LifecycleBridge? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val context = binding.applicationContext
        val messenger = binding.binaryMessenger
        val created = CoroutineScope(SupervisorJob() + Dispatchers.Main)
        scope = created
        parts = listOf(
            NetworkBridge(context, messenger, created),
            BatteryBridge(context, messenger, created),
            StorageBridge(context, messenger, created),
            ThermalBridge(context, messenger, created),
            IdentityBridge(context, messenger),
            AudioBridge(context, messenger, created),
            MemoryBridge(context, messenger, created),
            DataSaverBridge(context, messenger, created),
            RegionBridge(context, messenger, created),
            HdrBridge(context, messenger, created),
            PeripheralsBridge(context, messenger, created),
            ShakeBridge(context, messenger, created),
            AccessBridge(context, messenger, created),
            ClockEventsBridge(context, messenger, created),
        )
        parts.forEach(DaemonPart::setUp)
        lifecycle = LifecycleBridge(messenger, ::resetParts).also(LifecycleBridge::setUp)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        lifecycle?.tearDown()
        lifecycle = null
        parts.forEach(DaemonPart::tearDown)
        parts = emptyList()
        scope?.cancel()
        scope = null
    }

    private fun resetParts() {
        parts.forEach(DaemonPart::reset)
    }
}
