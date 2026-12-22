import Foundation

final class EventsHandler: PermissionKindHandler {
  private let isReminders: Bool
  private var store: NSObject?

  init(isReminders: Bool) {
    self.isReminders = isReminders
  }

  private var type: NSObject.Type? { Runtime.type("EKEventStore", in: "EventKit") }

  private static var isModern: Bool {
    if #available(iOS 17.0, macOS 14.0, *) { return true }
    return false
  }

  var usageKeys: [String] {
    if isReminders {
      return [Self.isModern ? "NSRemindersFullAccessUsageDescription" : "NSRemindersUsageDescription"]
    }
    return [Self.isModern ? "NSCalendarsFullAccessUsageDescription" : "NSCalendarsUsageDescription"]
  }

  func usageKeys(for request: PermissionRequestMessage) -> [String] {
    if !isReminders && request.isWriteOnly && Self.isModern {
      return ["NSCalendarsWriteOnlyAccessUsageDescription"]
    }
    return usageKeys
  }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let type,
      let value = Runtime.int(type, "authorizationStatusForEntityType:", integer: isReminders ? 1 : 0)
    else {
      completion(.unavailable)
      return
    }
    switch value {
    case 0: completion(PermissionReading(status: .notDetermined))
    case 1: completion(PermissionReading(status: .restricted))
    case 2: completion(PermissionReading(status: .permanentlyDenied))
    case 4: completion(PermissionReading(status: .granted, isWriteOnly: true))
    default: completion(PermissionReading(status: .granted))
    }
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard let type else {
      completion()
      return
    }
    let created = type.init()
    store = created
    let handler: @convention(block) (Bool, NSError?) -> Void = { [weak self] _, _ in
      DispatchQueue.main.async {
        self?.store = nil
        completion()
      }
    }
    let modern =
      isReminders
      ? "requestFullAccessToRemindersWithCompletion:"
      : request.isWriteOnly
        ? "requestWriteOnlyAccessToEventsWithCompletion:" : "requestFullAccessToEventsWithCompletion:"
    let isSent =
      Runtime.responds(created, to: modern)
      ? Runtime.send(created, modern, Runtime.block(handler))
      : Runtime.send(
        created, "requestAccessToEntityType:completion:", integer: isReminders ? 1 : 0, Runtime.block(handler))
    if !isSent {
      store = nil
      completion()
    }
  }
}
