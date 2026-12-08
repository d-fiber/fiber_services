#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class MemoryBridge: MemoryHostApi, BridgePart {
  private let messenger: FlutterBinaryMessenger
  private let observer = MemoryObserver()
  private let listener: PartListener<MemoryMessage>

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    let observer = self.observer
    let flutterApi = MemoryFlutterApi(binaryMessenger: messenger)
    listener = PartListener(
      read: observer.current,
      start: observer.start(onChange:),
      stop: observer.stop,
      send: flutterApi.changed(value:)
    )
  }

  func setUp() {
    MemoryHostApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  func tearDown() {
    reset()
    MemoryHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
  }

  func reset() {
    listener.listen(false)
  }

  func read() throws -> MemoryMessage? {
    let memory = observer.current()
    listener.didRead(memory)
    return memory
  }

  func listen(isListening: Bool) throws -> MemoryMessage? {
    return listener.listen(isListening)
  }
}
