#if os(iOS)
  import UIKit

  final class BatteryObserver {
    private let lowPowerMode = LowPowerModeObserver()
    private var tokens: [NSObjectProtocol] = []

    private var isMonitoring = false

    deinit {
      stop()
    }

    func current() -> BatteryMessage {
      let device = UIDevice.current
      BatteryMonitoring.acquire()
      defer { BatteryMonitoring.release() }
      return BatteryMessage(
        level: Self.level(of: device),
        state: Self.state(of: device),
        isPowerSaving: lowPowerMode.isEnabled
      )
    }

    func start(onChange: @escaping () -> Void) {
      guard !isMonitoring else { return }
      isMonitoring = true
      BatteryMonitoring.acquire()
      let names = [
        UIDevice.batteryLevelDidChangeNotification,
        UIDevice.batteryStateDidChangeNotification,
      ]
      tokens = names.map { name in
        NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
          onChange()
        }
      }
      lowPowerMode.start(onChange: onChange)
    }

    func stop() {
      guard isMonitoring else { return }
      isMonitoring = false
      for token in tokens {
        NotificationCenter.default.removeObserver(token)
      }
      tokens = []
      BatteryMonitoring.release()
      lowPowerMode.stop()
    }

    private static func level(of device: UIDevice) -> Int64? {
      let level = device.batteryLevel
      guard level >= 0 else { return nil }
      return Int64((level * 100).rounded())
    }

    private static func state(of device: UIDevice) -> BatteryStateMessage {
      switch device.batteryState {
      case .charging: return .charging
      case .unplugged: return .discharging
      case .full: return .full
      case .unknown: return .unknown
      @unknown default: return .unknown
      }
    }
  }
#endif
