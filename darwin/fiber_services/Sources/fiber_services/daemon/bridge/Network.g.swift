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

enum NetworkPigeonInternal {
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

enum NetworkKindMessage: Int, CaseIterable {
  case none = 0
  case wifi = 1
  case cellular = 2
  case ethernet = 3
  case other = 4
}

enum NetworkReachabilityMessage: Int, CaseIterable {
  case offline = 0
  case waiting = 1
  case captive = 2
  case degraded = 3
  case online = 4
}

struct NetworkMessage: Hashable, CustomStringConvertible {
  var kind: NetworkKindMessage? = nil
  var reachability: NetworkReachabilityMessage
  var transports: Int64
  var isMetered: Bool
  var isConstrained: Bool
  var linkDownstreamKbps: Int64? = nil

  static func fromList(_ pigeonVar_list: [Any?]) -> NetworkMessage? {
    let kind: NetworkKindMessage? = nilOrValue(pigeonVar_list[0])
    let reachability = pigeonVar_list[1] as! NetworkReachabilityMessage
    let transports = pigeonVar_list[2] as! Int64
    let isMetered = pigeonVar_list[3] as! Bool
    let isConstrained = pigeonVar_list[4] as! Bool
    let linkDownstreamKbps: Int64? = nilOrValue(pigeonVar_list[5])

    return NetworkMessage(
      kind: kind,
      reachability: reachability,
      transports: transports,
      isMetered: isMetered,
      isConstrained: isConstrained,
      linkDownstreamKbps: linkDownstreamKbps
    )
  }
  func toList() -> [Any?] {
    return [
      kind,
      reachability,
      transports,
      isMetered,
      isConstrained,
      linkDownstreamKbps,
    ]
  }
  static func == (lhs: NetworkMessage, rhs: NetworkMessage) -> Bool {
    if Swift.type(of: lhs) != Swift.type(of: rhs) {
      return false
    }
    return NetworkPigeonInternal.deepEquals(lhs.kind, rhs.kind) && NetworkPigeonInternal.deepEquals(lhs.reachability, rhs.reachability) && NetworkPigeonInternal.deepEquals(lhs.transports, rhs.transports) && NetworkPigeonInternal.deepEquals(lhs.isMetered, rhs.isMetered) && NetworkPigeonInternal.deepEquals(lhs.isConstrained, rhs.isConstrained) && NetworkPigeonInternal.deepEquals(lhs.linkDownstreamKbps, rhs.linkDownstreamKbps)
  }

  func hash(into hasher: inout Hasher) {
    hasher.combine("NetworkMessage")
    NetworkPigeonInternal.deepHash(value: kind, hasher: &hasher)
    NetworkPigeonInternal.deepHash(value: reachability, hasher: &hasher)
    NetworkPigeonInternal.deepHash(value: transports, hasher: &hasher)
    NetworkPigeonInternal.deepHash(value: isMetered, hasher: &hasher)
    NetworkPigeonInternal.deepHash(value: isConstrained, hasher: &hasher)
    NetworkPigeonInternal.deepHash(value: linkDownstreamKbps, hasher: &hasher)
  }

  public var description: String {
    return "NetworkMessage(kind: \(String(describing: kind)), reachability: \(String(describing: reachability)), transports: \(String(describing: transports)), isMetered: \(String(describing: isMetered)), isConstrained: \(String(describing: isConstrained)), linkDownstreamKbps: \(String(describing: linkDownstreamKbps)))"
  }
}

private class NetworkPigeonCodecReader: FlutterStandardReader {
  override func readValue(ofType type: UInt8) -> Any? {
    switch type {
    case 129:
      let enumResultAsInt: Int? = nilOrValue(self.readValue() as! Int?)
      if let enumResultAsInt = enumResultAsInt {
        return NetworkKindMessage(rawValue: enumResultAsInt)
      }
      return nil
    case 130:
      let enumResultAsInt: Int? = nilOrValue(self.readValue() as! Int?)
      if let enumResultAsInt = enumResultAsInt {
        return NetworkReachabilityMessage(rawValue: enumResultAsInt)
      }
      return nil
    case 131:
      return NetworkMessage.fromList(self.readValue() as! [Any?])
    default:
      return super.readValue(ofType: type)
    }
  }
}

private class NetworkPigeonCodecWriter: FlutterStandardWriter {
  override func writeValue(_ value: Any) {
    if let value = value as? NetworkKindMessage {
      super.writeByte(129)
      super.writeValue(value.rawValue)
    } else if let value = value as? NetworkReachabilityMessage {
      super.writeByte(130)
      super.writeValue(value.rawValue)
    } else if let value = value as? NetworkMessage {
      super.writeByte(131)
      super.writeValue(value.toList())
    } else {
      super.writeValue(value)
    }
  }
}

private class NetworkPigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return NetworkPigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return NetworkPigeonCodecWriter(data: data)
  }
}

class NetworkPigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = NetworkPigeonCodec(readerWriter: NetworkPigeonCodecReaderWriter())
}

protocol NetworkHostApi {
  func read() throws -> NetworkMessage
  func listen(isListening: Bool) throws -> NetworkMessage?
  func setProbeUrl(url: String?) throws
  func revalidate() async throws -> NetworkMessage
  func confirm() throws
}

class NetworkHostApiSetup {
  static var codec: FlutterStandardMessageCodec { NetworkPigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: NetworkHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let readChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.NetworkHostApi.read\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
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
    let listenChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.NetworkHostApi.listen\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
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
    let setProbeUrlChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.NetworkHostApi.setProbeUrl\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      setProbeUrlChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let urlArg: String? = nilOrValue(args[0])
        do {
          try api.setProbeUrl(url: urlArg)
          reply(wrapResult(nil))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      setProbeUrlChannel.setMessageHandler(nil)
    }
    let revalidateChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.NetworkHostApi.revalidate\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      revalidateChannel.setMessageHandler { _, reply in
        Task { @MainActor in
          do {
            let result = try await api.revalidate()
            reply(wrapResult(result))
          } catch {
            reply(wrapError(error))
          }
        }
      }
    } else {
      revalidateChannel.setMessageHandler(nil)
    }
    let confirmChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.NetworkHostApi.confirm\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      confirmChannel.setMessageHandler { _, reply in
        do {
          try api.confirm()
          reply(wrapResult(nil))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      confirmChannel.setMessageHandler(nil)
    }
  }
}

protocol NetworkFlutterApiProtocol {
  @MainActor func changed(value valueArg: NetworkMessage) async throws
}
class NetworkFlutterApi: NetworkFlutterApiProtocol {
  private let binaryMessenger: FlutterBinaryMessenger
  private let messageChannelSuffix: String
  init(binaryMessenger: FlutterBinaryMessenger, messageChannelSuffix: String = "") {
    self.binaryMessenger = binaryMessenger
    self.messageChannelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
  }
  var codec: NetworkPigeonCodec {
    return NetworkPigeonCodec.shared
  }
  @MainActor func changed(value valueArg: NetworkMessage) async throws {
    return try await withCheckedThrowingContinuation { continuation in
      let channelName: String = "dev.flutter.pigeon.daemon.NetworkFlutterApi.changed\(messageChannelSuffix)"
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
