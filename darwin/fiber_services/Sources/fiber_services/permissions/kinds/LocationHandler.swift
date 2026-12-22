import Foundation

final class LocationHandler: NSObject, PermissionKindHandler {
  private var manager: NSObject?
  private var watcher: PromptWatcher?
  private var onChange: (() -> Void)?

  var usageKeys: [String] {
    #if os(macOS)
      return ["NSLocationUsageDescription"]
    #else
      return ["NSLocationWhenInUseUsageDescription"]
    #endif
  }

  func usageKeys(for request: PermissionRequestMessage) -> [String] {
    #if os(iOS)
      var keys = usageKeys
      if request.isAlways { keys.append("NSLocationAlwaysAndWhenInUseUsageDescription") }
      return keys
    #else
      return usageKeys
    #endif
  }

  private func locationManager() -> NSObject? {
    if let manager { return manager }
    guard let type = Runtime.type("CLLocationManager", in: "CoreLocation") else { return nil }
    let created = type.init()
    Runtime.send(created, "setDelegate:", self)
    manager = created
    return created
  }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let manager = locationManager() else {
      completion(.unavailable)
      return
    }
    let status = status(of: manager)
    let accuracy = Runtime.int(manager, "accuracyAuthorization") ?? 0
    switch status {
    case 0: completion(PermissionReading(status: .notDetermined))
    case 1: completion(PermissionReading(status: .restricted))
    case 2: completion(PermissionReading(status: .permanentlyDenied))
    case 3: completion(PermissionReading(status: .granted, isPrecise: accuracy == 0, isAlways: true))
    case 4: completion(PermissionReading(status: .granted, isPrecise: accuracy == 0))
    default: completion(.unavailable)
    }
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard let manager = locationManager() else {
      completion()
      return
    }
    read { [weak self] reading in
      guard let self else { return completion() }
      if reading.status == .notDetermined || (request.isAlways && reading.status == .granted && !reading.isAlways) {
        self.ask(request.isAlways ? "requestAlwaysAuthorization" : "requestWhenInUseAuthorization", on: manager) {
          self.askPrecision(request, on: manager, completion: completion)
        }
      } else {
        self.askPrecision(request, on: manager, completion: completion)
      }
    }
  }

  private func status(of manager: NSObject) -> Int32? {
    Runtime.int32(manager, "authorizationStatus")
      ?? Runtime.type("CLLocationManager", in: "CoreLocation").flatMap { Runtime.int32($0, "authorizationStatus") }
  }

  private func ask(_ selector: String, on manager: NSObject, completion: @escaping () -> Void) {
    let watcher = PromptWatcher()
    self.watcher = watcher
    let before = status(of: manager)
    onChange = { [weak self, weak watcher] in
      guard let self, self.status(of: manager) != before else { return }
      watcher?.finish()
    }
    watcher.watch { [weak self] in
      self?.onChange = nil
      self?.watcher = nil
      completion()
    }
    Runtime.send(manager, selector)
  }

  private func askPrecision(
    _ request: PermissionRequestMessage, on manager: NSObject, completion: @escaping () -> Void
  ) {
    #if os(iOS)
      read { reading in
        guard request.isPrecise, reading.status == .granted, !reading.isPrecise,
          Runtime.responds(manager, to: "requestTemporaryFullAccuracyAuthorizationWithPurposeKey:completion:")
        else { return completion() }
        let handler: @convention(block) (NSError?) -> Void = { _ in DispatchQueue.main.async(execute: completion) }
        Runtime.send(
          manager, "requestTemporaryFullAccuracyAuthorizationWithPurposeKey:completion:", "FiberPrecise" as NSString,
          Runtime.block(handler))
      }
    #else
      completion()
    #endif
  }

  @objc func locationManagerDidChangeAuthorization(_ manager: AnyObject) {
    onChange?()
  }

  @objc(locationManager:didChangeAuthorizationStatus:)
  func locationManager(_ manager: AnyObject, didChangeAuthorizationStatus status: Int32) {
    onChange?()
  }
}
