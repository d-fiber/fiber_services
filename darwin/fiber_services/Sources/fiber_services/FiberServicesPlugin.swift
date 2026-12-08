#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

public final class FiberServicesPlugin: NSObject, FlutterPlugin {
  private let daemon: DaemonPlugin

  private init(daemon: DaemonPlugin) {
    self.daemon = daemon
    super.init()
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let plugin = FiberServicesPlugin(daemon: DaemonPlugin.attach(to: registrar))
    registrar.publish(plugin)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    daemon.detach()
  }
}
