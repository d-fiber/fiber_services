#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class RegionBridge: RegionHostApi, BridgePart {
  private let messenger: FlutterBinaryMessenger
  private let observer = RegionObserver()
  private let listener: PartListener<RegionMessage>

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    let observer = self.observer
    let flutterApi = RegionFlutterApi(binaryMessenger: messenger)
    listener = PartListener(
      read: observer.current,
      start: observer.start(onChange:),
      stop: observer.stop,
      send: flutterApi.changed(value:)
    )
  }

  func setUp() {
    RegionHostApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  func tearDown() {
    reset()
    RegionHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
  }

  func reset() {
    listener.listen(false)
  }

  func read() throws -> RegionMessage {
    let region = observer.current()
    listener.didRead(region)
    return region
  }

  func listen(isListening: Bool) throws -> RegionMessage? {
    return listener.listen(isListening)
  }
}
