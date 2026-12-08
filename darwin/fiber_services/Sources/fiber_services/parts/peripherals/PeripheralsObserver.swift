#if os(iOS)
  import Foundation
  import GameController

  final class PeripheralsObserver {
    private var tokens: [NSObjectProtocol] = []

    func current() -> PeripheralsMessage {
      PeripheralsMessage(
        hasKeyboard: Self.hasKeyboard(),
        hasMouse: Self.hasMouse(),
        hasGamepad: !GCController.controllers().isEmpty
      )
    }

    func start(onChange: @escaping () -> Void) {
      guard tokens.isEmpty else { return }
      tokens = Self.notifications().map { name in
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

    private static func notifications() -> [NSNotification.Name] {
      var names: [NSNotification.Name] = [.GCControllerDidConnect, .GCControllerDidDisconnect]
      if #available(iOS 14.0, *) {
        names += [
          .GCKeyboardDidConnect, .GCKeyboardDidDisconnect,
          .GCMouseDidConnect, .GCMouseDidDisconnect,
        ]
      }
      return names
    }

    private static func hasKeyboard() -> Bool {
      guard #available(iOS 14.0, *) else { return false }
      return GCKeyboard.coalesced != nil
    }

    private static func hasMouse() -> Bool {
      guard #available(iOS 14.0, *) else { return false }
      return !GCMouse.mice().isEmpty
    }
  }
#endif
