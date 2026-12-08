#if os(iOS)
  import Flutter

  final class ShakeBridge: ShakeHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let flutterApi: ShakeFlutterApi
    private let observer = ShakeObserver()

    private var isListening = false

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      flutterApi = ShakeFlutterApi(binaryMessenger: messenger)
    }

    deinit {
      observer.stop()
    }

    func setUp() {
      ShakeHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      ShakeHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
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
        observer.start { [weak self] in self?.shaken() }
      } else {
        observer.stop()
      }
    }

    private func shaken() {
      guard isListening else { return }
      let flutterApi = self.flutterApi
      Task { @MainActor in
        try? await flutterApi.shaken()
      }
    }
  }
#endif
