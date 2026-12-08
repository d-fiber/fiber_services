#if os(iOS)
  import Flutter

  final class PeripheralsBridge: PeripheralsHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let observer = PeripheralsObserver()
    private let listener: PartListener<PeripheralsMessage>

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      let observer = self.observer
      let flutterApi = PeripheralsFlutterApi(binaryMessenger: messenger)
      listener = PartListener(
        read: observer.current,
        start: observer.start(onChange:),
        stop: observer.stop,
        send: flutterApi.changed(value:)
      )
    }

    func setUp() {
      PeripheralsHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      PeripheralsHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listener.listen(false)
    }

    func read() throws -> PeripheralsMessage {
      let peripherals = observer.current()
      listener.didRead(peripherals)
      return peripherals
    }

    func listen(isListening: Bool) throws -> PeripheralsMessage? {
      return listener.listen(isListening)
    }
  }
#endif
