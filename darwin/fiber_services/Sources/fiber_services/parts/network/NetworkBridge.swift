#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#endif

final class NetworkBridge: NetworkHostApi, BridgePart {
  private let messenger: FlutterBinaryMessenger
  private let observer: InternetObserver
  private let listener: PartListener<NetworkMessage>

  init(messenger: FlutterBinaryMessenger, observer: InternetObserver = InternetObserver()) {
    self.messenger = messenger
    self.observer = observer
    let flutterApi = NetworkFlutterApi(binaryMessenger: messenger)
    listener = PartListener(
      read: observer.current,
      start: observer.start(onChange:),
      stop: observer.stop,
      send: flutterApi.changed(value:)
    )
  }

  func setUp() {
    NetworkHostApiSetup.setUp(binaryMessenger: messenger, api: self)
  }

  func tearDown() {
    reset()
    NetworkHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
  }

  func reset() {
    listener.listen(false)
    observer.reset()
  }

  func read() throws -> NetworkMessage {
    let network = observer.read()
    listener.didRead(network)
    return network
  }

  func listen(isListening: Bool) throws -> NetworkMessage? {
    return listener.listen(isListening)
  }

  func setProbeUrl(url: String?) throws {
    observer.setProbeUrl(url)
  }

  func revalidate() async throws -> NetworkMessage {
    let observer = self.observer
    return await withCheckedContinuation { continuation in
      DispatchQueue.main.async {
        observer.revalidate { network in
          continuation.resume(returning: network)
        }
      }
    }
  }

  func confirm() throws {
    observer.confirm()
  }
}
