import Foundation

#if os(iOS)
  import UIKit
#elseif os(macOS)
  import AppKit
#endif

final class PromptWatcher {
  private var tokens: [NSObjectProtocol] = []
  private var isPromptShown = false
  private var completion: (() -> Void)?

  func watch(delay: TimeInterval = 1.0, completion: @escaping () -> Void) {
    self.completion = completion
    let center = NotificationCenter.default
    #if os(iOS)
      let resign = UIApplication.willResignActiveNotification
      let active = UIApplication.didBecomeActiveNotification
    #elseif os(macOS)
      let resign = NSApplication.didResignActiveNotification
      let active = NSApplication.didBecomeActiveNotification
    #endif
    tokens = [
      center.addObserver(forName: resign, object: nil, queue: .main) { [weak self] _ in self?.isPromptShown = true },
      center.addObserver(forName: active, object: nil, queue: .main) { [weak self] _ in self?.finish() },
    ]
    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
      guard let self, !self.isPromptShown else { return }
      self.finish()
    }
  }

  func finish() {
    for token in tokens {
      NotificationCenter.default.removeObserver(token)
    }
    tokens = []
    let pending = completion
    completion = nil
    pending?()
  }
}
