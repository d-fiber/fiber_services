#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class LifecycleBridge: LifecycleHostApi, BridgePart {
  private let messenger: FlutterBinaryMessenger
  private let network: NetworkObserver
  private let parts: () -> [BridgePart]

  init(
    messenger: FlutterBinaryMessenger,
    network: NetworkObserver = .shared,
    parts: @escaping () -> [BridgePart]
  ) {
    self.messenger = messenger
    self.network = network
    self.parts = parts
  }

  func setUp() {
    LifecycleHostApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  func tearDown() {
    LifecycleHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
  }

  func reset() {
    for part in parts() where part !== self {
      part.reset()
    }
    network.reset()
  }
}
