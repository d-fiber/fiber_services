#if os(macOS)
  import FlutterMacOS

  final class WindowBridge: WindowHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let observer: WindowObserver
    private let listener: PartListener<WindowMessage>

    init(messenger: FlutterBinaryMessenger, registrar: FlutterPluginRegistrar) {
      self.messenger = messenger
      let observer = WindowObserver { [weak registrar] in registrar?.view?.window }
      let flutterApi = WindowFlutterApi(binaryMessenger: messenger)
      self.observer = observer
      listener = PartListener(
        read: observer.current,
        start: observer.start(onChange:),
        stop: observer.stop,
        send: flutterApi.changed(value:)
      )
    }

    func setUp() {
      WindowHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      WindowHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listener.listen(false)
    }

    func read() throws -> WindowMessage? {
      let window = observer.current()
      listener.didRead(window)
      return window
    }

    func listen(isListening: Bool) throws -> WindowMessage? {
      return listener.listen(isListening)
    }
  }
#endif
