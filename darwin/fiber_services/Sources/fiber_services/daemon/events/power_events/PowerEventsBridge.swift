#if os(macOS)
  import FlutterMacOS

  final class PowerEventsBridge: PowerEventsHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let flutterApi: PowerEventsFlutterApi
    private let observer = PowerEventsObserver()

    private var isListening = false

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      flutterApi = PowerEventsFlutterApi(binaryMessenger: messenger)
    }

    deinit {
      observer.stop()
    }

    func setUp() {
      PowerEventsHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      PowerEventsHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listen(false)
    }

    func listen(isListening: Bool) throws {
      listen(isListening)
    }

    private func listen(_ isListening: Bool) {
      guard isListening != self.isListening else { return }
      self.isListening = isListening
      if isListening {
        observer.start(onWake: { [weak self] in self?.woke() })
      } else {
        observer.stop()
      }
    }

    private func woke() {
      guard isListening else { return }
      let flutterApi = self.flutterApi
      Task { @MainActor in
        try? await flutterApi.woke()
      }
    }
  }
#endif
