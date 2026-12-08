#if os(macOS)
  import Foundation
  import IOKit.ps

  final class BatteryObserver {
    private let lowPowerMode = LowPowerModeObserver()
    private var runLoopSource: CFRunLoopSource?

    private var onChange: (() -> Void)?

    deinit {
      stop()
    }

    func current() -> BatteryMessage {
      let isPowerSaving = lowPowerMode.isEnabled
      guard let battery = Self.internalBattery() else {
        return BatteryMessage(level: nil, state: .noBattery, isPowerSaving: isPowerSaving)
      }
      return BatteryMessage(
        level: Self.level(of: battery),
        state: Self.state(of: battery),
        isPowerSaving: isPowerSaving
      )
    }

    func start(onChange: @escaping () -> Void) {
      guard self.onChange == nil else { return }
      self.onChange = onChange
      lowPowerMode.start(onChange: onChange)
      let context = Unmanaged.passUnretained(self).toOpaque()
      let callback: IOPowerSourceCallbackType = { context in
        BatteryObserver.observer(from: context)?.onChange?()
      }
      guard let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue()
      else { return }
      CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
      runLoopSource = source
    }

    func stop() {
      if let source = runLoopSource {
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFRunLoopSourceInvalidate(source)
      }
      runLoopSource = nil
      onChange = nil
      lowPowerMode.stop()
    }

    private static func observer(from context: UnsafeMutableRawPointer?) -> BatteryObserver? {
      guard let context = context else { return nil }
      return Unmanaged<BatteryObserver>.fromOpaque(context).takeUnretainedValue()
    }

    private static func internalBattery() -> [String: Any]? {
      guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
        let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
      else { return nil }
      for source in sources {
        guard
          let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue()
            as? [String: Any]
        else { continue }
        let isInternalBattery = description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType
        let isPresent = description[kIOPSIsPresentKey] as? Bool ?? true
        if isInternalBattery && isPresent { return description }
      }
      return nil
    }

    static func level(of battery: [String: Any]) -> Int64? {
      guard let current = battery[kIOPSCurrentCapacityKey] as? Int,
        let maximum = battery[kIOPSMaxCapacityKey] as? Int,
        maximum > 0
      else { return nil }
      let percent = (Double(current) * 100 / Double(maximum)).rounded()
      return Int64(min(max(percent, 0), 100))
    }

    static func state(of battery: [String: Any]) -> BatteryStateMessage {
      if battery[kIOPSIsChargingKey] as? Bool == true { return .charging }
      let powerSource = battery[kIOPSPowerSourceStateKey] as? String
      if powerSource == kIOPSBatteryPowerValue { return .discharging }
      if battery[kIOPSIsChargedKey] as? Bool == true { return .full }
      if powerSource == kIOPSACPowerValue {
        return level(of: battery).map { $0 >= 100 } == true ? .full : .notCharging
      }
      return .unknown
    }
  }
#endif
