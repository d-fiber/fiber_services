import Foundation

#if os(iOS)
  import CoreHaptics
  import UIKit
#endif

extension HardwareMessage {
  static func ofThisDevice() -> HardwareMessage {
    HardwareMessage(
      manufacturer: "Apple",
      model: modelIdentifier(),
      osName: osName(),
      osVersion: osVersion(),
      hasHaptics: hasHaptics()
    )
  }

  private static func modelIdentifier() -> String? {
    #if os(iOS)
      #if targetEnvironment(simulator)
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"],
          !simulated.isEmpty
        {
          return simulated
        }
      #endif
      return systemString(named: "hw.machine")
    #else
      return systemString(named: "hw.model")
    #endif
  }

  private static func osName() -> String {
    #if os(iOS)
      return UIDevice.current.userInterfaceIdiom == .pad ? "iPadOS" : "iOS"
    #else
      return "macOS"
    #endif
  }

  private static func hasHaptics() -> Bool? {
    #if os(iOS)
      return CHHapticEngine.capabilitiesForHardware().supportsHaptics
    #else
      return nil
    #endif
  }

  private static func osVersion() -> String {
    let version = ProcessInfo.processInfo.operatingSystemVersion
    let base = "\(version.majorVersion).\(version.minorVersion)"
    return version.patchVersion == 0 ? base : "\(base).\(version.patchVersion)"
  }

  private static func systemString(named name: String) -> String? {
    var size = 0
    guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
    var buffer = [CChar](repeating: 0, count: size)
    guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
    let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
    let value = String(decoding: bytes, as: UTF8.self)
    return value.isEmpty ? nil : value
  }
}
