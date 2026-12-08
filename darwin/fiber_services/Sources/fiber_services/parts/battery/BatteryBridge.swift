#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class BatteryBridge: BatteryHostApi, BridgePart {
  private let messenger: FlutterBinaryMessenger
  private let observer = BatteryObserver()
  private let listener: PartListener<BatteryMessage>

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    let observer = self.observer
    let flutterApi = BatteryFlutterApi(binaryMessenger: messenger)
    listener = PartListener(
      read: observer.current,
      start: observer.start(onChange:),
      stop: observer.stop,
      send: flutterApi.changed(value:)
    )
  }

  func setUp() {
    BatteryHostApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  func tearDown() {
    reset()
    BatteryHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
  }

  func reset() {
    listener.listen(false)
  }

  func read() throws -> BatteryMessage {
    let battery = observer.current()
    listener.didRead(battery)
    return battery
  }

  func listen(isListening: Bool) throws -> BatteryMessage? {
    return listener.listen(isListening)
  }
}
