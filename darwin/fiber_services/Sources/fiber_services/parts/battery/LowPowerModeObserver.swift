import Foundation

final class LowPowerModeObserver {
  private var token: NSObjectProtocol?

  var isEnabled: Bool {
    if #available(macOS 12.0, *) {
      return ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    return false
  }

  func start(onChange: @escaping () -> Void) {
    guard token == nil else { return }
    guard #available(macOS 12.0, *) else { return }
    token = NotificationCenter.default.addObserver(
      forName: .NSProcessInfoPowerStateDidChange,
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
