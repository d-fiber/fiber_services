#if os(iOS)
  import AVFoundation

  final class AudioObserver {
    private var volumeObservation: NSKeyValueObservation?
    private var routeToken: NSObjectProtocol?

    deinit {
      stop()
    }

    func current() -> AudioMessage? {
      let session = AVAudioSession.sharedInstance()
      return AudioMessage(volume: min(max(Double(session.outputVolume), 0), 1))
    }

    func start(onChange: @escaping () -> Void) {
      guard routeToken == nil else { return }
      let session = AVAudioSession.sharedInstance()
      volumeObservation = session.observe(\.outputVolume) { _, _ in
        DispatchQueue.main.async(execute: onChange)
      }
      routeToken = NotificationCenter.default.addObserver(
        forName: AVAudioSession.routeChangeNotification,
        object: nil,
        queue: .main
      ) { _ in onChange() }
    }

    func stop() {
      volumeObservation?.invalidate()
      volumeObservation = nil
      guard let routeToken = routeToken else { return }
      NotificationCenter.default.removeObserver(routeToken)
      self.routeToken = nil
    }
  }
#endif
