#if os(iOS)
  import Flutter

  final class AccessBridge: AccessHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let observer = AccessObserver()
    private let listener: PartListener<AccessMessage>

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      let observer = self.observer
      let flutterApi = AccessFlutterApi(binaryMessenger: messenger)
      listener = PartListener(
        read: observer.current,
        start: observer.start(onChange:),
        stop: observer.stop,
        send: flutterApi.changed(value:)
      )
    }

    func setUp() {
      AccessHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      AccessHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listener.listen(false)
    }

    func read() async throws -> AccessMessage? {
      let observer = self.observer
      let listener = self.listener
      return await withCheckedContinuation { continuation in
        observer.read { access in
          listener.didRead(access)
          continuation.resume(returning: access)
        }
      }
    }

    func listen(isListening: Bool) throws -> AccessMessage? {
      return listener.listen(isListening)
    }
  }
#endif
