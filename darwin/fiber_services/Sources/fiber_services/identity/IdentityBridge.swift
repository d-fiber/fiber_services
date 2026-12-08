#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class IdentityBridge: IdentityHostApi, BridgePart {
  private let messenger: FlutterBinaryMessenger

  private lazy var identity = IdentityMessage(
    app: AppMessage.ofMainBundle(),
    hardware: HardwareMessage.ofThisDevice()
  )

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
  }

  func setUp() {
    IdentityHostApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  func tearDown() {
    IdentityHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
  }

  func reset() {}

  func read() throws -> IdentityMessage {
    identity
  }
}
