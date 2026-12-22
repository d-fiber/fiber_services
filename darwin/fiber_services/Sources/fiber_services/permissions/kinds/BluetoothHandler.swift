import Foundation

final class BluetoothHandler: NSObject, PermissionKindHandler {
  let usageKeys = ["NSBluetoothAlwaysUsageDescription"]
  private var central: NSObject?
  private var completion: (() -> Void)?

  private var manager: NSObject.Type? { Runtime.type("CBManager", in: "CoreBluetooth") }

  func read(completion: @escaping (PermissionReading) -> Void) {
    guard let manager, let value = Runtime.int(manager, "authorization") else {
      completion(.unavailable)
      return
    }
    switch value {
    case 0: completion(PermissionReading(status: .notDetermined))
    case 1: completion(PermissionReading(status: .restricted))
    case 2: completion(PermissionReading(status: .permanentlyDenied))
    default: completion(PermissionReading(status: .granted))
    }
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    guard central == nil, let type = Runtime.type("CBCentralManager", in: "CoreBluetooth") else {
      completion()
      return
    }
    self.completion = completion
    let created = type.init()
    Runtime.send(created, "setDelegate:", self)
    central = created
  }

  @objc func centralManagerDidUpdateState(_ central: AnyObject) {
    DispatchQueue.main.async { [weak self] in
      guard let self else { return }
      let pending = self.completion
      self.completion = nil
      self.central = nil
      pending?()
    }
  }
}
