import Foundation

final class SpeechHandler: PermissionKindHandler {
  let usageKeys = ["NSSpeechRecognitionUsageDescription"]

  private var type: NSObject.Type? { Runtime.type("SFSpeechRecognizer", in: "Speech") }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let type, let value = Runtime.int(type, "authorizationStatus") else {
      completion(.unavailable)
      return
    }
    switch value {
    case 0: completion(PermissionReading(status: .notDetermined))
    case 1: completion(PermissionReading(status: .permanentlyDenied))
    case 2: completion(PermissionReading(status: .restricted))
    default: completion(PermissionReading(status: .granted))
    }
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard let type else {
      completion()
      return
    }
    let handler: @convention(block) (Int) -> Void = { _ in DispatchQueue.main.async(execute: completion) }
    if !Runtime.send(type, "requestAuthorization:", Runtime.block(handler)) {
      completion()
    }
  }
}
