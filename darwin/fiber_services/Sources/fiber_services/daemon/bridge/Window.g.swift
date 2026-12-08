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

enum WindowPigeonInternal {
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

struct WindowMessage: Hashable, CustomStringConvertible {
  var isMaximized: Bool
  var isFullscreen: Bool
  var isMinimized: Bool

  static func fromList(_ pigeonVar_list: [Any?]) -> WindowMessage? {
    let isMaximized = pigeonVar_list[0] as! Bool
    let isFullscreen = pigeonVar_list[1] as! Bool
    let isMinimized = pigeonVar_list[2] as! Bool

    return WindowMessage(
      isMaximized: isMaximized,
      isFullscreen: isFullscreen,
      isMinimized: isMinimized
    )
  }
  func toList() -> [Any?] {
    return [
      isMaximized,
      isFullscreen,
      isMinimized,
    ]
  }
  static func == (lhs: WindowMessage, rhs: WindowMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return WindowPigeonInternal.deepEquals(lhs.isMaximized, rhs.isMaximized) && WindowPigeonInternal.deepEquals(lhs.isFullscreen, rhs.isFullscreen) && WindowPigeonInternal.deepEquals(lhs.isMinimized, rhs.isMinimized)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("WindowMessage")
    WindowPigeonInternal.deepHash(value: isMaximized, hasher: &hasher)
    WindowPigeonInternal.deepHash(value: isFullscreen, hasher: &hasher)
    WindowPigeonInternal.deepHash(value: isMinimized, hasher: &hasher)
  }

  public var description: String {
    return "WindowMessage(isMaximized: \(String(describing: isMaximized)), isFullscreen: \(String(describing: isFullscreen)), isMinimized: \(String(describing: isMinimized)))"
  }
}

private class WindowPigeonCodecReader: FlutterStandardReader {
  override func readValue(ofType type: UInt8) -> Any? {
    switch type {
    case 129:
      return WindowMessage.fromList(self.readValue() as! [Any?])
    default:
      return super.readValue(ofType: type)
    }
  }
}

private class WindowPigeonCodecWriter: FlutterStandardWriter {
  override func writeValue(_ value: Any) {
    if let value = value as? WindowMessage {
      super.writeByte(129)
      super.writeValue(value.toList())
    } else {
      super.writeValue(value)
    }
  }
}

private class WindowPigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return WindowPigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return WindowPigeonCodecWriter(data: data)
  }
}

class WindowPigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = WindowPigeonCodec(readerWriter: WindowPigeonCodecReaderWriter())
}

protocol WindowHostApi {
  func read() throws -> WindowMessage?
  func listen(isListening: Bool) throws -> WindowMessage?
}

class WindowHostApiSetup {
  static var codec: FlutterStandardMessageCodec { WindowPigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: WindowHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let readChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.WindowHostApi.read\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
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
    let listenChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.WindowHostApi.listen\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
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

protocol WindowFlutterApiProtocol {
  @MainActor func changed(value valueArg: WindowMessage) async throws
}
class WindowFlutterApi: WindowFlutterApiProtocol {
  private let binaryMessenger: FlutterBinaryMessenger
  private let messageChannelSuffix: String
  init(binaryMessenger: FlutterBinaryMessenger, messageChannelSuffix: String = "") {
    self.binaryMessenger = binaryMessenger
    self.messageChannelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
  }
  var codec: WindowPigeonCodec {
    return WindowPigeonCodec.shared
  }
  @MainActor func changed(value valueArg: WindowMessage) async throws {
    return try await withCheckedThrowingContinuation { continuation in
      let channelName: String = "dev.flutter.pigeon.daemon.WindowFlutterApi.changed\(messageChannelSuffix)"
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
