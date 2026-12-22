import Foundation

final class TrackingHandler: PermissionKindHandler {
  let usageKeys = ["NSUserTrackingUsageDescription"]

  private var type: NSObject.Type? { Runtime.type("ATTrackingManager", in: "AppTrackingTransparency") }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let type, let value = Runtime.int(type, "trackingAuthorizationStatus") else {
      completion(PermissionReading(status: .granted))
      return
    }
    completion(PermissionReading(status: MediaCaptureHandler.status(of: value)))
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard let type else {
      completion()
      return
    }
    let handler: @convention(block) (UInt) -> Void = { _ in DispatchQueue.main.async(execute: completion) }
    if !Runtime.send(type, "requestTrackingAuthorizationWithCompletionHandler:", Runtime.block(handler)) {
      completion()
    }
  }
}
