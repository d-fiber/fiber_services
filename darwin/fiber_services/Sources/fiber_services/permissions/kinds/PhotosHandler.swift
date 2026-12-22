import Foundation

#if os(iOS)
  import UIKit
#endif

final class PhotosHandler: PermissionKindHandler {
  private let accessLevel: Int
  let usageKeys: [String]

  init(isAddingOnly: Bool) {
    accessLevel = isAddingOnly ? 1 : 2
    usageKeys = [isAddingOnly ? "NSPhotoLibraryAddUsageDescription" : "NSPhotoLibraryUsageDescription"]
  }

  private var library: NSObject.Type? { Runtime.type("PHPhotoLibrary", in: "Photos") }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let library else {
      completion(.unavailable)
      return
    }
    let value =
      Runtime.int(library, "authorizationStatusForAccessLevel:", integer: accessLevel)
      ?? Runtime.int(library, "authorizationStatus")
    guard let value else {
      completion(.unavailable)
      return
    }
    completion(PermissionReading(status: Self.status(of: value)))
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard let library else {
      completion()
      return
    }
    let handler: @convention(block) (Int) -> Void = { _ in DispatchQueue.main.async(execute: completion) }
    if Runtime.responds(library, to: "requestAuthorizationForAccessLevel:handler:") {
      Runtime.send(library, "requestAuthorizationForAccessLevel:handler:", integer: accessLevel, Runtime.block(handler))
    } else if !Runtime.send(library, "requestAuthorization:", Runtime.block(handler)) {
      completion()
    }
  }

  func selectMore(completion: @escaping () -> Void) {
    #if os(iOS)
      guard let library, let shared = Runtime.object(library, "sharedPhotoLibrary"),
        let controller = Self.topController()
      else {
        completion()
        return
      }
      let handler: @convention(block) (NSArray) -> Void = { _ in DispatchQueue.main.async(execute: completion) }
      if Runtime.responds(shared, to: "presentLimitedLibraryPickerFromViewController:completionHandler:") {
        Runtime.send(
          shared, "presentLimitedLibraryPickerFromViewController:completionHandler:", controller,
          Runtime.block(handler))
      } else {
        Runtime.send(shared, "presentLimitedLibraryPickerFromViewController:", controller)
        completion()
      }
    #else
      completion()
    #endif
  }

  #if os(iOS)
    private static func topController() -> UIViewController? {
      let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
      let window = scenes.flatMap { $0.windows }.first { $0.isKeyWindow } ?? scenes.first?.windows.first
      var controller = window?.rootViewController
      while let presented = controller?.presentedViewController {
        controller = presented
      }
      return controller
    }
  #endif

  static func status(of value: Int) -> PermissionStatusMessage {
    switch value {
    case 0: return .notDetermined
    case 1: return .restricted
    case 2: return .permanentlyDenied
    case 4: return .limited
    default: return .granted
    }
  }
}
