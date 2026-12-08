#if os(iOS)
  import Flutter

  final class ClockEventsBridge: ClockEventsHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let flutterApi: ClockEventsFlutterApi
    private let observer = ClockEventsObserver()

    private var isListening = false

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      flutterApi = ClockEventsFlutterApi(binaryMessenger: messenger)
    }

    deinit {
      observer.stop()
    }

    func setUp() {
      ClockEventsHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      ClockEventsHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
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
        observer.start { [weak self] in self?.changed() }
      } else {
        observer.stop()
      }
    }

    private func changed() {
      guard isListening else { return }
      let flutterApi = self.flutterApi
      Task { @MainActor in
        try? await flutterApi.changed()
      }
    }
  }
#endif
