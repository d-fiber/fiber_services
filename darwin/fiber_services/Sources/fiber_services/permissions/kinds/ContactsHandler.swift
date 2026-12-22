import Foundation

final class ContactsHandler: PermissionKindHandler {
  let usageKeys = ["NSContactsUsageDescription"]
  private var store: NSObject?

  private var type: NSObject.Type? { Runtime.type("CNContactStore", in: "Contacts") }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let type, let value = Runtime.int(type, "authorizationStatusForEntityType:", integer: 0) else {
      completion(.unavailable)
      return
    }
    completion(PermissionReading(status: PhotosHandler.status(of: value)))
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
    if !Runtime.send(created, "requestAccessForEntityType:completionHandler:", integer: 0, Runtime.block(handler)) {
      store = nil
      completion()
    }
  }
}
