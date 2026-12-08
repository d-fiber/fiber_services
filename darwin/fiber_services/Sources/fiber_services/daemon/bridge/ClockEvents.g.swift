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

enum ClockEventsPigeonInternal {
  static func isNullish(_ value: Any?) -> Bool {
    guard let innerValue = value else {
      return true
    }

    if case Optional<Any>.some(Optional<Any>.none) = value {
      return true
    }

    return innerValue is NSNull
  }
}

private func nilOrValue<T>(_ value: Any?) -> T? {
  if value is NSNull { return nil }
  return value as! T?
}

private class ClockEventsPigeonCodecReader: FlutterStandardReader {
}

private class ClockEventsPigeonCodecWriter: FlutterStandardWriter {
}

private class ClockEventsPigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return ClockEventsPigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return ClockEventsPigeonCodecWriter(data: data)
  }
}

class ClockEventsPigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = ClockEventsPigeonCodec(readerWriter: ClockEventsPigeonCodecReaderWriter())
}

protocol ClockEventsHostApi {
  func listen(isListening: Bool) throws
}

class ClockEventsHostApiSetup {
  static var codec: FlutterStandardMessageCodec { ClockEventsPigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: ClockEventsHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let listenChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.ClockEventsHostApi.listen\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      listenChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let isListeningArg = args[0] as! Bool
        do {
          try api.listen(isListening: isListeningArg)
          reply(wrapResult(nil))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      listenChannel.setMessageHandler(nil)
    }
  }
}

protocol ClockEventsFlutterApiProtocol {
  @MainActor func changed() async throws
}
class ClockEventsFlutterApi: ClockEventsFlutterApiProtocol {
  private let binaryMessenger: FlutterBinaryMessenger
  private let messageChannelSuffix: String
  init(binaryMessenger: FlutterBinaryMessenger, messageChannelSuffix: String = "") {
    self.binaryMessenger = binaryMessenger
    self.messageChannelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
  }
  var codec: ClockEventsPigeonCodec {
    return ClockEventsPigeonCodec.shared
  }
  @MainActor func changed() async throws {
    return try await withCheckedThrowingContinuation { continuation in
      let channelName: String = "dev.flutter.pigeon.daemon.ClockEventsFlutterApi.changed\(messageChannelSuffix)"
      let channel = FlutterBasicMessageChannel(name: channelName, binaryMessenger: binaryMessenger, codec: codec)
      channel.sendMessage(nil) { response in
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
