#if os(iOS)
  import UIKit

  final class HdrObserver {
    private static let notifications: [NSNotification.Name] = [
      UIScreen.didConnectNotification,
      UIScreen.didDisconnectNotification,
      UIScreen.modeDidChangeNotification,
    ]

    private var tokens: [NSObjectProtocol] = []

    func current() -> Bool? {
      guard #available(iOS 16.0, *), let screen = Self.screen() else { return nil }
      return screen.potentialEDRHeadroom > 1
    }

    static func screen() -> UIScreen? {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      let active = scenes.first { $0.activationState == .foregroundActive }
      return (active ?? scenes.first)?.screen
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
