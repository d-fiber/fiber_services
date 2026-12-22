#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

public final class FiberServicesPlugin: NSObject, FlutterPlugin {
  private let blackbox: BlackboxPlugin
  private let daemon: DaemonPlugin
  private let permissions: PermissionsBridge

  private init(blackbox: BlackboxPlugin, daemon: DaemonPlugin, permissions: PermissionsBridge) {
    self.blackbox = blackbox
    self.daemon = daemon
    self.permissions = permissions
    super.init()
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = FiberServicesPlugin(
      blackbox: BlackboxPlugin.attach(to: registrar),
      daemon: DaemonPlugin.attach(to: registrar),
      permissions: Self.permissions(of: registrar)
    )
    registrar.publish(plugin)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    permissions.tearDown()
    daemon.detach()
    blackbox.detach()
  }

  private static func permissions(of registrar: FlutterPluginRegistrar) -> PermissionsBridge {
    #if os(iOS)
      let bridge = PermissionsBridge(messenger: registrar.messenger())
    #else
      let bridge = PermissionsBridge(messenger: registrar.messenger)
    #endif
    bridge.setUp()
    return bridge
  }
}
