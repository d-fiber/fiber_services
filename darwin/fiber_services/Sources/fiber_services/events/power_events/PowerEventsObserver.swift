#if os(macOS)
  import AppKit

  final class PowerEventsObserver {
    private var tokens: [NSObjectProtocol] = []

    deinit {
      stop()
    }

    func start(onWake: @escaping () -> Void) {
      guard tokens.isEmpty else { return }
      let center = NSWorkspace.shared.notificationCenter
      tokens = [
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) {
          _ in onWake()
        },
      ]
    }

    func stop() {
      for token in tokens {
        NSWorkspace.shared.notificationCenter.removeObserver(token)
      }
      tokens = []
    }
  }
#endif
