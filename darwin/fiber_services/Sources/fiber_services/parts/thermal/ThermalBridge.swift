#if os(iOS)
  import Flutter

  final class ThermalBridge: ThermalHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let observer = ThermalObserver()
    private let listener: PartListener<ThermalMessage>

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      let observer = self.observer
      let flutterApi = ThermalFlutterApi(binaryMessenger: messenger)
      listener = PartListener(
        read: { ThermalMessage(state: observer.current()) },
        start: observer.start(onChange:),
        stop: observer.stop,
        send: flutterApi.changed(value:)
      )
    }

    func setUp() {
      ThermalHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      ThermalHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listener.listen(false)
    }

    func read() throws -> ThermalMessage {
      let thermal = ThermalMessage(state: observer.current())
      listener.didRead(thermal)
      return thermal
    }

    func listen(isListening: Bool) throws -> ThermalMessage? {
      return listener.listen(isListening)
    }
  }
#endif
