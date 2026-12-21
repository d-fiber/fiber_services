#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class BlackboxPlugin: CrashHostApi {
  private let messenger: FlutterBinaryMessenger

  private init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  static func attach(to registrar: FlutterPluginRegistrar) -> BlackboxPlugin {
    #if os(iOS)
      let messenger = registrar.messenger()
    #else
      let messenger = registrar.messenger
    #endif
    CrashFile.install()
    let plugin = BlackboxPlugin(messenger: messenger)
    CrashHostApiSetup.setUp(binaryMessenger: messenger, api: plugin)
    return plugin
  }

  func detach() {
    CrashHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
  }

  func takePending() throws -> String? {
    CrashFile.takePending()
  }

  func keepContext(context: String) throws {
    CrashFile.keepContext(context)
  }
}
