#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

public final class FiberServicesPlugin: NSObject, FlutterPlugin {
  private let blackbox: BlackboxPlugin
  private let daemon: DaemonPlugin

  private init(blackbox: BlackboxPlugin, daemon: DaemonPlugin) {
    self.blackbox = blackbox
    self.daemon = daemon
    super.init()
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = FiberServicesPlugin(
      blackbox: BlackboxPlugin.attach(to: registrar),
      daemon: DaemonPlugin.attach(to: registrar)
    )
    registrar.publish(plugin)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    daemon.detach()
    blackbox.detach()
  }
}
