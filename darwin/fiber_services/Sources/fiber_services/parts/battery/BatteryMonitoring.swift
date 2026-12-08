#if os(iOS)
  import UIKit

  enum BatteryMonitoring {
    private static var holders = 0
    private static var isEnabledByDaemon = false

    static func acquire() {
      holders += 1
      let device = UIDevice.current
      guard holders == 1, !device.isBatteryMonitoringEnabled else { return }
      device.isBatteryMonitoringEnabled = true
      isEnabledByDaemon = true
    }

    static func release() {
      guard holders > 0 else { return }
      holders -= 1
      guard holders == 0, isEnabledByDaemon else { return }
      isEnabledByDaemon = false
      UIDevice.current.isBatteryMonitoringEnabled = false
    }
  }
#endif
