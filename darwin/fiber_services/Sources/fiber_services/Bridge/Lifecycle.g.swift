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

enum LifecyclePigeonInternal {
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

private class LifecyclePigeonCodecReader: FlutterStandardReader {
}

private class LifecyclePigeonCodecWriter: FlutterStandardWriter {
}

private class LifecyclePigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return LifecyclePigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return LifecyclePigeonCodecWriter(data: data)
  }
}

class LifecyclePigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = LifecyclePigeonCodec(readerWriter: LifecyclePigeonCodecReaderWriter())
}

protocol LifecycleHostApi {
  func reset() throws
}

class LifecycleHostApiSetup {
  static var codec: FlutterStandardMessageCodec { LifecyclePigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: LifecycleHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let resetChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.daemon.LifecycleHostApi.reset\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      resetChannel.setMessageHandler { _, reply in
        do {
          try api.reset()
          reply(wrapResult(nil))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      resetChannel.setMessageHandler(nil)
    }
  }
}
