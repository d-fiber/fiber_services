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

enum MemoryPigeonInternal {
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

enum MemoryPressureMessage: Int, CaseIterable {
  case normal = 0
  case warning = 1
  case critical = 2
}

struct MemoryMessage: Hashable, CustomStringConvertible {
  var totalBytes: Int64
  var availableBytes: Int64? = nil
  var pressure: MemoryPressureMessage? = nil

  static func fromList(_ pigeonVar_list: [Any?]) -> MemoryMessage? {
    let totalBytes = pigeonVar_list[0] as! Int64
    let availableBytes: Int64? = nilOrValue(pigeonVar_list[1])
    let pressure: MemoryPressureMessage? = nilOrValue(pigeonVar_list[2])

    return MemoryMessage(
      totalBytes: totalBytes,
      availableBytes: availableBytes,
      pressure: pressure
    )
  }
  func toList() -> [Any?] {
    return [
      totalBytes,
      availableBytes,
      pressure,
    ]
  }
  static func == (lhs: MemoryMessage, rhs: MemoryMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return MemoryPigeonInternal.deepEquals(lhs.totalBytes, rhs.totalBytes) && MemoryPigeonInternal.deepEquals(lhs.availableBytes, rhs.availableBytes) && MemoryPigeonInternal.deepEquals(lhs.pressure, rhs.pressure)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("MemoryMessage")
    MemoryPigeonInternal.deepHash(value: totalBytes, hasher: &hasher)
    MemoryPigeonInternal.deepHash(value: availableBytes, hasher: &hasher)
    MemoryPigeonInternal.deepHash(value: pressure, hasher: &hasher)
  }

  public var description: String {
    return "MemoryMessage(totalBytes: \(String(describing: totalBytes)), availableBytes: \(String(describing: availableBytes)), pressure: \(String(describing: pressure)))"
  }
}

private class MemoryPigeonCodecReader: FlutterStandardReader {
  override func readValue(ofType type: UInt8) -> Any? {
    switch type {
    case 129:
      let enumResultAsInt: Int? = nilOrValue(self.readValue() as! Int?)
      if let enumResultAsInt = enumResultAsInt {
        return MemoryPressureMessage(rawValue: enumResultAsInt)
      }
      return nil
    case 130:
      return MemoryMessage.fromList(self.readValue() as! [Any?])
    default:
      return super.readValue(ofType: type)
    }
  }
}

private class MemoryPigeonCodecWriter: FlutterStandardWriter {
  override func writeValue(_ value: Any) {
    if let value = value as? MemoryPressureMessage {
      super.writeByte(129)
      super.writeValue(value.rawValue)
    } else if let value = value as? MemoryMessage {
      super.writeByte(130)
      super.writeValue(value.toList())
    } else {
      super.writeValue(value)
    }
  }
}

private class MemoryPigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return MemoryPigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return MemoryPigeonCodecWriter(data: data)
  }
}

class MemoryPigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = MemoryPigeonCodec(readerWriter: MemoryPigeonCodecReaderWriter())
}

protocol MemoryHostApi {
  func read() throws -> MemoryMessage?
  func listen(isListening: Bool) throws -> MemoryMessage?
}

class MemoryHostApiSetup {
  static var codec: FlutterStandardMessageCodec { MemoryPigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: MemoryHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let readChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.MemoryHostApi.read\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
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
    let listenChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.MemoryHostApi.listen\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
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

protocol MemoryFlutterApiProtocol {
  @MainActor func changed(value valueArg: MemoryMessage) async throws
}
class MemoryFlutterApi: MemoryFlutterApiProtocol {
  private let binaryMessenger: FlutterBinaryMessenger
  private let messageChannelSuffix: String
  init(binaryMessenger: FlutterBinaryMessenger, messageChannelSuffix: String = "") {
    self.binaryMessenger = binaryMessenger
    self.messageChannelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
  }
  var codec: MemoryPigeonCodec {
    return MemoryPigeonCodec.shared
  }
  @MainActor func changed(value valueArg: MemoryMessage) async throws {
    return try await withCheckedThrowingContinuation { continuation in
      let channelName: String = "dev.flutter.pigeon.daemon.MemoryFlutterApi.changed\(messageChannelSuffix)"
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
