#if os(iOS)
  import Foundation

  final class ThermalObserver {
    private var token: NSObjectProtocol?

    func current() -> ThermalStateMessage {
      switch ProcessInfo.processInfo.thermalState {
      case .nominal: return .nominal
      case .fair: return .fair
      case .serious: return .serious
      case .critical: return .critical
      @unknown default: return .unknown
      }
    }

    func start(onChange: @escaping () -> Void) {
      guard token == nil else { return }
      token = NotificationCenter.default.addObserver(
        forName: ProcessInfo.thermalStateDidChangeNotification,
        object: nil,
        queue: .main
      ) { _ in onChange() }
    }

    func stop() {
      guard let token = token else { return }
      NotificationCenter.default.removeObserver(token)
      self.token = nil
    }
  }
#endif
