#if os(iOS)
  import Flutter

  final class HdrBridge: HdrHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let observer = HdrObserver()
    private let listener: PartListener<Bool>

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      let observer = self.observer
      let flutterApi = HdrFlutterApi(binaryMessenger: messenger)
      listener = PartListener(
        read: observer.current,
        start: observer.start(onChange:),
        stop: observer.stop,
        send: flutterApi.changed(value:)
      )
    }

    func setUp() {
      HdrHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      HdrHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listener.listen(false)
    }

    func read() throws -> Bool? {
      let isHdr = observer.current()
      listener.didRead(isHdr)
      return isHdr
    }

    func listen(isListening: Bool) throws -> Bool? {
      return listener.listen(isListening)
    }
  }
#endif
