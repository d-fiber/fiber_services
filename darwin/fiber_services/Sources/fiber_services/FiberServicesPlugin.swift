#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

public final class FiberServicesPlugin: NSObject, FlutterPlugin {
  private let blackbox: BlackboxPlugin
  private let daemon: DaemonPlugin
  #if os(iOS)
    private let jobs: JobsChannel
  #endif

  #if os(iOS)
    private init(blackbox: BlackboxPlugin, daemon: DaemonPlugin, jobs: JobsChannel) {
      self.blackbox = blackbox
      self.daemon = daemon
      self.jobs = jobs
      super.init()
    }
  #else
    private init(blackbox: BlackboxPlugin, daemon: DaemonPlugin) {
      self.blackbox = blackbox
      self.daemon = daemon
      super.init()
    }
  #endif

  public static func register(with registrar: FlutterPluginRegistrar) {
    #if os(iOS)
      let plugin = FiberServicesPlugin(
        blackbox: BlackboxPlugin.attach(to: registrar),
        daemon: DaemonPlugin.attach(to: registrar),
        jobs: JobsChannel(messenger: registrar.messenger())
      )
    #else
      let plugin = FiberServicesPlugin(
        blackbox: BlackboxPlugin.attach(to: registrar),
        daemon: DaemonPlugin.attach(to: registrar)
      )
    #endif
    registrar.publish(plugin)
  }

  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    daemon.detach()
    blackbox.detach()
    #if os(iOS)
      jobs.detach()
    #endif
  }

  #if os(iOS)
    public static func registerBackgroundJobs(_ registerPlugins: @escaping (FlutterEngine) -> Void) {
      WakeHost.shared.registerTasks(registerPlugins: registerPlugins)
    }
  #endif
}
