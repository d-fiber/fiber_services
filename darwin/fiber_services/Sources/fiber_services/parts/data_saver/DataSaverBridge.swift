#if os(iOS)
  import Flutter

  final class DataSaverBridge: DataSaverHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let observer = DataSaverObserver()
    private let listener: PartListener<Bool>

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      let observer = self.observer
      let flutterApi = DataSaverFlutterApi(binaryMessenger: messenger)
      listener = PartListener(
        read: observer.current,
        start: observer.start(onChange:),
        stop: observer.stop,
        send: flutterApi.changed(value:)
      )
    }

    func setUp() {
      DataSaverHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      DataSaverHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listener.listen(false)
    }

    func read() throws -> Bool? {
      let isDataSaver = observer.current()
      listener.didRead(isDataSaver)
      return isDataSaver
    }

    func listen(isListening: Bool) throws -> Bool? {
      return listener.listen(isListening)
    }
  }
#endif
