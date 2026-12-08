#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class StorageBridge: StorageHostApi, BridgePart {
  private let messenger: FlutterBinaryMessenger
  private let observer = StorageObserver()
  private let listener: PartListener<StorageMessage>

  init(messenger: FlutterBinaryMessenger) {
    self.messenger = messenger
    let observer = self.observer
    let flutterApi = StorageFlutterApi(binaryMessenger: messenger)
    listener = PartListener(
      read: observer.current,
      start: observer.start(onChange:),
      stop: observer.stop,
      send: flutterApi.changed(value:)
    )
  }

  func setUp() {
    StorageHostApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  func tearDown() {
    reset()
    StorageHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
  }

  func reset() {
    listener.listen(false)
  }

  func read() throws -> StorageMessage? {
    observer.refresh()
    let storage = observer.current()
    listener.didRead(storage)
    return storage
  }

  func listen(isListening: Bool) throws -> StorageMessage? {
    return listener.listen(isListening)
  }
}
