#if os(iOS)
  import Flutter

  final class AudioBridge: AudioHostApi, BridgePart {
    private let messenger: FlutterBinaryMessenger
    private let observer = AudioObserver()
    private let listener: PartListener<AudioMessage>

    init(messenger: FlutterBinaryMessenger) {
      self.messenger = messenger
      let observer = self.observer
      let flutterApi = AudioFlutterApi(binaryMessenger: messenger)
      listener = PartListener(
        read: observer.current,
        start: observer.start(onChange:),
        stop: observer.stop,
        send: flutterApi.changed(value:)
      )
    }

    func setUp() {
      AudioHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    }

    func tearDown() {
      reset()
      AudioHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    }

    func reset() {
      listener.listen(false)
    }

    func read() throws -> AudioMessage? {
      let audio = observer.current()
      listener.didRead(audio)
      return audio
    }

    func listen(isListening: Bool) throws -> AudioMessage? {
      return listener.listen(isListening)
    }
  }
#endif
