#if os(iOS)
  import Foundation

  struct WakeRequest: Equatable {
    let mask: Int
    let at: Date
    let isExpedited: Bool

    static func list(from plan: Any?) -> [WakeRequest] {
      guard let plan = plan as? [String: Any], let wakes = plan["wakes"] as? [Any] else { return [] }
      return wakes.compactMap { wake in
        guard let message = wake as? [String: Any],
          let mask = (message["mask"] as? NSNumber)?.intValue,
          let at = (message["at"] as? NSNumber)?.int64Value
        else { return nil }
        return WakeRequest(
          mask: mask,
          at: Date(timeIntervalSince1970: TimeInterval(at) / 1000),
          isExpedited: message["isExpedited"] as? Bool ?? false
        )
      }
    }

    var message: [String: Any] {
      ["mask": mask, "at": Int64((at.timeIntervalSince1970 * 1000).rounded()), "isExpedited": isExpedited]
    }
  }

  enum WakeRequirement {
    static let network = 1
    static let unmeteredNetwork = 2
    static let charging = 4
    static let batteryNotLow = 8
    static let storageNotLow = 16

    static func has(_ mask: Int, _ requirement: Int) -> Bool {
      mask & requirement != 0
    }
  }
#endif
