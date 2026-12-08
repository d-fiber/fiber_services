import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#else
  #error("Unsupported platform.")
#endif

final class BridgeError: Error {
  let code: String
  let message: String?
  let details: Sendable?

  init(code: String, message: String?, details: Sendable?) {
    self.code = code
    self.message = message
    self.details = details
  }

  var localizedDescription: String {
    return
      "BridgeError(code: \(code), message: \(message ?? "<nil>"), details: \(details ?? "<nil>"))"
  }
}

private func wrapResult(_ result: Any?) -> [Any?] {
  return [result]
}

private func wrapError(_ error: Any) -> [Any?] {
  if let pigeonError = error as? BridgeError {
    return [
      pigeonError.code,
      pigeonError.message,
      pigeonError.details,
    ]
  }
  if let flutterError = error as? FlutterError {
    return [
      flutterError.code,
      flutterError.message,
      flutterError.details,
    ]
  }
  return [
    "\(error)",
    "\(Swift.type(of: error))",
    "Stacktrace: \(Thread.callStackSymbols)",
  ]
}

enum IdentityPigeonInternal {
  static func isNullish(_ value: Any?) -> Bool {
    guard let innerValue = value else {
      return true
    }

    if case Optional<Any>.some(Optional<Any>.none) = value {
      return true
    }

    return innerValue is NSNull
  }
  static func doubleEquals(_ lhs: Double, _ rhs: Double) -> Bool {
    return (lhs.isNaN && rhs.isNaN) || lhs == rhs
  }

  static func doubleHash(_ value: Double, _ hasher: inout Hasher) {
    if value.isNaN {
      hasher.combine(0x7FF8000000000000)
    } else {
      hasher.combine(value == 0 ? 0 : value)
    }
  }

  static func deepEquals(_ lhs: Any?, _ rhs: Any?) -> Bool {
    let cleanLhs = nilOrValue(lhs) as Any?
    let cleanRhs = nilOrValue(rhs) as Any?
    switch (cleanLhs, cleanRhs) {
    case (nil, nil):
      return true

    case (nil, _), (_, nil):
      return false

    case (let lhs as AnyObject, let rhs as AnyObject) where lhs === rhs:
      return true

    case is (Void, Void):
      return true

    case (let lhsArray, let rhsArray) as ([Double], [Double]):
      guard lhsArray.count == rhsArray.count else { return false }
      for (index, element) in lhsArray.enumerated() {
        if !doubleEquals(element, rhsArray[index]) {
          return false
        }
      }
      return true

    case (let lhsArray, let rhsArray) as ([Any?], [Any?]):
      guard lhsArray.count == rhsArray.count else { return false }
      for (index, element) in lhsArray.enumerated() {
        if !deepEquals(element, rhsArray[index]) {
          return false
        }
      }
      return true

    case (let lhsDictionary, let rhsDictionary) as ([AnyHashable: Any?], [AnyHashable: Any?]):
      guard lhsDictionary.count == rhsDictionary.count else { return false }
      for (lhsKey, lhsValue) in lhsDictionary {
        var found = false
        for (rhsKey, rhsValue) in rhsDictionary {
          if deepEquals(lhsKey, rhsKey) {
            if deepEquals(lhsValue, rhsValue) {
              found = true
              break
            } else {
              return false
            }
          }
        }
        if !found { return false }
      }
      return true

    case (let lhs as Double, let rhs as Double):
      return doubleEquals(lhs, rhs)

    case (let lhsHashable, let rhsHashable) as (AnyHashable, AnyHashable):
      return lhsHashable == rhsHashable

    default:
      return false
    }
  }

  static func deepHash(value: Any?, hasher: inout Hasher) {
    let cleanValue = nilOrValue(value) as Any?
    if let cleanValue = cleanValue {
      if let doubleValue = cleanValue as? Double {
        doubleHash(doubleValue, &hasher)
      } else if let valueList = cleanValue as? [Any?] {
        for item in valueList {
          deepHash(value: item, hasher: &hasher)
        }
      } else if let valueList = cleanValue as? [Double] {
        for item in valueList {
          doubleHash(item, &hasher)
        }
      } else if let valueDict = cleanValue as? [AnyHashable: Any?] {
        var result = 0
        for (key, value) in valueDict {
          var entryKeyHasher = Hasher()
          deepHash(value: key, hasher: &entryKeyHasher)
          var entryValueHasher = Hasher()
          deepHash(value: value, hasher: &entryValueHasher)
          result = result &+ ((entryKeyHasher.finalize() &* 31) ^ entryValueHasher.finalize())
        }
        hasher.combine(result)
      } else if let hashableValue = cleanValue as? AnyHashable {
        hasher.combine(hashableValue)
      } else {
        hasher.combine(String(describing: cleanValue))
      }
    } else {
      hasher.combine(0)
    }
  }
}

private func nilOrValue<T>(_ value: Any?) -> T? {
  if value is NSNull { return nil }
  return value as! T?
}

struct AppMessage: Hashable, CustomStringConvertible {
  var name: String
  var packageName: String
  var version: String
  var buildNumber: String
  var isSandboxed: Bool? = nil
  var isElevated: Bool? = nil

  static func fromList(_ pigeonVar_list: [Any?]) -> AppMessage? {
    let name = pigeonVar_list[0] as! String
    let packageName = pigeonVar_list[1] as! String
    let version = pigeonVar_list[2] as! String
    let buildNumber = pigeonVar_list[3] as! String
    let isSandboxed: Bool? = nilOrValue(pigeonVar_list[4])
    let isElevated: Bool? = nilOrValue(pigeonVar_list[5])

    return AppMessage(
      name: name,
      packageName: packageName,
      version: version,
      buildNumber: buildNumber,
      isSandboxed: isSandboxed,
      isElevated: isElevated
    )
  }
  func toList() -> [Any?] {
    return [
      name,
      packageName,
      version,
      buildNumber,
      isSandboxed,
      isElevated,
    ]
  }
  static func == (lhs: AppMessage, rhs: AppMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return IdentityPigeonInternal.deepEquals(lhs.name, rhs.name) && IdentityPigeonInternal.deepEquals(lhs.packageName, rhs.packageName) && IdentityPigeonInternal.deepEquals(lhs.version, rhs.version) && IdentityPigeonInternal.deepEquals(lhs.buildNumber, rhs.buildNumber) && IdentityPigeonInternal.deepEquals(lhs.isSandboxed, rhs.isSandboxed) && IdentityPigeonInternal.deepEquals(lhs.isElevated, rhs.isElevated)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("AppMessage")
    IdentityPigeonInternal.deepHash(value: name, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: packageName, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: version, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: buildNumber, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: isSandboxed, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: isElevated, hasher: &hasher)
  }

  public var description: String {
    return "AppMessage(name: \(String(describing: name)), packageName: \(String(describing: packageName)), version: \(String(describing: version)), buildNumber: \(String(describing: buildNumber)), isSandboxed: \(String(describing: isSandboxed)), isElevated: \(String(describing: isElevated)))"
  }
}

struct HardwareMessage: Hashable, CustomStringConvertible {
  var manufacturer: String? = nil
  var model: String? = nil
  var osName: String
  var osVersion: String
  var hasHaptics: Bool? = nil

  static func fromList(_ pigeonVar_list: [Any?]) -> HardwareMessage? {
    let manufacturer: String? = nilOrValue(pigeonVar_list[0])
    let model: String? = nilOrValue(pigeonVar_list[1])
    let osName = pigeonVar_list[2] as! String
    let osVersion = pigeonVar_list[3] as! String
    let hasHaptics: Bool? = nilOrValue(pigeonVar_list[4])

    return HardwareMessage(
      manufacturer: manufacturer,
      model: model,
      osName: osName,
      osVersion: osVersion,
      hasHaptics: hasHaptics
    )
  }
  func toList() -> [Any?] {
    return [
      manufacturer,
      model,
      osName,
      osVersion,
      hasHaptics,
    ]
  }
  static func == (lhs: HardwareMessage, rhs: HardwareMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return IdentityPigeonInternal.deepEquals(lhs.manufacturer, rhs.manufacturer) && IdentityPigeonInternal.deepEquals(lhs.model, rhs.model) && IdentityPigeonInternal.deepEquals(lhs.osName, rhs.osName) && IdentityPigeonInternal.deepEquals(lhs.osVersion, rhs.osVersion) && IdentityPigeonInternal.deepEquals(lhs.hasHaptics, rhs.hasHaptics)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("HardwareMessage")
    IdentityPigeonInternal.deepHash(value: manufacturer, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: model, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: osName, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: osVersion, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: hasHaptics, hasher: &hasher)
  }

  public var description: String {
    return "HardwareMessage(manufacturer: \(String(describing: manufacturer)), model: \(String(describing: model)), osName: \(String(describing: osName)), osVersion: \(String(describing: osVersion)), hasHaptics: \(String(describing: hasHaptics)))"
  }
}

struct IdentityMessage: Hashable, CustomStringConvertible {
  var app: AppMessage
  var hardware: HardwareMessage

  static func fromList(_ pigeonVar_list: [Any?]) -> IdentityMessage? {
    let app = pigeonVar_list[0] as! AppMessage
    let hardware = pigeonVar_list[1] as! HardwareMessage

    return IdentityMessage(
      app: app,
      hardware: hardware
    )
  }
  func toList() -> [Any?] {
    return [
      app,
      hardware,
    ]
  }
  static func == (lhs: IdentityMessage, rhs: IdentityMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return IdentityPigeonInternal.deepEquals(lhs.app, rhs.app) && IdentityPigeonInternal.deepEquals(lhs.hardware, rhs.hardware)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("IdentityMessage")
    IdentityPigeonInternal.deepHash(value: app, hasher: &hasher)
    IdentityPigeonInternal.deepHash(value: hardware, hasher: &hasher)
  }

  public var description: String {
    return "IdentityMessage(app: \(String(describing: app)), hardware: \(String(describing: hardware)))"
  }
}

private class IdentityPigeonCodecReader: FlutterStandardReader {
  override func readValue(ofType type: UInt8) -> Any? {
    switch type {
    case 129:
      return AppMessage.fromList(self.readValue() as! [Any?])
    case 130:
      return HardwareMessage.fromList(self.readValue() as! [Any?])
    case 131:
      return IdentityMessage.fromList(self.readValue() as! [Any?])
    default:
      return super.readValue(ofType: type)
    }
  }
}

private class IdentityPigeonCodecWriter: FlutterStandardWriter {
  override func writeValue(_ value: Any) {
    if let value = value as? AppMessage {
      super.writeByte(129)
      super.writeValue(value.toList())
    } else if let value = value as? HardwareMessage {
      super.writeByte(130)
      super.writeValue(value.toList())
    } else if let value = value as? IdentityMessage {
      super.writeByte(131)
      super.writeValue(value.toList())
    } else {
      super.writeValue(value)
    }
  }
}

private class IdentityPigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return IdentityPigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return IdentityPigeonCodecWriter(data: data)
  }
}

class IdentityPigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = IdentityPigeonCodec(readerWriter: IdentityPigeonCodecReaderWriter())
}

protocol IdentityHostApi {
  func read() throws -> IdentityMessage
}

class IdentityHostApiSetup {
  static var codec: FlutterStandardMessageCodec { IdentityPigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: IdentityHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let readChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.IdentityHostApi.read\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      readChannel.setMessageHandler { _, reply in
        do {
          let result = try api.read()
          reply(wrapResult(result))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      readChannel.setMessageHandler(nil)
    }
  }
}
