#if os(iOS)
  import LocalAuthentication
  import UIKit
  import UserNotifications

  final class AccessObserver {
    private static let notifications: [NSNotification.Name] = [
      UIApplication.didBecomeActiveNotification
    ]

    private var tokens: [NSObjectProtocol] = []
    private var latest: AccessMessage?

    private var onChange: (() -> Void)?

    deinit {
      stop()
    }

    func current() -> AccessMessage? {
      latest
    }

    func read(completion: @escaping (AccessMessage) -> Void) {
      UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
        let notificationsEnabled = Self.isEnabled(settings.authorizationStatus)
        DispatchQueue.main.async {
          let access = AccessMessage(
            notificationsEnabled: notificationsEnabled,
            hasPasscode: LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
          )
          self?.latest = access
          completion(access)
        }
      }
    }

    func start(onChange: @escaping () -> Void) {
      guard self.onChange == nil else { return }
      self.onChange = onChange
      tokens = Self.notifications.map { name in
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) {
          [weak self] _ in
          self?.refresh()
        }
      }
    }

    func stop() {
      for token in tokens {
        NotificationCenter.default.removeObserver(token)
      }
      tokens = []
      onChange = nil
    }

    private func refresh() {
      read { [weak self] _ in
        self?.onChange?()
      }
    }

    private static func isEnabled(_ status: UNAuthorizationStatus) -> Bool {
      switch status {
      case .authorized, .provisional:
        return true
      default:
        if #available(iOS 14.0, *) {
          return status == .ephemeral
        }
        return false
      }
    }
  }
#endif
