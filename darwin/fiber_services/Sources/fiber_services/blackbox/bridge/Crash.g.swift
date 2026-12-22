import Foundation

#if os(iOS)
  import Flutter
#elseif os(macOS)
  import FlutterMacOS
#else
  #error("Unsupported platform.")
#endif

final class BlackboxBridgeError: Error {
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
      "BlackboxBridgeError(code: \(code), message: \(message ?? "<nil>"), details: \(details ?? "<nil>"))"
  }
}

private func wrapResult(_ result: Any?) -> [Any?] {
  return [result]
}

private func wrapError(_ error: Any) -> [Any?] {
  if let pigeonError = error as? BlackboxBridgeError {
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

enum CrashPigeonInternal {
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

private class CrashPigeonCodecReader: FlutterStandardReader {
}

private class CrashPigeonCodecWriter: FlutterStandardWriter {
}

private class CrashPigeonCodecReaderWriter: FlutterStandardReaderWriter {
  override func reader(with data: Data) -> FlutterStandardReader {
    return CrashPigeonCodecReader(data: data)
  }

  override func writer(with data: NSMutableData) -> FlutterStandardWriter {
    return CrashPigeonCodecWriter(data: data)
  }
}

class CrashPigeonCodec: FlutterStandardMessageCodec, @unchecked Sendable {
  static let shared = CrashPigeonCodec(readerWriter: CrashPigeonCodecReaderWriter())
}

protocol CrashHostApi {
  func takePending() throws -> String?
  func keepContext(context: String) throws
}

class CrashHostApiSetup {
  static var codec: FlutterStandardMessageCodec { CrashPigeonCodec.shared }
  static func setUp(binaryMessenger: FlutterBinaryMessenger, api: CrashHostApi?, messageChannelSuffix: String = "") {
    let channelSuffix = messageChannelSuffix.count > 0 ? ".\(messageChannelSuffix)" : ""
    let takePendingChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.blackbox.CrashHostApi.takePending\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      takePendingChannel.setMessageHandler { _, reply in
        do {
          let result = try api.takePending()
          reply(wrapResult(result))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      takePendingChannel.setMessageHandler(nil)
    }
    let keepContextChannel = FlutterBasicMessageChannel(name: "dev.flutter.pigeon.blackbox.CrashHostApi.keepContext\(channelSuffix)", binaryMessenger: binaryMessenger, codec: codec)
    if let api = api {
      keepContextChannel.setMessageHandler { message, reply in
        let args = message as! [Any?]
        let contextArg = args[0] as! String
        do {
          try api.keepContext(context: contextArg)
          reply(wrapResult(nil))
        } catch {
          reply(wrapError(error))
        }
      }
    } else {
      keepContextChannel.setMessageHandler(nil)
    }
  }
}
