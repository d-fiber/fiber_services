import Foundation

protocol PermissionKindHandler: AnyObject {
  var usageKeys: [String] { get }

  func usageKeys(for request: PermissionRequestMessage) -> [String]

  func read(completion: @escaping (PermissionReading) -> Void)

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void)

  func selectMore(completion: @escaping () -> Void)
}

extension PermissionKindHandler {
  func usageKeys(for request: PermissionRequestMessage) -> [String] { usageKeys }

  func selectMore(completion: @escaping () -> Void) { completion() }
}

struct PermissionReading {
  var status: PermissionStatusMessage
  var isPrecise = false
  var isAlways = false
  var isWriteOnly = false

  static let unavailable = PermissionReading(status: .unavailable)
}

enum UsageKeys {
  static func areDeclared(_ keys: [String]) -> Bool {
    keys.allSatisfy { key in
      let parts = key.split(separator: "/", maxSplits: 1).map(String.init)
      guard let value = Bundle.main.object(forInfoDictionaryKey: parts[0]) else { return false }
      if parts.count == 2 {
        guard let dictionary = value as? [String: Any], let entry = dictionary[parts[1]] as? String else {
          return false
        }
        return !entry.isEmpty
      }
      return !((value as? String)?.isEmpty ?? true)
    }
  }
}
