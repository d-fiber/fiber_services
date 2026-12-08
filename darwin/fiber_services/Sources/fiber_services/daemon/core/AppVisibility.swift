import Foundation

#if os(iOS)
  import UIKit
#elseif os(macOS)
  import AppKit
#endif

final class AppVisibility {
  private let clock: () -> TimeInterval
  private let isSystemForeground: () -> Bool

  private var tokens: [(center: NotificationCenter, token: NSObjectProtocol)] = []
  private var hiddenSince: TimeInterval?
  private var isAsleep = false
  private var onChange: ((_ isForeground: Bool, _ hiddenFor: TimeInterval) -> Void)?

  private(set) var isForeground = true

  init(
    clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
    isSystemForeground: @escaping () -> Bool = AppVisibility.systemForeground
  ) {
    self.clock = clock
    self.isSystemForeground = isSystemForeground
  }

  deinit {
    stop()
  }

  var isStarted: Bool {
    onChange != nil
  }

  func start(onChange: @escaping (_ isForeground: Bool, _ hiddenFor: TimeInterval) -> Void) {
    guard self.onChange == nil else { return }
    self.onChange = onChange
    isAsleep = false
    isForeground = isSystemForeground()
    hiddenSince = isForeground ? nil : clock()
    observe()
  }

  func stop() {
    for (center, token) in tokens {
      center.removeObserver(token)
    }
    tokens = []
    onChange = nil
  }

  func update(isForeground: Bool) {
    guard isForeground != self.isForeground else { return }
    self.isForeground = isForeground
    if isForeground {
      let hiddenFor = hiddenSince.map { clock() - $0 } ?? 0
      hiddenSince = nil
      onChange?(true, hiddenFor)
    } else {
      hiddenSince = clock()
      onChange?(false, 0)
    }
  }

  private func observe() {
    #if os(iOS)
      add(UIApplication.didEnterBackgroundNotification, on: .default) { $0.update(isForeground: false) }
      add(UIApplication.willEnterForegroundNotification, on: .default) { $0.update(isForeground: true) }
    #elseif os(macOS)
      add(NSApplication.didChangeOcclusionStateNotification, on: .default) { $0.refresh() }
      add(NSApplication.didHideNotification, on: .default) { $0.refresh() }
      add(NSApplication.didUnhideNotification, on: .default) { $0.refresh() }
      let workspace = NSWorkspace.shared.notificationCenter
      add(NSWorkspace.willSleepNotification, on: workspace) { visibility in
        visibility.isAsleep = true
        visibility.refresh()
      }
      add(NSWorkspace.didWakeNotification, on: workspace) { visibility in
        visibility.isAsleep = false
        visibility.refresh()
      }
    #endif
  }

  private func refresh() {
    update(isForeground: !isAsleep && isSystemForeground())
  }

  private func add(
    _ name: Notification.Name,
    on center: NotificationCenter,
    handler: @escaping (AppVisibility) -> Void
  ) {
    let token = center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
      guard let self = self, self.onChange != nil else { return }
      handler(self)
    }
    tokens.append((center, token))
  }

  static func systemForeground() -> Bool {
    #if os(iOS)
      return UIApplication.shared.applicationState != .background
    #elseif os(macOS)
      guard let application = NSApp else { return true }
      if !hasShownWindow, application.windows.contains(where: { $0.isVisible }) {
        hasShownWindow = true
      }
      return isForeground(
        isRegularApp: application.activationPolicy() == .regular,
        hasShownWindow: hasShownWindow,
        isHidden: application.isHidden,
        isVisible: application.occlusionState.contains(.visible)
      )
    #endif
  }

  #if os(macOS)
    private static var hasShownWindow = false

    static func isForeground(
      isRegularApp: Bool,
      hasShownWindow: Bool,
      isHidden: Bool,
      isVisible: Bool
    ) -> Bool {
      guard isRegularApp, hasShownWindow else { return true }
      return !isHidden && isVisible
    }
  #endif
}
