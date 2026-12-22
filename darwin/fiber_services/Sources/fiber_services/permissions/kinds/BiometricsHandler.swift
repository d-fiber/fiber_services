#if os(iOS)
  import Foundation
  import LocalAuthentication

  final class BiometricsHandler: PermissionKindHandler {
    private static let askedKey = "dev.caleb.permissions.biometrics.asked"

    var usageKeys: [String] {
      let context = LAContext()
      _ = context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil)
      return context.biometryType == .faceID ? ["NSFaceIDUsageDescription"] : []
    }

    func read(completion: @escaping (PermissionReading) -> Void) {
      let context = LAContext()
      var error: NSError?
      if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) {
        let isAsked = UserDefaults.standard.bool(forKey: Self.askedKey)
        let isFaceId = context.biometryType == .faceID
        completion(PermissionReading(status: isFaceId && !isAsked ? .notDetermined : .granted))
        return
      }
      switch error?.code {
      case LAError.biometryNotAvailable.rawValue where context.biometryType == .faceID:
        completion(PermissionReading(status: .permanentlyDenied))
      case LAError.biometryLockout.rawValue:
        completion(PermissionReading(status: .restricted))
      default:
        completion(.unavailable)
      }
    }

    func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
      let context = LAContext()
      UserDefaults.standard.set(true, forKey: Self.askedKey)
      guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil),
        context.biometryType == .faceID
      else {
        completion()
        return
      }
      let reason = Bundle.main.object(forInfoDictionaryKey: "NSFaceIDUsageDescription") as? String ?? " "
      context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { _, _ in
        DispatchQueue.main.async(execute: completion)
      }
    }
  }
#endif
