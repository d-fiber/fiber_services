#if os(iOS)
  import Foundation

  enum WakeSetup {
    static func problem(isCalled: Bool, isRegistered: Bool, info: [String: Any], identifiers: WakeIdentifiers) -> String? {
      var missing: [String] = []
      if !isCalled {
        missing.append(
          """
          In AppDelegate.application(_:didFinishLaunchingWithOptions:), before it returns:
            FiberServicesPlugin.registerBackgroundJobs { engine in
              GeneratedPluginRegistrant.register(with: engine)
            }
          """)
      }
      let modes = info["UIBackgroundModes"] as? [String] ?? []
      let lackingModes = ["fetch", "processing"].filter { !modes.contains($0) }
      if !lackingModes.isEmpty {
        missing.append("In Info.plist, UIBackgroundModes: \(lackingModes.joined(separator: ", ")).")
      }
      let permitted = info["BGTaskSchedulerPermittedIdentifiers"] as? [String] ?? []
      let lackingIdentifiers = [identifiers.refresh, identifiers.processing].filter { !permitted.contains($0) }
      if !lackingIdentifiers.isEmpty {
        missing.append(
          "In Info.plist, BGTaskSchedulerPermittedIdentifiers: \(lackingIdentifiers.joined(separator: ", ")).")
      }
      if missing.isEmpty && isCalled && !isRegistered {
        missing.append("The system refused the background tasks of the app: check the lines above in Info.plist.")
      }
      if missing.isEmpty { return nil }
      return (["The background jobs need, on iOS:"] + missing).joined(separator: "\n")
    }
  }
#endif
