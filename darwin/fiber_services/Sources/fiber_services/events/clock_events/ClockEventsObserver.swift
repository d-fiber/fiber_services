#if os(iOS)
  import UIKit

  final class ClockEventsObserver {
    private static let notifications: [NSNotification.Name] = [
      .NSSystemClockDidChange,
      .NSSystemTimeZoneDidChange,
      UIApplication.significantTimeChangeNotification,
    ]

    private var tokens: [NSObjectProtocol] = []

    deinit {
      stop()
    }

    func start(onChange: @escaping () -> Void) {
      guard tokens.isEmpty else { return }
      tokens = Self.notifications.map { name in
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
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
#endif
