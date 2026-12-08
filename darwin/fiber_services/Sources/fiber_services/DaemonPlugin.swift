#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

public final class DaemonPlugin: NSObject, FlutterPlugin {
  private let parts: [BridgePart]

  private init(registrar: FlutterPluginRegistrar) {
    let messenger = Self.messenger(of: registrar)
    let bridges: [BridgePart]
    #if os(iOS)
      bridges = [
        NetworkBridge(messenger: messenger),
        BatteryBridge(messenger: messenger),
        StorageBridge(messenger: messenger),
        MemoryBridge(messenger: messenger),
        PeripheralsBridge(messenger: messenger),
        RegionBridge(messenger: messenger),
        IdentityBridge(messenger: messenger),
        ThermalBridge(messenger: messenger),
        AudioBridge(messenger: messenger),
        DataSaverBridge(messenger: messenger),
        HdrBridge(messenger: messenger),
        ShakeBridge(messenger: messenger),
        AccessBridge(messenger: messenger),
        ClockEventsBridge(messenger: messenger),
      ]
    #elseif os(macOS)
      bridges = [
        NetworkBridge(messenger: messenger),
        BatteryBridge(messenger: messenger),
        StorageBridge(messenger: messenger),
        MemoryBridge(messenger: messenger),
        RegionBridge(messenger: messenger),
        IdentityBridge(messenger: messenger),
        WindowBridge(messenger: messenger, registrar: registrar),
        CpuBridge(messenger: messenger),
        PowerEventsBridge(messenger: messenger),
      ]
    #endif
    parts = bridges + [LifecycleBridge(messenger: messenger, parts: { bridges })]
    super.init()
  }

  deinit {
    for part in parts {
      part.reset()
    }
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = DaemonPlugin(registrar: registrar)
    for part in plugin.parts {
      part.setUp()
    }
    registrar.publish(plugin)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    for part in parts {
      part.tearDown()
    }
  }

  private static func messenger(of registrar: FlutterPluginRegistrar) -> FlutterBinaryMessenger {
    #if os(iOS)
      return registrar.messenger()
    #else
      return registrar.messenger
    #endif
  }
}
