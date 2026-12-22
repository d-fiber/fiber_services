#if os(iOS)
  import Foundation
  import Network
  import UIKit

  enum WakeConditions {
    static let lowBatteryLevel: Float = 0.15
    static let lowStoragePercent: Int64 = 5

    static func mask(
      isOnline: Bool,
      isExpensive: Bool,
      isConstrained: Bool,
      isCharging: Bool,
      batteryLevel: Float,
      freeBytes: Int64,
      totalBytes: Int64
    ) -> Int {
      var mask = 0
      if isOnline { mask |= WakeRequirement.network }
      if isOnline && !isExpensive && !isConstrained { mask |= WakeRequirement.unmeteredNetwork }
      if isCharging { mask |= WakeRequirement.charging }
      if isCharging || batteryLevel < 0 || batteryLevel > lowBatteryLevel { mask |= WakeRequirement.batteryNotLow }
      if totalBytes <= 0 || freeBytes * 100 > totalBytes * lowStoragePercent { mask |= WakeRequirement.storageNotLow }
      return mask
    }

    static func read(_ completion: @escaping (Int) -> Void) {
      let monitor = NWPathMonitor()
      let queue = DispatchQueue(label: "fiber_services.jobs.conditions")
      var isDone = false
      let finish: (NWPath?) -> Void = { path in
        DispatchQueue.main.async {
          guard !isDone else { return }
          isDone = true
          monitor.cancel()
          let device = UIDevice.current
          device.isBatteryMonitoringEnabled = true
          let storage = try? URL(fileURLWithPath: NSHomeDirectory()).resourceValues(forKeys: [
            .volumeAvailableCapacityForImportantUsageKey, .volumeTotalCapacityKey,
          ])
          completion(
            mask(
              isOnline: path?.status == .satisfied,
              isExpensive: path?.isExpensive ?? true,
              isConstrained: path?.isConstrained ?? true,
              isCharging: device.batteryState == .charging || device.batteryState == .full,
              batteryLevel: device.batteryLevel,
              freeBytes: storage?.volumeAvailableCapacityForImportantUsage ?? 0,
              totalBytes: Int64(storage?.volumeTotalCapacity ?? 0)
            ))
        }
      }
      monitor.pathUpdateHandler = { path in finish(path) }
      monitor.start(queue: queue)
      queue.asyncAfter(deadline: .now() + 1) { finish(nil) }
    }
  }
#endif
