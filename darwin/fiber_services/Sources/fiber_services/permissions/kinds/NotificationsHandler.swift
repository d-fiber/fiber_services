import Foundation
import UserNotifications

final class NotificationsHandler: PermissionKindHandler {
  let usageKeys: [String] = []

  func read(completion: @escaping (PermissionReading) -> Void) {
    UNUserNotificationCenter.current().getNotificationSettings { settings in
      let reading: PermissionReading
      switch settings.authorizationStatus.rawValue {
      case 0: reading = PermissionReading(status: .notDetermined)
      case 1: reading = PermissionReading(status: .permanentlyDenied)
      case 3: reading = PermissionReading(status: .provisional)
      default: reading = PermissionReading(status: .granted)
      }
      DispatchQueue.main.async { completion(reading) }
    }
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    var options: UNAuthorizationOptions = [.alert, .badge, .sound]
    if request.isProvisional, #available(iOS 12.0, macOS 10.14, *) {
      options.insert(.provisional)
    }
    UNUserNotificationCenter.current().requestAuthorization(options: options) { _, _ in
      DispatchQueue.main.async(execute: completion)
    }
  }
}
