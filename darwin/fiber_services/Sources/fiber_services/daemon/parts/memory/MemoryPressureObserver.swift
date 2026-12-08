import Foundation

#if os(iOS)
  import UIKit
#endif

final class MemoryPressureObserver {
  static let defaultWarningLifetime: TimeInterval = 30

  private let warningLifetime: TimeInterval

  private var source: DispatchSourceMemoryPressure?
  private var sourceLevel: MemoryPressureMessage?
  private var isWarned = false
  private var warningExpiry: DispatchWorkItem?
  private var warningToken: NSObjectProtocol?
  private var onChange: (() -> Void)?

  init(warningLifetime: TimeInterval = MemoryPressureObserver.defaultWarningLifetime) {
    self.warningLifetime = warningLifetime
  }

  deinit {
    stop()
  }

  var isStarted: Bool {
    onChange != nil
  }

  func current() -> MemoryPressureMessage? {
    let level = isStarted ? sourceLevel ?? Self.systemLevel() ?? MemoryPressureMessage.normal : Self.systemLevel()
    guard isWarned else { return level }
    return level == .critical ? .critical : .warning
  }

  func start(onChange: @escaping () -> Void) {
    guard self.onChange == nil else { return }
    self.onChange = onChange
    let source = DispatchSource.makeMemoryPressureSource(
      eventMask: [.normal, .warning, .critical],
      queue: .main
    )
    source.setEventHandler { [weak self, weak source] in
      guard let self = self, let source = source else { return }
      self.receive(source.data)
    }
    source.resume()
    self.source = source
    #if os(iOS)
      warningToken = NotificationCenter.default.addObserver(
        forName: UIApplication.didReceiveMemoryWarningNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in self?.receiveWarning() }
    #endif
  }

  func stop() {
    source?.cancel()
    source = nil
    sourceLevel = nil
    if let warningToken = warningToken {
      NotificationCenter.default.removeObserver(warningToken)
    }
    warningToken = nil
    warningExpiry?.cancel()
    warningExpiry = nil
    isWarned = false
    onChange = nil
  }

  func receive(_ event: DispatchSource.MemoryPressureEvent) {
    guard onChange != nil, let level = Self.pressure(of: event) else { return }
    sourceLevel = level
    onChange?()
  }

  func receiveWarning() {
    guard onChange != nil else { return }
    isWarned = true
    warningExpiry?.cancel()
    let warningExpiry = DispatchWorkItem { [weak self] in
      guard let self = self, self.onChange != nil else { return }
      self.isWarned = false
      self.warningExpiry = nil
      self.onChange?()
    }
    self.warningExpiry = warningExpiry
    DispatchQueue.main.asyncAfter(deadline: .now() + warningLifetime, execute: warningExpiry)
    onChange?()
  }

  static func pressure(of event: DispatchSource.MemoryPressureEvent) -> MemoryPressureMessage? {
    if event.contains(.critical) { return .critical }
    if event.contains(.warning) { return .warning }
    if event.contains(.normal) { return .normal }
    return nil
  }

  static func pressure(ofSystemLevel level: Int32) -> MemoryPressureMessage? {
    switch level {
    case 1: return .normal
    case 2: return .warning
    case 4: return .critical
    default: return nil
    }
  }

  static func systemLevel() -> MemoryPressureMessage? {
    var level: Int32 = 0
    var size = MemoryLayout<Int32>.size
    guard sysctlbyname("kern.memorystatus_vm_pressure_level", &level, &size, nil, 0) == 0 else {
      return nil
    }
    return pressure(ofSystemLevel: level)
  }
}
