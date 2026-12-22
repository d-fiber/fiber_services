import Foundation

final class MediaCaptureHandler: PermissionKindHandler {
  private let mediaType: NSString
  let usageKeys: [String]

  init(isCamera: Bool) {
    mediaType = isCamera ? "vide" : "soun"
    usageKeys = [isCamera ? "NSCameraUsageDescription" : "NSMicrophoneUsageDescription"]
  }

  private var device: NSObject.Type? { Runtime.type("AVCaptureDevice", in: "AVFoundation") }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let device, let status = Runtime.int(device, "authorizationStatusForMediaType:", object: mediaType) else {
      completion(.unavailable)
      return
    }
    completion(PermissionReading(status: Self.status(of: status)))
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard let device else {
      completion()
      return
    }
    let handler: @convention(block) (Bool) -> Void = { _ in DispatchQueue.main.async(execute: completion) }
    if !Runtime.send(device, "requestAccessForMediaType:completionHandler:", mediaType, Runtime.block(handler)) {
      completion()
    }
  }

  static func status(of value: Int) -> PermissionStatusMessage {
    switch value {
    case 0: return .notDetermined
    case 1: return .restricted
    case 2: return .permanentlyDenied
    default: return .granted
    }
  }
}
