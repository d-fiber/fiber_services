#if os(macOS)
  import FlutterMacOS

  final class CpuBridge: CpuHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let observer = CpuObserver()
    private let listener: PartListener<CpuMessage>

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      let observer = self.observer
      let flutterApi = CpuFlutterApi(binaryMessenger: messenger)
      listener = PartListener(
        read: observer.listened,
        start: observer.start(onChange:),
        stop: observer.stop,
        send: flutterApi.changed(value:)
      )
    }

    func setUp() {
      CpuHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      CpuHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listener.listen(false)
    }

    func read() throws -> CpuMessage? {
      let cpu = observer.current()
      listener.didRead(cpu)
      return cpu
    }

    func listen(isListening: Bool) throws -> CpuMessage? {
      return listener.listen(isListening)
    }
  }
#endif
