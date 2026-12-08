import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#else
  #error("Unsupported platform.")
#endif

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

private func createConnectionError(withChannelName channelName: String) -> BridgeError {
  return BridgeError(code: "channel-error", message: "Unable to establish connection on channel: '\(channelName)'.", details: "")
}

enum ThermalPigeonInternal {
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

enum ThermalStateMessage: Int, CaseIterable {
  case unknown = 0
  case nominal = 1
  case fair = 2
  case serious = 3
  case critical = 4
}

struct ThermalMessage: Hashable, CustomStringConvertible {
  var state: ThermalStateMessage
  var headroom: Double? = nil

  static func fromList(_ pigeonVar_list: [Any?]) -> ThermalMessage? {
    let state = pigeonVar_list[0] as! ThermalStateMessage
    let headroom: Double? = nilOrValue(pigeonVar_list[1])

    return ThermalMessage(
      state: state,
      headroom: headroom
    )
  }
  func toList() -> [Any?] {
    return [
      state,
      headroom,
    ]
  }
  static func == (lhs: ThermalMessage, rhs: ThermalMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return ThermalPigeonInternal.deepEquals(lhs.state, rhs.state) && ThermalPigeonInternal.deepEquals(lhs.headroom, rhs.headroom)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("ThermalMessage")
    ThermalPigeonInternal.deepHash(value: state, hasher: &hasher)
    ThermalPigeonInternal.deepHash(value: headroom, hasher: &hasher)
  }

  public var description: String {
    return "ThermalMessage(state: \(String(describing: state)), headroom: \(String(describing: headroom)))"
  }
}

private class ThermalPigeonCodecReader: FlutterStandardReader {
  override func readValue(ofType type: UInt8) -> Any? {
    switch type {
    case 129:
      let enumResultAsInt: Int? = nilOrValue(self.readValue() as! Int?)
      if let enumResultAsInt = enumResultAsInt {
        return ThermalStateMessage(rawValue: enumResultAsInt)
      }
      return nil
    case 130:
      return ThermalMessage.fromList(self.readValue() as! [Any?])
    default:
      return super.readValue(ofType: type)
    }
  }
}

private class ThermalPigeonCodecWriter: FlutterStandardWriter {
  override func writeValue(_ value: Any) {
    if let value = value as? ThermalStateMessage {
      super.writeByte(129)
      super.writeValue(value.rawValue)
    } else if let value = value as? ThermalMessage {
      super.writeByte(130)
      super.writeValue(value.toList())
    } else {
      super.writeValue(value)
    }
  }
}

private class ThermalPigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return ThermalPigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return ThermalPigeonCodecWriter(data: data)
  }
}

class ThermalPigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = ThermalPigeonCodec(readerWriter: ThermalPigeonCodecReaderWriter())
}

protocol ThermalHostApi {
  func read() throws -> ThermalMessage
  func listen(isListening: Bool) throws -> ThermalMessage?
}

class ThermalHostApiSetup {
  static var codec: FlutterStandardMessageCodec { ThermalPigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: ThermalHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let readChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.ThermalHostApi.read\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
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
    let listenChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.ThermalHostApi.listen\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      listenChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let isListeningArg = args[0] as! Bool
        do {
          let result = try api.listen(isListening: isListeningArg)
          reply(wrapResult(result))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      listenChannel.setMessageHandler(nil)
    }
  }
}

protocol ThermalFlutterApiProtocol {
  @MainActor func changed(value valueArg: ThermalMessage) async throws
}
class ThermalFlutterApi: ThermalFlutterApiProtocol {
  private let binaryMessenger: FlutterBinaryMessenger
  private let messageChannelSuffix: String
  init(binaryMessenger: FlutterBinaryMessenger, messageChannelSuffix: String = "") {
    self.binaryMessenger = binaryMessenger
    self.messageChannelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
  }
  var codec: ThermalPigeonCodec {
    return ThermalPigeonCodec.shared
  }
  @MainActor func changed(value valueArg: ThermalMessage) async throws {
    return try await withCheckedThrowingContinuation { continuation in
      let channelName: String = "dev.flutter.pigeon.daemon.ThermalFlutterApi.changed\(messageChannelSuffix)"
      let channel = FlutterBasicMessageChannel(name: channelName, binaryMessenger: binaryMessenger, codec: codec)
      channel.sendMessage([valueArg] as [Any?]) { response in
        guard let listResponse = response as? [Any?] else {
          continuation.resume(throwing: createConnectionError(withChannelName: channelName))
          return
        }
        if listResponse.count > 1 {
          let code: String = listResponse[0] as! String
          let message: String? = nilOrValue(listResponse[1])
          let details: String? = nilOrValue(listResponse[2])
          continuation.resume(throwing: BridgeError(code: code, message: message, details: details))
        } else {
          continuation.resume()
        }
      }
    }
  }
}
