import Foundation

final class MotionHandler: PermissionKindHandler {
  let usageKeys = ["NSMotionUsageDescription"]
  private var manager: NSObject?

  private var type: NSObject.Type? { Runtime.type("CMMotionActivityManager", in: "CoreMotion") }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let type, Runtime.bool(type, "isActivityAvailable") == true,
      let value = Runtime.int(type, "authorizationStatus")
    else {
      completion(.unavailable)
      return
    }
    completion(PermissionReading(status: MediaCaptureHandler.status(of: value)))
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard let type else {
      completion()
      return
    }
    let created = type.init()
    manager = created
    let now = Date() as NSDate
    let handler: @convention(block) (NSArray?, NSError?) -> Void = { [weak self] _, _ in
      DispatchQueue.main.async {
        self?.manager = nil
        completion()
      }
    }
    if !Runtime.send(
      created, "queryActivityStartingFromDate:toDate:toQueue:withHandler:", now, now, OperationQueue.main,
      Runtime.block(handler))
    {
      manager = nil
      completion()
    }
  }
}
