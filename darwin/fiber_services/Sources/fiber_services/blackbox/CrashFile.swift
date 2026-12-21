import Foundation

enum CrashFile {
  private static let contextCapacity = 16384
  private static let lineCapacity = 20000
  private static let watched: [Int32] = [SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGABRT, SIGTRAP]

  private static var descriptor: Int32 = -1
  private static var path: String?
  private static var isInstalled = false
  private static var hasWrittenException: Int32 = 0
  private static let contexts = UnsafeMutablePointer<UInt8>.allocate(capacity: contextCapacity * 2)
  private static let contextLengths = UnsafeMutablePointer<Int>.allocate(capacity: 2)
  private static var activeContext: Int32 = 0
  private static let line = UnsafeMutablePointer<UInt8>.allocate(capacity: lineCapacity)
  private static let previousActions = UnsafeMutablePointer<sigaction>.allocate(capacity: 32)
  private static var previousExceptionHandler: (@convention(c) (NSException) -> Void)?

  static func install() {
    guard !isInstalled else { return }
    isInstalled = true
    let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("fiber_blackbox", isDirectory: true)
    try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let file = folder.appendingPathComponent("pending.log").path
    path = file
    descriptor = open(file, O_WRONLY | O_CREAT | O_APPEND, 0o644)
    keepContext("{}")
    previousExceptionHandler = NSGetUncaughtExceptionHandler()
    NSSetUncaughtExceptionHandler { exception in
      CrashFile.write(exception: exception)
      CrashFile.previousExceptionHandler?(exception)
    }
    for signal in watched {
      var action = sigaction()
      action.__sigaction_u.__sa_sigaction = { signal, _, _ in CrashFile.handle(signal: signal) }
      action.sa_flags = SA_SIGINFO
      sigemptyset(&action.sa_mask)
      sigaction(signal, &action, previousActions + Int(signal))
    }
  }

  static func keepContext(_ json: String) {
    let next = activeContext == 0 ? 1 : 0
    let bytes = Array(json.utf8.prefix(contextCapacity))
    let target = contexts + next * contextCapacity
    bytes.withUnsafeBufferPointer { buffer in
      if let base = buffer.baseAddress {
        target.update(from: base, count: buffer.count)
      }
    }
    contextLengths[next] = bytes.count
    OSMemoryBarrier()
    activeContext = Int32(next)
  }

  static func takePending() -> String? {
    guard let path, descriptor >= 0 else { return nil }
    guard let text = try? String(contentsOfFile: path, encoding: .utf8), !text.isEmpty else { return nil }
    ftruncate(descriptor, 0)
    return text
  }

  private static func write(exception: NSException) {
    guard descriptor >= 0 else { return }
    let context = String(
      decoding: UnsafeBufferPointer(start: contexts + Int(activeContext) * contextCapacity, count: contextLengths[Int(activeContext)]),
      as: UTF8.self
    )
    let fields: [String: Any] = [
      "kind": "nativeException",
      "type": exception.name.rawValue,
      "message": String((exception.reason ?? "").prefix(1000)),
      "stack": String(exception.callStackSymbols.joined(separator: "\n").prefix(32000)),
      "time": Int64(Date().timeIntervalSince1970 * 1000),
      "platform": platform,
    ]
    guard var json = try? JSONSerialization.data(withJSONObject: fields), json.count > 1 else { return }
    json.removeLast()
    json.append(contentsOf: Array(",\"context\":".utf8))
    json.append(contentsOf: Array(context.utf8))
    json.append(contentsOf: Array("}\n".utf8))
    json.withUnsafeBytes { buffer in
      _ = Darwin.write(descriptor, buffer.baseAddress, buffer.count)
    }
    hasWrittenException = 1
  }

  private static func handle(signal: Int32) {
    if descriptor >= 0 && hasWrittenException == 0 {
      var length = 0
      length = append(StaticString("{\"kind\":\"signal\",\"type\":\""), at: length)
      length = append(name(of: signal), at: length)
      length = append(StaticString("\",\"time\":"), at: length)
      var now = timespec()
      clock_gettime(CLOCK_REALTIME, &now)
      length = append(number: Int64(now.tv_sec) * 1000 + Int64(now.tv_nsec) / 1_000_000, at: length)
      length = append(StaticString(",\"platform\":\""), at: length)
      length = append(platformName, at: length)
      length = append(StaticString("\",\"context\":"), at: length)
      let active = Int(activeContext)
      let contextLength = min(contextLengths[active], lineCapacity - length - 2)
      (line + length).update(from: contexts + active * contextCapacity, count: contextLength)
      length += contextLength
      length = append(StaticString("}\n"), at: length)
      _ = Darwin.write(descriptor, line, length)
    }
    sigaction(signal, previousActions + Int(signal), nil)
    raise(signal)
  }

  private static func append(_ text: StaticString, at length: Int) -> Int {
    let count = min(text.utf8CodeUnitCount, lineCapacity - length)
    (line + length).update(from: text.utf8Start, count: count)
    return length + count
  }

  private static func append(number: Int64, at length: Int) -> Int {
    var digits: (UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
                 UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8) =
      (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    var value = number < 0 ? 0 : number
    var count = 0
    withUnsafeMutableBytes(of: &digits) { buffer in
      repeat {
        buffer[count] = UInt8(48 + value % 10)
        value /= 10
        count += 1
      } while value > 0 && count < 20
      for index in 0..<count where length + index < lineCapacity {
        line[length + index] = buffer[count - 1 - index]
      }
    }
    return min(length + count, lineCapacity)
  }

  private static func name(of signal: Int32) -> StaticString {
    switch signal {
    case SIGSEGV: return "SIGSEGV"
    case SIGBUS: return "SIGBUS"
    case SIGILL: return "SIGILL"
    case SIGFPE: return "SIGFPE"
    case SIGABRT: return "SIGABRT"
    case SIGTRAP: return "SIGTRAP"
    default: return "SIGNAL"
    }
  }

  #if os(iOS)
    private static let platform = "ios"
    private static let platformName: StaticString = "ios"
  #else
    private static let platform = "macos"
    private static let platformName: StaticString = "macos"
  #endif
}
