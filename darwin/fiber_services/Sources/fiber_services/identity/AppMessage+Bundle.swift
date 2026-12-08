import Foundation

extension AppMessage {
  private static let sandboxContainerKey = "APP_SANDBOX_CONTAINER_ID"

  static func ofMainBundle() -> AppMessage {
    let bundle = Bundle.main
    return AppMessage(
      name: string(bundle, "CFBundleDisplayName") ?? string(bundle, "CFBundleName") ?? "",
      packageName: bundle.bundleIdentifier ?? "",
      version: string(bundle, "CFBundleShortVersionString") ?? "",
      buildNumber: string(bundle, "CFBundleVersion") ?? "",
      isSandboxed: isSandboxed(),
      isElevated: isElevated()
    )
  }

  private static func string(_ bundle: Bundle, _ key: String) -> String? {
    guard let value = bundle.object(forInfoDictionaryKey: key) as? String, !value.isEmpty else {
      return nil
    }
    return value
  }

  private static func isSandboxed() -> Bool? {
    #if os(macOS)
      return ProcessInfo.processInfo.environment[sandboxContainerKey] != nil
    #else
      return nil
    #endif
  }

  private static func isElevated() -> Bool? {
    #if os(macOS)
      return geteuid() == 0
    #else
      return nil
    #endif
  }
}
