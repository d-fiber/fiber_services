#if os(macOS)
  import AppKit

  final class WindowObserver {
    private static let windowNotifications: [NSNotification.Name] = [
      NSWindow.didResizeNotification,
      NSWindow.didMiniaturizeNotification,
      NSWindow.didDeminiaturizeNotification,
      NSWindow.didEnterFullScreenNotification,
      NSWindow.didExitFullScreenNotification,
    ]

    private static let lookupNotifications: [NSNotification.Name] = [
      NSWindow.didBecomeKeyNotification,
      NSWindow.didBecomeMainNotification,
      NSApplication.didFinishLaunchingNotification,
      NSApplication.didBecomeActiveNotification,
    ]

    private let windowProvider: () -> NSWindow?
    private var windowTokens: [NSObjectProtocol] = []
    private var lookupTokens: [NSObjectProtocol] = []

    private var onChange: (() -> Void)?

    init(windowProvider: @escaping () -> NSWindow?) {
      self.windowProvider = windowProvider
    }

    deinit {
      stop()
    }

    func current() -> WindowMessage? {
      windowProvider().map(Self.message(of:))
    }

    func start(onChange: @escaping () -> Void) {
      guard self.onChange == nil else { return }
      self.onChange = onChange
      if !observeWindow() {
        observeLookup()
      }
    }

    func stop() {
      removeObservers(&windowTokens)
      removeObservers(&lookupTokens)
      onChange = nil
    }

    private func observeWindow() -> Bool {
      guard let window = windowProvider() else { return false }
      let center = NotificationCenter.default
      windowTokens = Self.windowNotifications.map { name in
        center.addObserver(forName: name, object: window, queue: .main) { [weak self] _ in
          self?.onChange?()
        }
      }
      windowTokens.append(
        center.addObserver(forName: NSWindow.willCloseNotification, object: window, queue: .main) {
          [weak self] _ in
          self?.windowWillClose()
        })
      windowTokens.append(
        center.addObserver(
          forName: NSApplication.didChangeScreenParametersNotification,
          object: nil,
          queue: .main
        ) { [weak self] _ in
          self?.onChange?()
        })
      return true
    }

    private func observeLookup() {
      lookupTokens = Self.lookupNotifications.map { name in
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) {
          [weak self] _ in
          self?.lookUpWindow()
        }
      }
    }

    private func windowWillClose() {
      guard onChange != nil else { return }
      removeObservers(&windowTokens)
      observeLookup()
      onChange?()
    }

    private func lookUpWindow() {
      guard onChange != nil, observeWindow() else { return }
      removeObservers(&lookupTokens)
      onChange?()
    }

    private func removeObservers(_ tokens: inout [NSObjectProtocol]) {
      for token in tokens {
        NotificationCenter.default.removeObserver(token)
      }
      tokens = []
    }

    private static func message(of window: NSWindow) -> WindowMessage {
      let isFullscreen = window.styleMask.contains(.fullScreen)
      return WindowMessage(
        isMaximized: window.isZoomed && !isFullscreen,
        isFullscreen: isFullscreen,
        isMinimized: window.isMiniaturized
      )
    }
  }
#endif
