import Foundation

final class RegionObserver {
  private static let notifications: [NSNotification.Name] = [
    .NSSystemTimeZoneDidChange
  ]

  private var tokens: [NSObjectProtocol] = []

  func current() -> RegionMessage {
    RegionMessage(timeZoneId: TimeZone.current.identifier)
  }

  func start(onChange: @escaping () -> Void) {
    guard tokens.isEmpty else { return }
    tokens = Self.notifications.map { name in
      NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
        NSTimeZone.resetSystemTimeZone()
        onChange()
      }
    }
  }

  func stop() {
    for token in tokens {
      NotificationCenter.default.removeObserver(token)
    }
    tokens = []
  }
}
