import Foundation

final class ForegroundTimer {
  private let interval: TimeInterval
  private let firesOnForeground: Bool
  private let visibility: AppVisibility

  private var timer: Timer?
  private var onFire: (() -> Void)?

  init(
    interval: TimeInterval,
    firesOnForeground: Bool = false,
    visibility: AppVisibility = AppVisibility()
  ) {
    self.interval = interval
    self.firesOnForeground = firesOnForeground
    self.visibility = visibility
  }

  deinit {
    stop()
  }

  var isStarted: Bool {
    onFire != nil
  }

  var isTicking: Bool {
    timer != nil
  }

  func start(onFire: @escaping () -> Void) {
    guard self.onFire == nil else { return }
    self.onFire = onFire
    visibility.start { [weak self] isForeground, _ in
      self?.visibilityDidChange(isForeground)
    }
    if visibility.isForeground {
      schedule()
    }
  }

  func stop() {
    visibility.stop()
    timer?.invalidate()
    timer = nil
    onFire = nil
  }

  private func visibilityDidChange(_ isForeground: Bool) {
    guard onFire != nil else { return }
    if isForeground {
      schedule()
      if firesOnForeground {
        onFire?()
      }
    } else {
      timer?.invalidate()
      timer = nil
    }
  }

  private func schedule() {
    guard timer == nil else { return }
    let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
      self?.onFire?()
    }
    timer.tolerance = interval / 2
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
  }
}
