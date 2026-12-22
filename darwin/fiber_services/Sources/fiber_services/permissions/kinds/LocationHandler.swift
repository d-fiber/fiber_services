import Foundation

final class LocationHandler: NSObject, PermissionKindHandler {
  static let alwaysAskedKey = "dev.caleb.permissions.location.alwaysAsked"

  private var manager: NSObject?
  private var watcher: PromptWatcher?
  private var onChange: (() -> Void)?
  private let defaults: UserDefaults

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
  }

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
      if request.isPrecise { keys.append("NSLocationTemporaryUsageDescriptionDictionary/FiberPrecise") }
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
    completion(Self.reading(status: status(of: manager), accuracy: accuracy(of: manager)))
  }

  static func reading(status: Int32?, accuracy: Int) -> PermissionReading {
    switch status {
    case 0: return PermissionReading(status: .notDetermined)
    case 1: return PermissionReading(status: .restricted)
    case 2: return PermissionReading(status: .permanentlyDenied)
    case 3: return PermissionReading(status: .granted, isPrecise: accuracy == 0, isAlways: true)
    case 4: return PermissionReading(status: .granted, isPrecise: accuracy == 0)
    default: return .unavailable
    }
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard let manager = locationManager() else {
      completion()
      return
    }
    let precision = { [weak self] in
      guard let self else { return completion() }
      self.askPrecision(request, on: manager, completion: completion)
    }
    let always = { [weak self] in
      guard let self else { return completion() }
      guard request.isAlways, self.status(of: manager) == 4, !self.defaults.bool(forKey: Self.alwaysAskedKey) else {
        return precision()
      }
      self.defaults.set(true, forKey: Self.alwaysAskedKey)
      self.ask("requestAlwaysAuthorization", on: manager, isAnswerSilent: true, completion: precision)
    }
    guard status(of: manager) == 0 else { return always() }
    defaults.removeObject(forKey: Self.alwaysAskedKey)
    #if os(iOS)
      ask("requestWhenInUseAuthorization", on: manager, isAnswerSilent: false, completion: always)
    #else
      ask(
        request.isAlways ? "requestAlwaysAuthorization" : "requestWhenInUseAuthorization", on: manager,
        isAnswerSilent: false, completion: precision)
    #endif
  }

  private func status(of manager: NSObject) -> Int32? {
    Runtime.int32(manager, "authorizationStatus")
      ?? Runtime.type("CLLocationManager", in: "CoreLocation").flatMap { Runtime.int32($0, "authorizationStatus") }
  }

  private func accuracy(of manager: NSObject) -> Int {
    Runtime.int(manager, "accuracyAuthorization") ?? 0
  }

  private func ask(
    _ selector: String, on manager: NSObject, isAnswerSilent: Bool, completion: @escaping () -> Void
  ) {
    let watcher = PromptWatcher()
    self.watcher = watcher
    let before = status(of: manager)
    var isAsked = false
    onChange = { [weak self, weak watcher] in
      guard let self, isAsked else { return }
      guard isAnswerSilent || self.status(of: manager) != before else { return }
      watcher?.finish()
    }
    watcher.watch { [weak self] in
      self?.onChange = nil
      self?.watcher = nil
      completion()
    }
    Runtime.send(manager, selector)
    DispatchQueue.main.async { isAsked = true }
  }

  private func askPrecision(
    _ request: PermissionRequestMessage, on manager: NSObject, completion: @escaping () -> Void
  ) {
    #if os(iOS)
      let reading = Self.reading(status: status(of: manager), accuracy: accuracy(of: manager))
      guard request.isPrecise, reading.status == .granted, !reading.isPrecise,
        Runtime.responds(manager, to: "requestTemporaryFullAccuracyAuthorizationWithPurposeKey:completion:")
      else { return completion() }
      let handler: @convention(block) (NSError?) -> Void = { _ in DispatchQueue.main.async(execute: completion) }
      Runtime.send(
        manager, "requestTemporaryFullAccuracyAuthorizationWithPurposeKey:completion:", "FiberPrecise" as NSString,
        Runtime.block(handler))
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
