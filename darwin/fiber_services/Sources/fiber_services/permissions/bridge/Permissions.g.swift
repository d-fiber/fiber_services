import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#else
  #error("Unsupported platform.")
#endif

final class PermissionsBridgeError: Error {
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
      "PermissionsBridgeError(code: \(code), message: \(message ?? "<nil>"), details: \(details ?? "<nil>"))"
  }
}

private func wrapResult(_ result: Any?) -> [Any?] {
  return [result]
}

private func wrapError(_ error: Any) -> [Any?] {
  if let pigeonError = error as? PermissionsBridgeError {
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

private func createConnectionError(withChannelName channelName: String) -> PermissionsBridgeError {
  return PermissionsBridgeError(code: "channel-error", message: "Unable to establish connection on channel: '\(channelName)'.", details: "")
}

enum PermissionsPigeonInternal {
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

enum PermissionStatusMessage: Int, CaseIterable {
  case granted = 0
  case limited = 1
  case provisional = 2
  case denied = 3
  case permanentlyDenied = 4
  case restricted = 5
  case notDetermined = 6
  case unavailable = 7
}

struct PermissionStateMessage: Hashable, CustomStringConvertible {
  var kind: String
  var status: PermissionStatusMessage
  var isRationaleNeeded: Bool
  var isPrecise: Bool
  var isAlways: Bool
  var isWriteOnly: Bool
  var isSetUp: Bool

  static func fromList(_ pigeonVar_list: [Any?]) -> PermissionStateMessage? {
    let kind = pigeonVar_list[0] as! String
    let status = pigeonVar_list[1] as! PermissionStatusMessage
    let isRationaleNeeded = pigeonVar_list[2] as! Bool
    let isPrecise = pigeonVar_list[3] as! Bool
    let isAlways = pigeonVar_list[4] as! Bool
    let isWriteOnly = pigeonVar_list[5] as! Bool
    let isSetUp = pigeonVar_list[6] as! Bool

    return PermissionStateMessage(
      kind: kind,
      status: status,
      isRationaleNeeded: isRationaleNeeded,
      isPrecise: isPrecise,
      isAlways: isAlways,
      isWriteOnly: isWriteOnly,
      isSetUp: isSetUp
    )
  }
  func toList() -> [Any?] {
    return [
      kind,
      status,
      isRationaleNeeded,
      isPrecise,
      isAlways,
      isWriteOnly,
      isSetUp,
    ]
  }
  static func == (lhs: PermissionStateMessage, rhs: PermissionStateMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return PermissionsPigeonInternal.deepEquals(lhs.kind, rhs.kind) && PermissionsPigeonInternal.deepEquals(lhs.status, rhs.status) && PermissionsPigeonInternal.deepEquals(lhs.isRationaleNeeded, rhs.isRationaleNeeded) && PermissionsPigeonInternal.deepEquals(lhs.isPrecise, rhs.isPrecise) && PermissionsPigeonInternal.deepEquals(lhs.isAlways, rhs.isAlways) && PermissionsPigeonInternal.deepEquals(lhs.isWriteOnly, rhs.isWriteOnly) && PermissionsPigeonInternal.deepEquals(lhs.isSetUp, rhs.isSetUp)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("PermissionStateMessage")
    PermissionsPigeonInternal.deepHash(value: kind, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: status, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isRationaleNeeded, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isPrecise, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isAlways, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isWriteOnly, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isSetUp, hasher: &hasher)
  }

  public var description: String {
    return "PermissionStateMessage(kind: \(String(describing: kind)), status: \(String(describing: status)), isRationaleNeeded: \(String(describing: isRationaleNeeded)), isPrecise: \(String(describing: isPrecise)), isAlways: \(String(describing: isAlways)), isWriteOnly: \(String(describing: isWriteOnly)), isSetUp: \(String(describing: isSetUp)))"
  }
}

struct PermissionRequestMessage: Hashable, CustomStringConvertible {
  var kind: String
  var isPrecise: Bool
  var isAlways: Bool
  var isWriteOnly: Bool
  var isProvisional: Bool
  var uses: [String]

  static func fromList(_ pigeonVar_list: [Any?]) -> PermissionRequestMessage? {
    let kind = pigeonVar_list[0] as! String
    let isPrecise = pigeonVar_list[1] as! Bool
    let isAlways = pigeonVar_list[2] as! Bool
    let isWriteOnly = pigeonVar_list[3] as! Bool
    let isProvisional = pigeonVar_list[4] as! Bool
    let uses = pigeonVar_list[5] as! [String]

    return PermissionRequestMessage(
      kind: kind,
      isPrecise: isPrecise,
      isAlways: isAlways,
      isWriteOnly: isWriteOnly,
      isProvisional: isProvisional,
      uses: uses
    )
  }
  func toList() -> [Any?] {
    return [
      kind,
      isPrecise,
      isAlways,
      isWriteOnly,
      isProvisional,
      uses,
    ]
  }
  static func == (lhs: PermissionRequestMessage, rhs: PermissionRequestMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return PermissionsPigeonInternal.deepEquals(lhs.kind, rhs.kind) && PermissionsPigeonInternal.deepEquals(lhs.isPrecise, rhs.isPrecise) && PermissionsPigeonInternal.deepEquals(lhs.isAlways, rhs.isAlways) && PermissionsPigeonInternal.deepEquals(lhs.isWriteOnly, rhs.isWriteOnly) && PermissionsPigeonInternal.deepEquals(lhs.isProvisional, rhs.isProvisional) && PermissionsPigeonInternal.deepEquals(lhs.uses, rhs.uses)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("PermissionRequestMessage")
    PermissionsPigeonInternal.deepHash(value: kind, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isPrecise, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isAlways, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isWriteOnly, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: isProvisional, hasher: &hasher)
    PermissionsPigeonInternal.deepHash(value: uses, hasher: &hasher)
  }

  public var description: String {
    return "PermissionRequestMessage(kind: \(String(describing: kind)), isPrecise: \(String(describing: isPrecise)), isAlways: \(String(describing: isAlways)), isWriteOnly: \(String(describing: isWriteOnly)), isProvisional: \(String(describing: isProvisional)), uses: \(String(describing: uses)))"
  }
}

private class PermissionsPigeonCodecReader: FlutterStandardReader {
  override func readValue(ofType type: UInt8) -> Any? {
    switch type {
    case 129:
      let enumResultAsInt: Int? = nilOrValue(self.readValue() as! Int?)
      if let enumResultAsInt = enumResultAsInt {
        return PermissionStatusMessage(rawValue: enumResultAsInt)
      }
      return nil
    case 130:
      return PermissionStateMessage.fromList(self.readValue() as! [Any?])
    case 131:
      return PermissionRequestMessage.fromList(self.readValue() as! [Any?])
    default:
      return super.readValue(ofType: type)
    }
  }
}

private class PermissionsPigeonCodecWriter: FlutterStandardWriter {
  override func writeValue(_ value: Any) {
    if let value = value as? PermissionStatusMessage {
      super.writeByte(129)
      super.writeValue(value.rawValue)
    } else if let value = value as? PermissionStateMessage {
      super.writeByte(130)
      super.writeValue(value.toList())
    } else if let value = value as? PermissionRequestMessage {
      super.writeByte(131)
      super.writeValue(value.toList())
    } else {
      super.writeValue(value)
    }
  }
}

private class PermissionsPigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return PermissionsPigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return PermissionsPigeonCodecWriter(data: data)
  }
}

class PermissionsPigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = PermissionsPigeonCodec(readerWriter: PermissionsPigeonCodecReaderWriter())
}

protocol PermissionsHostApi {
  func read(kind: String) async throws -> PermissionStateMessage
  func request(request: PermissionRequestMessage) async throws -> PermissionStateMessage
  func selectMore(kind: String) async throws -> PermissionStateMessage
  func openSettings(kind: String?) async throws -> Bool
  func follow(kinds: [String]) throws
}

class PermissionsHostApiSetup {
  static var codec: FlutterStandardMessageCodec { PermissionsPigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: PermissionsHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let readChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.permissions.PermissionsHostApi.read\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      readChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let kindArg = args[0] as! String
        Task { @MainActor in
          do {
            let result = try await api.read(kind: kindArg)
            reply(wrapResult(result))
          } catch {
            reply(wrapError(error))
          }
        }
      }
    } else {
      readChannel.setMessageHandler(nil)
    }
    let requestChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.permissions.PermissionsHostApi.request\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      requestChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let requestArg = args[0] as! PermissionRequestMessage
        Task { @MainActor in
          do {
            let result = try await api.request(request: requestArg)
            reply(wrapResult(result))
          } catch {
            reply(wrapError(error))
          }
        }
      }
    } else {
      requestChannel.setMessageHandler(nil)
    }
    let selectMoreChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.permissions.PermissionsHostApi.selectMore\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      selectMoreChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let kindArg = args[0] as! String
        Task { @MainActor in
          do {
            let result = try await api.selectMore(kind: kindArg)
            reply(wrapResult(result))
          } catch {
            reply(wrapError(error))
          }
        }
      }
    } else {
      selectMoreChannel.setMessageHandler(nil)
    }
    let openSettingsChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.permissions.PermissionsHostApi.openSettings\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      openSettingsChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let kindArg: String? = nilOrValue(args[0])
        Task { @MainActor in
          do {
            let result = try await api.openSettings(kind: kindArg)
            reply(wrapResult(result))
          } catch {
            reply(wrapError(error))
          }
        }
      }
    } else {
      openSettingsChannel.setMessageHandler(nil)
    }
    let followChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.permissions.PermissionsHostApi.follow\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      followChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let kindsArg = args[0] as! [String]
        do {
          try api.follow(kinds: kindsArg)
          reply(wrapResult(nil))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      followChannel.setMessageHandler(nil)
    }
  }
}

protocol PermissionsFlutterApiProtocol {
  @MainActor func changed(states statesArg: [PermissionStateMessage]) async throws
}
class PermissionsFlutterApi: PermissionsFlutterApiProtocol {
  private let binaryMessenger: FlutterBinaryMessenger
  private let messageChannelSuffix: String
  init(binaryMessenger: FlutterBinaryMessenger, messageChannelSuffix: String = "") {
    self.binaryMessenger = binaryMessenger
    self.messageChannelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
  }
  var codec: PermissionsPigeonCodec {
    return PermissionsPigeonCodec.shared
  }
  @MainActor func changed(states statesArg: [PermissionStateMessage]) async throws {
    return try await withCheckedThrowingContinuation { continuation in
      let channelName: String = "dev.flutter.pigeon.permissions.PermissionsFlutterApi.changed\(messageChannelSuffix)"
      let channel = FlutterBasicMessageChannel(name: channelName, binaryMessenger: binaryMessenger, codec: codec)
      channel.sendMessage([statesArg] as [Any?]) { response in
        guard let listResponse = response as? [Any?] else {
          continuation.resume(throwing: createConnectionError(withChannelName: channelName))
          return
        }
        if listResponse.count > 1 {
          let code: String = listResponse[0] as! String
          let message: String? = nilOrValue(listResponse[1])
          let details: String? = nilOrValue(listResponse[2])
          continuation.resume(throwing: PermissionsBridgeError(code: code, message: message, details: details))
        } else {
          continuation.resume()
        }
      }
    }
  }
}
