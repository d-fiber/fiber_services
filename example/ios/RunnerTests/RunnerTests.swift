import AVFoundation
import BackgroundTasks
import Flutter
import GameController
import UIKit
import XCTest

@testable import fiber_services

final class FakeMessenger: NSObject, FlutterBinaryMessenger {
  private(set) var handlers: [String: FlutterBinaryMessageHandler] = [:]
  private(set) var sent: [String: [Data]] = [:]
  private var nextConnection: FlutterBinaryMessengerConnection = 0

  func send(onChannel channel: String, message: Data?) {
    send(onChannel: channel, message: message, binaryReply: nil)
  }

  func send(onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply?) {
    sent[channel, default: []].append(message ?? Data())
    callback?(FlutterStandardMessageCodec.sharedInstance().encode([Any?]()))
  }

  func setMessageHandlerOnChannel(
    _ channel: String,
    binaryMessageHandler handler: FlutterBinaryMessageHandler?
  ) -> FlutterBinaryMessengerConnection {
    handlers[channel] = handler
    nextConnection += 1
    return nextConnection
  }

  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}

  func hasHandler(_ channel: String) -> Bool {
    handlers[channel] != nil
  }

  func call(_ channel: String, arguments: [Any?], codec: FlutterMessageCodec) -> [Any?]? {
    guard let handler = handlers[channel] else { return nil }
    var answer: [Any?]?
    handler(codec.encode(arguments)) { data in
      answer = data.flatMap { codec.decode($0) as? [Any?] }
    }
    return answer
  }

  func callAsync(
    _ channel: String,
    arguments: [Any?],
    codec: FlutterMessageCodec,
    test: XCTestCase
  ) -> [Any?]? {
    guard let handler = handlers[channel] else { return nil }
    let replied = test.expectation(description: channel)
    var answer: [Any?]?
    handler(codec.encode(arguments)) { data in
      answer = data.flatMap { codec.decode($0) as? [Any?] }
      replied.fulfill()
    }
    test.wait(for: [replied], timeout: 15)
    return answer
  }

  func sentValues(_ channel: String, codec: FlutterMessageCodec) -> [Any?] {
    (sent[channel] ?? []).compactMap { data in (codec.decode(data) as? [Any?])?.first ?? nil }
  }

  func sentCount(_ channel: String) -> Int {
    sent[channel]?.count ?? 0
  }
}

final class Counter {
  private(set) var count = 0

  func increment() {
    count += 1
  }
}

final class Recorder<Value> {
  private(set) var values: [Value] = []

  func record(_ value: Value) {
    values.append(value)
  }
}

final class FakeSource {
  var value: Int?
  private(set) var starts = 0
  private(set) var stops = 0
  private var onChange: (() -> Void)?

  init(value: Int?) {
    self.value = value
  }

  func read() -> Int? {
    value
  }

  func start(onChange: @escaping () -> Void) {
    starts += 1
    self.onChange = onChange
  }

  func stop() {
    stops += 1
    onChange = nil
  }

  func change(to value: Int?) {
    self.value = value
    onChange?()
  }
}

func drainMainQueue(_ test: XCTestCase) {
  let drained = test.expectation(description: "main queue")
  DispatchQueue.main.async {
    DispatchQueue.main.async { drained.fulfill() }
  }
  test.wait(for: [drained], timeout: 5)
}

func post(_ name: Notification.Name, object: Any? = nil) {
  NotificationCenter.default.post(name: name, object: object)
}

func channel(_ api: String, _ method: String) -> String {
  "dev.flutter.pigeon.daemon.\(api).\(method)"
}

func waitUntil(timeout: TimeInterval = 5, _ condition: () -> Bool) {
  let deadline = Date().addingTimeInterval(timeout)
  while !condition(), Date() < deadline {
    RunLoop.main.run(until: Date().addingTimeInterval(0.01))
  }
}

func pause(_ duration: TimeInterval) {
  RunLoop.main.run(until: Date().addingTimeInterval(duration))
}

func foregroundVisibility() -> AppVisibility {
  AppVisibility(isSystemForeground: { true })
}

final class ProbeStub: URLProtocol {
  struct Answer {
    var status = 200
    var body = "<HTML><BODY>Success</BODY></HTML>"
    var failure: URLError.Code?
    var delay: TimeInterval = 0
  }

  private static let lock = NSLock()
  private static var answer = Answer()
  private static var seen: [URL] = []

  static func answer(_ answer: Answer) {
    lock.lock()
    self.answer = answer
    seen = []
    lock.unlock()
  }

  static var urls: [URL] {
    lock.lock()
    defer { lock.unlock() }
    return seen
  }

  override class func canInit(with request: URLRequest) -> Bool {
    true
  }

  override class func canonicalRequest(for request: URLRequest) -> URLRequest {
    request
  }

  override func startLoading() {
    Self.lock.lock()
    let answer = Self.answer
    if let url = request.url {
      Self.seen.append(url)
    }
    Self.lock.unlock()
    let respond = { [weak self] in
      guard let self = self, let client = self.client, let url = self.request.url else { return }
      if let failure = answer.failure {
        client.urlProtocol(self, didFailWithError: URLError(failure))
        return
      }
      let response = HTTPURLResponse(
        url: url,
        statusCode: answer.status,
        httpVersion: "HTTP/1.1",
        headerFields: answer.status / 100 == 3 ? ["Location": "http://portal.example/login"] : [:]
      )!
      client.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
      client.urlProtocol(self, didLoad: Data(answer.body.utf8))
      client.urlProtocolDidFinishLoading(self)
    }
    if answer.delay > 0 {
      DispatchQueue.global().asyncAfter(deadline: .now() + answer.delay, execute: respond)
    } else {
      respond()
    }
  }

  override func stopLoading() {}
}

class CommonTests: XCTestCase {
  private func listener(source: FakeSource, sent: Recorder<Int>) -> PartListener<Int> {
    PartListener(
      read: source.read,
      start: source.start(onChange:),
      stop: source.stop,
      send: { value in sent.record(value) }
    )
  }

  func testByteRoundingKeepsZeroAndNegativeAtZero() {
    XCTAssertEqual(ByteRounding.roundedDown(0), 0)
    XCTAssertEqual(ByteRounding.roundedDown(-1), 0)
    XCTAssertEqual(ByteRounding.roundedDown(Int64.min), 0)
  }

  func testByteRoundingRoundsDownToOneHundredMebibytes() {
    let step = ByteRounding.granularity
    XCTAssertEqual(step, 104_857_600)
    XCTAssertEqual(ByteRounding.roundedDown(1), 0)
    XCTAssertEqual(ByteRounding.roundedDown(step - 1), 0)
    XCTAssertEqual(ByteRounding.roundedDown(step), step)
    XCTAssertEqual(ByteRounding.roundedDown(step + 1), step)
    XCTAssertEqual(ByteRounding.roundedDown(3 * step - 1), 2 * step)
    XCTAssertEqual(ByteRounding.roundedDown(Int64.max) % step, 0)
    XCTAssertGreaterThan(ByteRounding.roundedDown(Int64.max), Int64.max - step)
  }

  func testPartListenerStartsOnceAndSendsOnlyChanges() {
    let source = FakeSource(value: 1)
    let sent = Recorder<Int>()
    let listener = listener(source: source, sent: sent)

    listener.listen(true)
    listener.listen(true)
    source.change(to: 1)
    source.change(to: 2)
    source.change(to: 2)
    source.change(to: 3)
    drainMainQueue(self)

    XCTAssertEqual(source.starts, 1)
    XCTAssertEqual(sent.values, [2, 3])
  }

  func testPartListenerSendsNothingBeforeListening() {
    let source = FakeSource(value: 1)
    let sent = Recorder<Int>()
    let listener = listener(source: source, sent: sent)

    listener.didRead(5)
    source.change(to: 2)
    drainMainQueue(self)

    XCTAssertEqual(source.starts, 0)
    XCTAssertEqual(sent.values, [])
  }

  func testPartListenerSkipsTheValueJustRead() {
    let source = FakeSource(value: 1)
    let sent = Recorder<Int>()
    let listener = listener(source: source, sent: sent)

    listener.listen(true)
    listener.didRead(7)
    source.change(to: 7)
    listener.didRead(nil)
    source.change(to: 8)
    drainMainQueue(self)

    XCTAssertEqual(sent.values, [8])
  }

  func testPartListenerIgnoresMissingValues() {
    let source = FakeSource(value: nil)
    let sent = Recorder<Int>()
    let listener = listener(source: source, sent: sent)

    listener.listen(true)
    source.change(to: nil)
    source.change(to: 4)
    source.change(to: nil)
    source.change(to: 4)
    drainMainQueue(self)

    XCTAssertEqual(sent.values, [4])
  }

  func testPartListenerStopsAndForgetsTheLastValue() {
    let source = FakeSource(value: 1)
    let sent = Recorder<Int>()
    let listener = listener(source: source, sent: sent)

    listener.listen(true)
    listener.listen(false)
    listener.listen(false)
    source.change(to: 2)
    listener.listen(true)
    source.change(to: 2)
    source.change(to: 3)
    drainMainQueue(self)

    XCTAssertEqual(source.starts, 2)
    XCTAssertEqual(source.stops, 1)
    XCTAssertEqual(sent.values, [3])
  }

  func testPartListenerStopsWhenReleased() {
    let source = FakeSource(value: 1)
    let sent = Recorder<Int>()
    var listener: PartListener<Int>? = listener(source: source, sent: sent)

    listener?.listen(true)
    listener = nil

    XCTAssertNil(listener)
    XCTAssertEqual(source.stops, 1)
  }

  func testRegionObserverReadsTheTimeZone() {
    let region = RegionObserver().current()

    XCTAssertEqual(region.timeZoneId, TimeZone.current.identifier)
    XCTAssertNotNil(TimeZone(identifier: region.timeZoneId))
  }

  func testRegionObserverReportsTimeZoneChangesWhileStarted() {
    let observer = RegionObserver()
    let changes = Counter()

    observer.start(onChange: changes.increment)
    observer.start(onChange: changes.increment)
    post(.NSSystemTimeZoneDidChange)
    observer.stop()
    post(.NSSystemTimeZoneDidChange)

    XCTAssertEqual(changes.count, 1)
  }

  func testStorageObserverReadsRoundedSpace() throws {
    let storage = try XCTUnwrap(StorageObserver().current())

    XCTAssertGreaterThan(storage.totalBytes, 0)
    XCTAssertGreaterThanOrEqual(storage.freeBytes, 0)
    XCTAssertLessThanOrEqual(storage.freeBytes, storage.totalBytes)
    XCTAssertEqual(storage.freeBytes % ByteRounding.granularity, 0)
  }

  func testStorageObserverKeepsItsSnapshotWhileStarted() throws {
    let observer = StorageObserver()

    observer.refresh()
    observer.start(onChange: {})
    let first = try XCTUnwrap(observer.current())
    observer.refresh()
    let refreshed = try XCTUnwrap(observer.current())
    observer.stop()

    XCTAssertEqual(first.totalBytes, refreshed.totalBytes)
    XCTAssertNotNil(observer.current())
  }

  func testMemoryObserverReadsThePhysicalMemory() throws {
    let memory = try XCTUnwrap(MemoryObserver().current())

    XCTAssertEqual(memory.totalBytes, Int64(ProcessInfo.processInfo.physicalMemory))
    #if os(macOS)
      let available = try XCTUnwrap(memory.availableBytes)
      XCTAssertGreaterThan(available, 0)
    #else
      let available = memory.availableBytes ?? 0
    #endif
    XCTAssertLessThanOrEqual(available, memory.totalBytes)
    XCTAssertEqual(available % ByteRounding.granularity, 0)
  }

  func testMemoryObserverKeepsOnlyAMeasuredAppLimit() {
    XCTAssertNil(MemoryObserver.appAvailableBytes(0))
    XCTAssertEqual(MemoryObserver.appAvailableBytes(3_000_000_000), 3_000_000_000)
  }

  func testMemoryObserverStartsAndStopsTwice() {
    let observer = MemoryObserver()

    observer.start(onChange: {})
    observer.start(onChange: {})
    observer.stop()
    observer.stop()

    XCTAssertNotNil(observer.current())
  }

  func testLowPowerModeObserverFollowsTheSystem() {
    let observer = LowPowerModeObserver()
    let changes = Counter()

    observer.start(onChange: changes.increment)
    observer.start(onChange: changes.increment)
    post(.NSProcessInfoPowerStateDidChange)
    observer.stop()
    post(.NSProcessInfoPowerStateDidChange)

    XCTAssertEqual(observer.isEnabled, ProcessInfo.processInfo.isLowPowerModeEnabled)
    XCTAssertEqual(changes.count, 1)
  }

  func testBatteryObserverReadsAConsistentState() {
    let battery = BatteryObserver().current()

    XCTAssertEqual(battery.isPowerSaving, ProcessInfo.processInfo.isLowPowerModeEnabled)
    if let level = battery.level {
      XCTAssertTrue((0...100).contains(level))
    }
    if battery.state == .noBattery {
      XCTAssertNil(battery.level)
    }
  }

  func testBatteryObserverStartsAndStopsTwice() {
    let observer = BatteryObserver()
    let changes = Counter()

    observer.start(onChange: changes.increment)
    observer.start(onChange: changes.increment)
    post(.NSProcessInfoPowerStateDidChange)
    observer.stop()
    observer.stop()
    post(.NSProcessInfoPowerStateDidChange)

    XCTAssertEqual(changes.count, 1)
  }

  func testInternetObserverReadsWithoutWaitingForTheProbe() {
    let observer = InternetObserver(visibility: foregroundVisibility())

    let first = observer.read()
    let second = observer.read()
    observer.start(onChange: {})
    observer.start(onChange: {})
    observer.stop()
    observer.stop()

    XCTAssertEqual(first.kind, second.kind)
    XCTAssertEqual(first.isMetered, second.isMetered)
    #if os(macOS)
      XCTAssertNil(first.kind)
      XCTAssertNil(NetworkMessage.reportedKind(of: nil))
    #else
      XCTAssertNotNil(first.kind)
      XCTAssertEqual(NetworkMessage.reportedKind(of: nil), NetworkKindMessage.none)
    #endif
  }

  func testAppMessageReadsTheMainBundle() {
    let app = AppMessage.ofMainBundle()

    XCTAssertEqual(app.packageName, Bundle.main.bundleIdentifier)
    XCTAssertFalse(app.name.isEmpty)
    XCTAssertFalse(app.version.isEmpty)
    XCTAssertFalse(app.buildNumber.isEmpty)
    #if os(macOS)
      XCTAssertEqual(app.isElevated, false)
      XCTAssertNotNil(app.isSandboxed)
    #else
      XCTAssertNil(app.isElevated)
      XCTAssertNil(app.isSandboxed)
    #endif
  }

  func testHardwareMessageReadsThisDevice() throws {
    let hardware = HardwareMessage.ofThisDevice()
    let version = ProcessInfo.processInfo.operatingSystemVersion

    XCTAssertEqual(hardware.manufacturer, "Apple")
    XCTAssertFalse(try XCTUnwrap(hardware.model).isEmpty)
    XCTAssertTrue(hardware.osVersion.hasPrefix("\(version.majorVersion).\(version.minorVersion)"))
    XCTAssertNotNil(hardware.osVersion.range(of: #"^\d+\.\d+(\.\d+)?$"#, options: .regularExpression))
    #if os(macOS)
      XCTAssertEqual(hardware.osName, "macOS")
      XCTAssertNil(hardware.hasHaptics)
    #else
      XCTAssertTrue(["iOS", "iPadOS"].contains(hardware.osName))
      XCTAssertNotNil(hardware.hasHaptics)
    #endif
  }

  func testIdentityBridgeAnswersOverItsChannel() throws {
    let messenger = FakeMessenger()
    let bridge = IdentityBridge(messenger: messenger)
    let read = channel("IdentityHostApi", "read")

    bridge.setUp()
    let answer = try XCTUnwrap(
      messenger.call(read, arguments: [], codec: IdentityHostApiSetup.codec))
    bridge.tearDown()

    let identity = try XCTUnwrap(answer.first as? IdentityMessage)
    XCTAssertEqual(identity.app, AppMessage.ofMainBundle())
    XCTAssertEqual(identity.hardware, HardwareMessage.ofThisDevice())
    XCTAssertFalse(messenger.hasHandler(read))
  }

  func testBatteryBridgeAnswersAndListens() throws {
    let messenger = FakeMessenger()
    let bridge = BatteryBridge(messenger: messenger)
    let codec = BatteryHostApiSetup.codec

    bridge.setUp()
    let read = try XCTUnwrap(
      messenger.call(channel("BatteryHostApi", "read"), arguments: [], codec: codec))
    let listen = messenger.call(channel("BatteryHostApi", "listen"), arguments: [true], codec: codec)
    let stop = messenger.call(channel("BatteryHostApi", "listen"), arguments: [false], codec: codec)
    bridge.tearDown()

    XCTAssertEqual(read.first as? BatteryMessage, BatteryObserver().current())
    XCTAssertEqual(listen?.count, 1)
    XCTAssertEqual(stop?.count, 1)
    XCTAssertFalse(messenger.hasHandler(channel("BatteryHostApi", "read")))
    XCTAssertFalse(messenger.hasHandler(channel("BatteryHostApi", "listen")))
  }

  func testBatteryBridgeSendsPowerModeChanges() {
    let messenger = FakeMessenger()
    let bridge = BatteryBridge(messenger: messenger)

    bridge.setUp()
    try? bridge.listen(isListening: true)
    post(.NSProcessInfoPowerStateDidChange)
    drainMainQueue(self)
    try? bridge.listen(isListening: false)
    bridge.tearDown()

    XCTAssertEqual(messenger.sentCount(channel("BatteryFlutterApi", "changed")), 0)
  }

  func testRegionBridgeAnswersAndSendsNothingWhenNothingChanged() throws {
    let messenger = FakeMessenger()
    let bridge = RegionBridge(messenger: messenger)
    let codec = RegionHostApiSetup.codec

    bridge.setUp()
    let read = try XCTUnwrap(
      messenger.call(channel("RegionHostApi", "read"), arguments: [], codec: codec))
    _ = messenger.call(channel("RegionHostApi", "listen"), arguments: [true], codec: codec)
    post(.NSSystemTimeZoneDidChange)
    drainMainQueue(self)
    _ = messenger.call(channel("RegionHostApi", "listen"), arguments: [false], codec: codec)
    bridge.tearDown()

    XCTAssertEqual((read.first as? RegionMessage)?.timeZoneId, TimeZone.current.identifier)
    XCTAssertEqual(messenger.sentCount(channel("RegionFlutterApi", "changed")), 0)
  }

  func testRegionBridgeSendsANewTimeZone() throws {
    let messenger = FakeMessenger()
    let bridge = RegionBridge(messenger: messenger)
    let original = ProcessInfo.processInfo.environment["TZ"]
    let other = TimeZone.current.identifier == "Asia/Tokyo" ? "Europe/Paris" : "Asia/Tokyo"
    defer {
      if let original = original {
        setenv("TZ", original, 1)
      } else {
        unsetenv("TZ")
      }
      NSTimeZone.resetSystemTimeZone()
    }

    bridge.setUp()
    try bridge.listen(isListening: true)
    setenv("TZ", other, 1)
    post(.NSSystemTimeZoneDidChange)
    let seen = RegionObserver().current().timeZoneId
    drainMainQueue(self)
    try bridge.listen(isListening: false)
    bridge.tearDown()

    let sent = messenger.sentValues(
      channel("RegionFlutterApi", "changed"), codec: RegionHostApiSetup.codec)
    XCTAssertEqual(seen, other)
    XCTAssertEqual((sent.first as? RegionMessage)?.timeZoneId, other)
  }

  func testStorageBridgeAnswers() throws {
    let messenger = FakeMessenger()
    let bridge = StorageBridge(messenger: messenger)
    let codec = StorageHostApiSetup.codec

    bridge.setUp()
    let read = try XCTUnwrap(
      messenger.call(channel("StorageHostApi", "read"), arguments: [], codec: codec))
    _ = messenger.call(channel("StorageHostApi", "listen"), arguments: [true], codec: codec)
    let whileListened = try XCTUnwrap(
      messenger.call(channel("StorageHostApi", "read"), arguments: [], codec: codec))
    bridge.tearDown()

    let storage = try XCTUnwrap(read.first as? StorageMessage)
    XCTAssertGreaterThan(storage.totalBytes, 0)
    XCTAssertEqual((whileListened.first as? StorageMessage)?.totalBytes, storage.totalBytes)
  }

  func testMemoryBridgeAnswers() throws {
    let messenger = FakeMessenger()
    let bridge = MemoryBridge(messenger: messenger)
    let codec = MemoryHostApiSetup.codec

    bridge.setUp()
    let read = try XCTUnwrap(
      messenger.call(channel("MemoryHostApi", "read"), arguments: [], codec: codec))
    _ = messenger.call(channel("MemoryHostApi", "listen"), arguments: [true], codec: codec)
    _ = messenger.call(channel("MemoryHostApi", "listen"), arguments: [false], codec: codec)
    bridge.tearDown()

    let memory = try XCTUnwrap(read.first as? MemoryMessage)
    XCTAssertEqual(memory.totalBytes, Int64(ProcessInfo.processInfo.physicalMemory))
  }

  func testNetworkBridgeAnswersAndListens() throws {
    let messenger = FakeMessenger()
    let bridge = NetworkBridge(messenger: messenger)
    let codec = NetworkHostApiSetup.codec

    bridge.setUp()
    let read = try XCTUnwrap(
      messenger.call(channel("NetworkHostApi", "read"), arguments: [], codec: codec))
    let listen = messenger.call(channel("NetworkHostApi", "listen"), arguments: [true], codec: codec)
    drainMainQueue(self)
    _ = messenger.call(channel("NetworkHostApi", "listen"), arguments: [false], codec: codec)
    bridge.tearDown()

    XCTAssertNotNil(read.first as? NetworkMessage)
    XCTAssertEqual(listen?.count, 1)
  }

  func testEveryBridgeDropsItsChannelsOnTearDown() {
    let messenger = FakeMessenger()
    let parts: [BridgePart] = [
      NetworkBridge(messenger: messenger),
      BatteryBridge(messenger: messenger),
      StorageBridge(messenger: messenger),
      MemoryBridge(messenger: messenger),
      RegionBridge(messenger: messenger),
      IdentityBridge(messenger: messenger),
      LifecycleBridge(messenger: messenger, parts: { [] }),
    ]

    parts.forEach { $0.setUp() }
    let channels = messenger.handlers.count
    parts.forEach { $0.tearDown() }

    XCTAssertEqual(channels, 15)
    XCTAssertTrue(messenger.handlers.isEmpty)
  }

  func testAMalformedReadIsAnErrorNotACrash() throws {
    let messenger = FakeMessenger()
    let bridge = BatteryBridge(messenger: messenger)

    bridge.setUp()
    let answer = messenger.call(
      channel("BatteryHostApi", "read"), arguments: [1, 2, 3], codec: BatteryHostApiSetup.codec)
    bridge.tearDown()

    XCTAssertEqual(answer?.count, 1)
  }
}

class NetworkTests: XCTestCase {
  private let quick = ProbeTiming(
    pathSettling: 0.05, foregroundAge: 30, firstRetry: 0.1, longestRetry: 0.4, pathWait: 0.2)

  private func internet(
    _ answer: ProbeStub.Answer = ProbeStub.Answer(),
    visibility: AppVisibility = foregroundVisibility()
  ) throws -> (InternetObserver, InternetProbe) {
    ProbeStub.answer(answer)
    let network = NetworkObserver()
    guard network.currentPath()?.status == .satisfied else {
      throw XCTSkip("This machine has no network link.")
    }
    let probe = InternetProbe(protocolClasses: [ProbeStub.self])
    let observer = InternetObserver(network: network, probe: probe, visibility: visibility, timing: quick)
    return (observer, probe)
  }

  private func failing(_ code: URLError.Code = .timedOut) -> ProbeStub.Answer {
    var answer = ProbeStub.Answer()
    answer.failure = code
    return answer
  }

  private func verdict(_ status: Int, _ body: String, isCustom: Bool = false) -> ProbeVerdict? {
    let response = HTTPURLResponse(
      url: InternetProbe.defaultUrl, statusCode: status, httpVersion: nil, headerFields: nil)
    return InternetProbe.verdict(
      data: Data(body.utf8), response: response, error: nil, isCustom: isCustom)
  }

  func testTheSharedMonitorAnswersTheFirstReadWithoutBlocking() throws {
    let network = NetworkObserver()

    let started = Date()
    let first = network.currentPath()
    let firstDuration = Date().timeIntervalSince(started)
    let again = Date()
    let second = network.currentPath()
    let secondDuration = Date().timeIntervalSince(again)

    XCTAssertNotNil(first)
    XCTAssertLessThan(firstDuration, NetworkObserver.firstPathLimit + 0.05)
    XCTAssertLessThan(secondDuration, 0.005)
    XCTAssertEqual(second.map(NetworkPathSignature.init(path:)), first.map(NetworkPathSignature.init(path:)))
    XCTAssertTrue(network.isRunning)
    XCTAssertEqual(network.subscriberCount, 0)
    network.reset()
    XCTAssertFalse(network.isRunning)
    XCTAssertNil(network.knownPath)
  }

  func testTheSharedMonitorServesEverySubscriberAndStopsWhenUnused() {
    let network = NetworkObserver(idleLifetime: 0.1)
    let first = expectation(description: "first")
    let second = expectation(description: "second")
    first.assertForOverFulfill = false
    second.assertForOverFulfill = false

    let one = network.subscribe { first.fulfill() }
    let two = network.subscribe { second.fulfill() }
    wait(for: [first, second], timeout: 5)
    network.reset()
    let runsWhileSubscribed = network.isRunning
    network.unsubscribe(one)
    network.unsubscribe(two)
    pause(0.3)

    XCTAssertTrue(runsWhileSubscribed)
    XCTAssertFalse(network.isRunning)
    XCTAssertNil(network.knownPath)
  }

  func testTheSharedMonitorTellsWhenThePathIsKnown() {
    let network = NetworkObserver()
    let known = expectation(description: "known")
    let paths = Recorder<Bool>()

    network.whenPathKnown { path in
      paths.record(path != nil)
      known.fulfill()
    }
    wait(for: [known], timeout: 5)
    network.reset()

    XCTAssertEqual(paths.values, [true])
  }

  func testTheMessageFollowsThePath() throws {
    let path = try XCTUnwrap(NetworkObserver().currentPath())

    let plain = NetworkMessage(path: path, verdict: nil)
    let degraded = NetworkMessage(path: path, verdict: .degraded)
    let captive = NetworkMessage(path: path, verdict: .captive)

    XCTAssertEqual(plain.isMetered, path.isExpensive)
    XCTAssertEqual(plain.isConstrained, path.isConstrained)
    XCTAssertNil(plain.linkDownstreamKbps)
    if path.status == .satisfied {
      XCTAssertEqual(plain.reachability, .online)
      XCTAssertEqual(degraded.reachability, .degraded)
      XCTAssertEqual(captive.reachability, .captive)
      XCTAssertNotEqual(plain.transports, 0)
    } else {
      XCTAssertEqual(degraded.reachability, plain.reachability)
    }
    #if os(macOS)
      XCTAssertNil(plain.kind)
    #else
      XCTAssertNotNil(plain.kind)
    #endif
  }

  func testTheTransportsTellAVpnFromTheLink() {
    XCTAssertTrue(NetworkMessage.isVpn("utun3"))
    XCTAssertTrue(NetworkMessage.isVpn("ipsec0"))
    XCTAssertFalse(NetworkMessage.isVpn("en0"))
    XCTAssertFalse(NetworkMessage.isVpn("pdp_ip0"))
  }

  func testTheProbeJudgesTheAppleAnswer() {
    XCTAssertEqual(verdict(200, "<HTML><BODY>Success</BODY></HTML>"), .online)
    XCTAssertEqual(verdict(200, "<html>Hotel login</html>"), .captive)
    XCTAssertEqual(verdict(302, ""), .captive)
    XCTAssertEqual(verdict(511, ""), .captive)
    XCTAssertNil(verdict(500, ""))
  }

  func testTheProbeJudgesACustomAnswer() {
    XCTAssertEqual(verdict(204, "", isCustom: true), .online)
    XCTAssertEqual(verdict(200, "", isCustom: true), .online)
    XCTAssertEqual(verdict(200, "<html>login</html>", isCustom: true), .captive)
    XCTAssertEqual(verdict(307, "", isCustom: true), .captive)
    XCTAssertNil(verdict(404, "", isCustom: true))
  }

  func testTheProbeJudgesTheFailures() {
    for code in [URLError.Code.timedOut, .cannotFindHost, .cannotConnectToHost, .networkConnectionLost] {
      XCTAssertEqual(InternetProbe.verdict(of: URLError(code), isCustom: false), .degraded)
    }
    XCTAssertEqual(InternetProbe.verdict(of: URLError(.serverCertificateUntrusted), isCustom: false), .captive)
    XCTAssertNil(InternetProbe.verdict(of: URLError(.serverCertificateUntrusted), isCustom: true))
    XCTAssertNil(InternetProbe.verdict(of: URLError(.cancelled), isCustom: false))
    XCTAssertNil(InternetProbe.verdict(of: URLError(.appTransportSecurityRequiresSecureConnection), isCustom: true))
  }

  func testACustomProbeUrlGetsAUniqueQuery() throws {
    let url = try XCTUnwrap(URL(string: "https://api.example.com/generate_204?region=eu"))

    let unique = InternetProbe.unique(url)
    let items = URLComponents(url: unique, resolvingAgainstBaseURL: false)?.queryItems ?? []

    XCTAssertEqual(unique.host, "api.example.com")
    XCTAssertEqual(unique.path, "/generate_204")
    XCTAssertTrue(items.contains(URLQueryItem(name: "region", value: "eu")))
    XCTAssertEqual(items.filter { $0.name == "_probe" }.count, 1)
  }

  func testTheProbeLoadsTheAppleAddressAndRefusesRedirects() {
    let probe = InternetProbe(protocolClasses: [ProbeStub.self])
    var redirect = ProbeStub.Answer()
    redirect.status = 302
    redirect.body = ""
    ProbeStub.answer(redirect)
    let done = expectation(description: "probe")
    let verdicts = Recorder<ProbeVerdict?>()

    probe.run(customUrl: nil) { verdict in
      verdicts.record(verdict)
      done.fulfill()
    }
    wait(for: [done], timeout: 10)

    XCTAssertEqual(ProbeStub.urls, [InternetProbe.defaultUrl])
    XCTAssertEqual(verdicts.values.first ?? nil, .captive)
    XCTAssertFalse(probe.isRunning)
  }

  func testAListenedNetworkIsCheckedOnceAndStaysOnline() throws {
    let (observer, probe) = try internet()
    let changes = Counter()

    observer.start(onChange: changes.increment)
    waitUntil { probe.requestCount == 1 && !observer.isProbing }
    pause(0.3)
    let network = observer.current()
    observer.stop()

    XCTAssertEqual(probe.requestCount, 1)
    XCTAssertEqual(network?.reachability, .online)
    XCTAssertFalse(observer.hasScheduledProbe)
    XCTAssertGreaterThan(changes.count, 0)
  }

  func testAFailedProbeMarksTheNetworkDegradedAndBacksOff() throws {
    let (observer, probe) = try internet(failing())

    observer.start(onChange: {})
    waitUntil { observer.current()?.reachability == .degraded }
    let degraded = observer.current()
    waitUntil { probe.requestCount >= 3 }
    let retried = probe.requestCount
    observer.stop()
    let afterStop = probe.requestCount
    pause(0.5)

    XCTAssertEqual(degraded?.reachability, .degraded)
    XCTAssertNotEqual(degraded?.transports, 0)
    XCTAssertGreaterThanOrEqual(retried, 3)
    XCTAssertEqual(probe.requestCount, afterStop)
    XCTAssertFalse(observer.hasScheduledProbe)
  }

  func testALoginPageMarksTheNetworkCaptive() throws {
    var portal = ProbeStub.Answer()
    portal.body = "<html><form>Accept the terms</form></html>"
    let (observer, _) = try internet(portal)

    observer.start(onChange: {})
    waitUntil { observer.current()?.reachability == .captive }
    let network = observer.current()
    let retries = observer.hasScheduledProbe
    observer.stop()

    XCTAssertEqual(network?.reachability, .captive)
    XCTAssertTrue(retries)
  }

  func testTheNetworkComesBackOnlineWhenARetrySucceeds() throws {
    let (observer, probe) = try internet(failing(.cannotConnectToHost))

    observer.start(onChange: {})
    waitUntil { observer.current()?.reachability == .degraded }
    ProbeStub.answer(ProbeStub.Answer())
    waitUntil { observer.current()?.reachability == .online }
    let network = observer.current()
    let count = probe.requestCount
    pause(0.5)
    observer.stop()

    XCTAssertEqual(network?.reachability, .online)
    XCTAssertEqual(probe.requestCount, count)
    XCTAssertFalse(observer.hasScheduledProbe)
  }

  func testTheProbeUrlCanBeSetAndCleared() throws {
    var noContent = ProbeStub.Answer()
    noContent.status = 204
    noContent.body = ""
    let (observer, _) = try internet(noContent)
    let answered = Recorder<NetworkMessage>()

    observer.setProbeUrl("https://api.example.com/generate_204")
    let custom = expectation(description: "custom")
    observer.revalidate { network in
      answered.record(network)
      custom.fulfill()
    }
    wait(for: [custom], timeout: 10)
    let customUrls = ProbeStub.urls
    observer.setProbeUrl("ftp://api.example.com/file")
    ProbeStub.answer(ProbeStub.Answer())
    let fallback = expectation(description: "default")
    observer.revalidate { network in
      answered.record(network)
      fallback.fulfill()
    }
    wait(for: [fallback], timeout: 10)

    XCTAssertEqual(customUrls.first?.host, "api.example.com")
    XCTAssertTrue(customUrls.first?.query?.contains("_probe=") ?? false)
    XCTAssertEqual(ProbeStub.urls, [InternetProbe.defaultUrl])
    XCTAssertEqual(answered.values.map(\.reachability), [.online, .online])
  }

  func testRevalidateAnswersTheFreshVerdictWithoutListening() throws {
    let (observer, probe) = try internet(failing())
    let answered = Recorder<NetworkMessage>()

    let done = expectation(description: "revalidate")
    observer.revalidate { network in
      answered.record(network)
      done.fulfill()
    }
    wait(for: [done], timeout: 10)
    pause(0.3)

    XCTAssertEqual(answered.values.first?.reachability, .degraded)
    XCTAssertEqual(observer.current()?.reachability, .degraded)
    XCTAssertEqual(probe.requestCount, 1)
    XCTAssertFalse(observer.hasScheduledProbe)
  }

  func testRevalidateAnswersOfflineWhenNoPathComes() {
    let queue = DispatchQueue(label: "dev.caleb.daemon.test.network")
    queue.suspend()
    let network = NetworkObserver(queue: queue)
    let probe = InternetProbe(protocolClasses: [ProbeStub.self])
    let observer = InternetObserver(
      network: network, probe: probe, visibility: foregroundVisibility(), timing: quick)
    let answered = Recorder<NetworkMessage>()
    let done = expectation(description: "revalidate")

    let started = Date()
    observer.revalidate { network in
      answered.record(network)
      done.fulfill()
    }
    wait(for: [done], timeout: 5)
    let duration = Date().timeIntervalSince(started)
    network.reset()
    queue.resume()

    XCTAssertEqual(answered.values.map(\.reachability), [.offline])
    XCTAssertLessThan(duration, 2)
    XCTAssertEqual(probe.requestCount, 0)
  }

  func testTheStandardTimingBoundsTheWaitForAPath() {
    XCTAssertEqual(ProbeTiming.standard.pathWait, 3)
  }

  func testConcurrentRevalidationsShareOneProbe() throws {
    var slow = ProbeStub.Answer()
    slow.delay = 0.3
    let (observer, probe) = try internet(slow)
    let answered = Recorder<NetworkReachabilityMessage>()
    let first = expectation(description: "first")
    let second = expectation(description: "second")

    observer.revalidate { network in
      answered.record(network.reachability)
      first.fulfill()
    }
    observer.revalidate { network in
      answered.record(network.reachability)
      second.fulfill()
    }
    wait(for: [first, second], timeout: 10)

    XCTAssertEqual(probe.requestCount, 1)
    XCTAssertEqual(answered.values, [.online, .online])
  }

  func testConfirmClearsADegradedNetworkAndStopsTheRetries() throws {
    let (observer, probe) = try internet(failing())
    let changes = Counter()

    observer.start(onChange: changes.increment)
    waitUntil { observer.current()?.reachability == .degraded }
    let before = changes.count
    observer.confirm()
    let network = observer.current()
    let count = probe.requestCount
    pause(0.5)
    observer.stop()

    XCTAssertEqual(network?.reachability, .online)
    XCTAssertGreaterThan(changes.count, before)
    XCTAssertFalse(observer.hasScheduledProbe)
    XCTAssertEqual(probe.requestCount, count)
  }

  func testNothingIsProbedWhileTheNetworkIsNotListened() throws {
    let (observer, probe) = try internet()

    _ = observer.read()
    _ = observer.current()
    observer.confirm()
    observer.start(onChange: {})
    observer.stop()
    pause(0.3)

    XCTAssertEqual(probe.requestCount, 0)
    XCTAssertFalse(observer.hasScheduledProbe)
    XCTAssertEqual(observer.read().reachability, observer.current()?.reachability)
  }

  func testNothingIsProbedInTheBackground() throws {
    let visibility = foregroundVisibility()
    let (observer, probe) = try internet(failing(), visibility: visibility)

    observer.start(onChange: {})
    visibility.update(isForeground: false)
    pause(0.3)
    let inBackground = probe.requestCount
    visibility.update(isForeground: true)
    waitUntil { probe.requestCount >= 1 }
    waitUntil { observer.hasScheduledProbe }
    visibility.update(isForeground: false)
    let hidden = probe.requestCount
    pause(0.5)
    let stillHidden = probe.requestCount
    observer.stop()

    XCTAssertEqual(inBackground, 0)
    XCTAssertGreaterThanOrEqual(hidden, 1)
    XCTAssertEqual(stillHidden, hidden)
  }

  func testResetForgetsTheVerdictAndStopsEverything() throws {
    let (observer, probe) = try internet(failing())

    observer.start(onChange: {})
    waitUntil { observer.current()?.reachability == .degraded }
    observer.reset()
    let count = probe.requestCount
    pause(0.5)

    XCTAssertFalse(observer.isListening)
    XCTAssertFalse(observer.hasScheduledProbe)
    XCTAssertFalse(observer.isProbing)
    XCTAssertEqual(probe.requestCount, count)
    XCTAssertEqual(observer.current()?.reachability, .online)
  }

  func testTheBridgeListensWithASnapshotAndSendsTheVerdict() throws {
    let (observer, _) = try internet(failing())
    let messenger = FakeMessenger()
    let bridge = NetworkBridge(messenger: messenger, observer: observer)
    let codec = NetworkHostApiSetup.codec

    bridge.setUp()
    let started = messenger.call(channel("NetworkHostApi", "listen"), arguments: [true], codec: codec)
    waitUntil { messenger.sentCount(channel("NetworkFlutterApi", "changed")) > 0 }
    let revalidated = messenger.callAsync(
      channel("NetworkHostApi", "revalidate"), arguments: [], codec: codec, test: self)
    _ = messenger.call(channel("NetworkHostApi", "confirm"), arguments: [], codec: codec)
    waitUntil {
      let sent = messenger.sentValues(channel("NetworkFlutterApi", "changed"), codec: codec)
      return (sent.last as? NetworkMessage)?.reachability == .online
    }
    let stopped = messenger.call(channel("NetworkHostApi", "listen"), arguments: [false], codec: codec)
    bridge.tearDown()

    let snapshot = try XCTUnwrap(started?.first as? NetworkMessage)
    let sent = messenger.sentValues(channel("NetworkFlutterApi", "changed"), codec: codec)
      .compactMap { $0 as? NetworkMessage }
    XCTAssertEqual(snapshot.reachability, .online)
    XCTAssertEqual(sent.first?.reachability, .degraded)
    XCTAssertEqual(sent.last?.reachability, .online)
    XCTAssertEqual((revalidated?.first as? NetworkMessage)?.reachability, .degraded)
    XCTAssertEqual(stopped?.count, 1)
    XCTAssertNil(stopped?.first as? NetworkMessage)
    XCTAssertFalse(observer.isListening)
  }

  func testTheBridgeStoresTheProbeUrl() throws {
    var noContent = ProbeStub.Answer()
    noContent.status = 204
    noContent.body = ""
    let (observer, _) = try internet(noContent)
    let messenger = FakeMessenger()
    let bridge = NetworkBridge(messenger: messenger, observer: observer)
    let codec = NetworkHostApiSetup.codec

    bridge.setUp()
    _ = messenger.call(
      channel("NetworkHostApi", "setProbeUrl"), arguments: ["https://probe.example.com/204"], codec: codec)
    let answer = messenger.callAsync(
      channel("NetworkHostApi", "revalidate"), arguments: [], codec: codec, test: self)
    bridge.tearDown()

    XCTAssertEqual(ProbeStub.urls.first?.host, "probe.example.com")
    XCTAssertEqual((answer?.first as? NetworkMessage)?.reachability, .online)
  }
}

final class FakePart: BridgePart {
  private(set) var resets = 0

  func setUp() {}

  func tearDown() {}

  func reset() {
    resets += 1
  }
}

class LifecycleTests: XCTestCase {
  func testResetStopsEveryPartAndTheUnusedMonitor() throws {
    let messenger = FakeMessenger()
    let parts = [FakePart(), FakePart()]
    let network = NetworkObserver()
    let bridge = LifecycleBridge(messenger: messenger, network: network, parts: { parts })
    let reset = channel("LifecycleHostApi", "reset")

    bridge.setUp()
    _ = network.currentPath()
    let answer = messenger.call(reset, arguments: [], codec: LifecycleHostApiSetup.codec)
    bridge.tearDown()

    XCTAssertEqual(answer?.count, 1)
    XCTAssertEqual(parts.map(\.resets), [1, 1])
    XCTAssertFalse(network.isRunning)
    XCTAssertFalse(messenger.hasHandler(reset))
  }

  func testResetStopsAListenedBridge() throws {
    let messenger = FakeMessenger()
    let observer = InternetObserver(
      network: NetworkObserver(), probe: InternetProbe(protocolClasses: [ProbeStub.self]),
      visibility: foregroundVisibility())
    let network = NetworkBridge(messenger: messenger, observer: observer)
    let memory = MemoryBridge(messenger: messenger)
    let lifecycle = LifecycleBridge(messenger: messenger, parts: { [network, memory] })
    let codec = NetworkHostApiSetup.codec

    network.setUp()
    memory.setUp()
    lifecycle.setUp()
    _ = messenger.call(channel("NetworkHostApi", "listen"), arguments: [true], codec: codec)
    _ = messenger.call(channel("MemoryHostApi", "listen"), arguments: [true], codec: MemoryHostApiSetup.codec)
    let listened = observer.isListening
    _ = messenger.call(channel("LifecycleHostApi", "reset"), arguments: [], codec: LifecycleHostApiSetup.codec)
    let afterReset = observer.isListening
    let again = messenger.call(channel("NetworkHostApi", "listen"), arguments: [true], codec: codec)
    network.tearDown()
    memory.tearDown()
    lifecycle.tearDown()

    XCTAssertTrue(listened)
    XCTAssertFalse(afterReset)
    XCTAssertNotNil(again?.first as? NetworkMessage)
    XCTAssertFalse(observer.isListening)
    XCTAssertTrue(messenger.handlers.isEmpty)
  }
}

class MemoryPressureTests: XCTestCase {
  func testTheEventsMapToAPressure() {
    XCTAssertEqual(MemoryPressureObserver.pressure(of: .normal), .normal)
    XCTAssertEqual(MemoryPressureObserver.pressure(of: .warning), .warning)
    XCTAssertEqual(MemoryPressureObserver.pressure(of: .critical), .critical)
    XCTAssertEqual(MemoryPressureObserver.pressure(of: [.warning, .critical]), .critical)
    XCTAssertEqual(MemoryPressureObserver.pressure(ofSystemLevel: 1), .normal)
    XCTAssertEqual(MemoryPressureObserver.pressure(ofSystemLevel: 2), .warning)
    XCTAssertEqual(MemoryPressureObserver.pressure(ofSystemLevel: 4), .critical)
    XCTAssertNil(MemoryPressureObserver.pressure(ofSystemLevel: 0))
  }

  func testThePressureFollowsTheEventsWhileListened() {
    let observer = MemoryPressureObserver()
    let changes = Counter()

    observer.receive(.critical)
    let ignored = changes.count
    observer.start(onChange: changes.increment)
    let first = observer.current()
    observer.receive(.warning)
    let warning = observer.current()
    observer.receive(.critical)
    let critical = observer.current()
    observer.receive(.normal)
    let normal = observer.current()
    observer.stop()
    observer.receive(.critical)

    XCTAssertEqual(ignored, 0)
    XCTAssertNotNil(first)
    XCTAssertEqual(warning, .warning)
    XCTAssertEqual(critical, .critical)
    XCTAssertEqual(normal, .normal)
    XCTAssertEqual(changes.count, 3)
  }

  func testAMemoryWarningHoldsForAWhile() {
    let observer = MemoryPressureObserver(warningLifetime: 0.1)
    let changes = Counter()

    observer.start(onChange: changes.increment)
    observer.receive(.normal)
    observer.receiveWarning()
    let warned = observer.current()
    waitUntil { observer.current() == .normal }
    let calm = observer.current()
    observer.stop()

    XCTAssertEqual(warned, .warning)
    XCTAssertEqual(calm, .normal)
    XCTAssertEqual(changes.count, 3)
  }

  func testTheMemoryBridgeSnapshotCarriesThePressure() throws {
    let messenger = FakeMessenger()
    let bridge = MemoryBridge(messenger: messenger)
    let codec = MemoryHostApiSetup.codec

    bridge.setUp()
    let started = messenger.call(channel("MemoryHostApi", "listen"), arguments: [true], codec: codec)
    bridge.tearDown()

    let memory = try XCTUnwrap(started?.first as? MemoryMessage)
    XCTAssertNotNil(memory.pressure)
  }
}

class ForegroundTimerTests: XCTestCase {
  func testTheTimerPausesInTheBackground() {
    let visibility = foregroundVisibility()
    let timer = ForegroundTimer(interval: 60, firesOnForeground: true, visibility: visibility)
    let fires = Counter()

    let before = timer.isTicking
    timer.start(onFire: fires.increment)
    let started = timer.isTicking
    visibility.update(isForeground: false)
    let hidden = timer.isTicking
    visibility.update(isForeground: true)
    let shown = timer.isTicking
    timer.stop()

    XCTAssertFalse(before)
    XCTAssertTrue(started)
    XCTAssertFalse(hidden)
    XCTAssertTrue(shown)
    XCTAssertFalse(timer.isTicking)
    XCTAssertEqual(fires.count, 1)
  }

  func testTheVisibilityMeasuresTheTimeInTheBackground() {
    var now: TimeInterval = 100
    let visibility = AppVisibility(clock: { now }, isSystemForeground: { true })
    let hiddenFor = Recorder<TimeInterval>()

    visibility.start { isForeground, duration in
      if isForeground { hiddenFor.record(duration) }
    }
    visibility.update(isForeground: false)
    now = 145
    visibility.update(isForeground: true)
    visibility.update(isForeground: true)
    visibility.stop()

    XCTAssertEqual(hiddenFor.values, [45])
  }

  func testTheMemoryTimerOnlyRunsWhileListened() {
    let timer = ForegroundTimer(
      interval: MemoryObserver.refreshInterval, visibility: foregroundVisibility())
    let observer = MemoryObserver(timer: timer)

    let idle = observer.isRefreshing
    observer.start(onChange: {})
    let listened = observer.isRefreshing
    observer.stop()

    XCTAssertFalse(idle)
    XCTAssertTrue(listened)
    XCTAssertFalse(observer.isRefreshing)
  }

  func testTheStorageTimerOnlyRunsWhileListened() {
    let observer = StorageObserver(visibility: foregroundVisibility())

    let idle = observer.isTicking
    observer.start(onChange: {})
    let listened = observer.isTicking
    observer.stop()

    XCTAssertFalse(idle)
    XCTAssertTrue(listened)
    XCTAssertFalse(observer.isTicking)
  }
}

class IOSTests: XCTestCase {
  func testShakeDetectorNeedsTwoJoltsWithinTheWindow() {
    var detector = ShakeDetector()

    XCTAssertFalse(detector.isShake(at: 0, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 0.1, magnitude: 1))
    XCTAssertTrue(detector.isShake(at: 0.4, magnitude: 3))
  }

  func testShakeDetectorIgnoresJoltsTooFarApart() {
    var detector = ShakeDetector()

    XCTAssertFalse(detector.isShake(at: 0, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 0.1, magnitude: 1))
    XCTAssertFalse(detector.isShake(at: 0.6, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 0.7, magnitude: 1))
    XCTAssertTrue(detector.isShake(at: 1.0, magnitude: 3))
  }

  func testShakeDetectorIgnoresMagnitudesAtTheThreshold() {
    var detector = ShakeDetector()

    XCTAssertFalse(detector.isShake(at: 0, magnitude: 2.5))
    XCTAssertFalse(detector.isShake(at: 0.1, magnitude: 1))
    XCTAssertFalse(detector.isShake(at: 0.2, magnitude: 2.5))
  }

  func testShakeDetectorCountsOneJoltPerCrossing() {
    var detector = ShakeDetector()

    XCTAssertFalse(detector.isShake(at: 0, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 0.02, magnitude: 3.5))
    XCTAssertFalse(detector.isShake(at: 0.04, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 0.06, magnitude: 1))
    XCTAssertTrue(detector.isShake(at: 0.08, magnitude: 3))
  }

  func testShakeDetectorIgnoresJoltsDuringTheCooldown() {
    var detector = ShakeDetector()

    _ = detector.isShake(at: 0, magnitude: 3)
    _ = detector.isShake(at: 0.05, magnitude: 1)
    XCTAssertTrue(detector.isShake(at: 0.1, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 0.2, magnitude: 1))
    XCTAssertFalse(detector.isShake(at: 0.3, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 0.4, magnitude: 1))
    XCTAssertFalse(detector.isShake(at: 0.5, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 1.05, magnitude: 1))
    XCTAssertFalse(detector.isShake(at: 1.1, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 1.15, magnitude: 1))
    XCTAssertTrue(detector.isShake(at: 1.2, magnitude: 3))
  }

  func testShakeDetectorResetForgetsJoltsAndCooldown() {
    var detector = ShakeDetector()

    _ = detector.isShake(at: 0, magnitude: 3)
    _ = detector.isShake(at: 0.05, magnitude: 1)
    XCTAssertTrue(detector.isShake(at: 0.1, magnitude: 3))
    detector.reset()

    XCTAssertFalse(detector.isShake(at: 0.15, magnitude: 3))
    XCTAssertFalse(detector.isShake(at: 0.2, magnitude: 1))
    XCTAssertTrue(detector.isShake(at: 0.25, magnitude: 3))
  }

  func testShakeDetectorReportsEveryShakeOfALongShaking() {
    var detector = ShakeDetector()
    var shakes = 0

    for step in 0..<200 {
      let time = Double(step) * 0.04
      if detector.isShake(at: time, magnitude: step % 2 == 0 ? 3.2 : 0.4) {
        shakes += 1
      }
    }

    XCTAssertEqual(shakes, 8)
  }

  func testThermalObserverReadsTheSystemState() {
    let expected: ThermalStateMessage
    switch ProcessInfo.processInfo.thermalState {
    case .nominal: expected = .nominal
    case .fair: expected = .fair
    case .serious: expected = .serious
    case .critical: expected = .critical
    @unknown default: expected = .unknown
    }

    XCTAssertEqual(ThermalObserver().current(), expected)
  }

  func testThermalObserverReportsChangesWhileStarted() {
    let observer = ThermalObserver()
    let changes = Counter()

    observer.start(onChange: changes.increment)
    observer.start(onChange: changes.increment)
    post(ProcessInfo.thermalStateDidChangeNotification)
    observer.stop()
    observer.stop()
    post(ProcessInfo.thermalStateDidChangeNotification)

    XCTAssertEqual(changes.count, 1)
  }

  func testClockEventsObserverReportsClockAndZoneChanges() {
    let observer = ClockEventsObserver()
    let changes = Counter()

    observer.start(onChange: changes.increment)
    observer.start(onChange: changes.increment)
    post(.NSSystemClockDidChange)
    post(.NSSystemTimeZoneDidChange)
    observer.stop()
    post(.NSSystemClockDidChange)

    XCTAssertEqual(changes.count, 2)
  }

  func testClockEventsBridgeSendsEachChangeWhileListened() {
    let messenger = FakeMessenger()
    let bridge = ClockEventsBridge(messenger: messenger)
    let listen = channel("ClockEventsHostApi", "listen")
    let codec = ClockEventsHostApiSetup.codec

    bridge.setUp()
    _ = messenger.call(listen, arguments: [true], codec: codec)
    _ = messenger.call(listen, arguments: [true], codec: codec)
    post(.NSSystemClockDidChange)
    post(.NSSystemTimeZoneDidChange)
    drainMainQueue(self)
    _ = messenger.call(listen, arguments: [false], codec: codec)
    post(.NSSystemClockDidChange)
    drainMainQueue(self)
    bridge.tearDown()

    XCTAssertEqual(messenger.sentCount(channel("ClockEventsFlutterApi", "changed")), 2)
    XCTAssertFalse(messenger.hasHandler(listen))
  }

  func testPeripheralsObserverReadsAndFollowsControllers() {
    let observer = PeripheralsObserver()
    let changes = Counter()

    let peripherals = observer.current()
    observer.start(onChange: changes.increment)
    observer.start(onChange: changes.increment)
    post(.GCControllerDidConnect)
    post(.GCControllerDidDisconnect)
    post(.GCKeyboardDidConnect)
    post(.GCKeyboardDidDisconnect)
    post(.GCMouseDidConnect)
    post(.GCMouseDidDisconnect)
    observer.stop()
    post(.GCControllerDidConnect)

    XCTAssertEqual(peripherals.hasGamepad, !GCController.controllers().isEmpty)
    XCTAssertEqual(changes.count, 6)
  }

  func testHdrObserverReadsTheScreen() {
    let observer = HdrObserver()
    let changes = Counter()

    let hdr = observer.current()
    observer.start(onChange: changes.increment)
    observer.start(onChange: changes.increment)
    post(UIScreen.modeDidChangeNotification)
    post(UIScreen.didConnectNotification)
    post(UIScreen.didDisconnectNotification)
    observer.stop()
    post(UIScreen.modeDidChangeNotification)

    if #available(iOS 16.0, *) {
      XCTAssertEqual(hdr, UIScreen.main.potentialEDRHeadroom > 1)
    } else {
      XCTAssertNil(hdr)
    }
    XCTAssertEqual(changes.count, 3)
  }

  func testDataSaverObserverKnowsAtTheFirstRead() {
    XCTAssertNotNil(DataSaverObserver().current())
  }

  func testDataSaverObserverFollowsThePath() {
    let observer = DataSaverObserver(network: NetworkObserver())
    let changed = expectation(description: "path")
    changed.assertForOverFulfill = false

    observer.start { changed.fulfill() }
    wait(for: [changed], timeout: 5)
    let isConstrained = observer.current()
    observer.stop()

    XCTAssertNotNil(isConstrained)
  }

  func testAudioObserverReadsTheVolume() throws {
    let observer = AudioObserver()
    let changes = Counter()

    let audio = try XCTUnwrap(observer.current())
    observer.start(onChange: changes.increment)
    observer.start(onChange: changes.increment)
    post(AVAudioSession.routeChangeNotification)
    observer.stop()
    observer.stop()
    post(AVAudioSession.routeChangeNotification)

    XCTAssertTrue((0...1).contains(audio.volume))
    XCTAssertEqual(changes.count, 1)
  }

  func testAccessObserverReadsWithoutAsking() {
    let observer = AccessObserver()
    let read = expectation(description: "access")
    let access = Recorder<AccessMessage>()

    XCTAssertNil(observer.current())
    observer.read { message in
      access.record(message)
      read.fulfill()
    }
    wait(for: [read], timeout: 15)

    XCTAssertEqual(access.values.count, 1)
    XCTAssertEqual(observer.current(), access.values.first)
    XCTAssertNotNil(access.values.first?.hasPasscode)
  }

  func testAccessObserverRefreshesWhenTheAppBecomesActive() {
    let observer = AccessObserver()
    let refreshed = expectation(description: "refresh")

    observer.start { refreshed.fulfill() }
    post(UIApplication.didBecomeActiveNotification)
    wait(for: [refreshed], timeout: 15)
    observer.stop()

    XCTAssertNotNil(observer.current())
  }

  func testBatteryObserverRestoresMonitoring() {
    let device = UIDevice.current
    let before = device.isBatteryMonitoringEnabled
    let observer = BatteryObserver()
    let changes = Counter()

    let battery = observer.current()
    let afterRead = device.isBatteryMonitoringEnabled
    observer.start(onChange: changes.increment)
    post(UIDevice.batteryLevelDidChangeNotification)
    post(UIDevice.batteryStateDidChangeNotification)
    post(.NSProcessInfoPowerStateDidChange)
    observer.stop()
    observer.stop()
    post(UIDevice.batteryLevelDidChangeNotification)

    XCTAssertEqual(afterRead, before)
    XCTAssertEqual(device.isBatteryMonitoringEnabled, before)
    XCTAssertEqual(changes.count, 3)
    if let level = battery.level {
      XCTAssertTrue((0...100).contains(level))
    }
  }

  func testShakeBridgeListensWithoutAnAccelerometer() {
    let messenger = FakeMessenger()
    let bridge = ShakeBridge(messenger: messenger)
    let listen = channel("ShakeHostApi", "listen")
    let codec = ShakeHostApiSetup.codec

    bridge.setUp()
    let started = messenger.call(listen, arguments: [true], codec: codec)
    let stopped = messenger.call(listen, arguments: [false], codec: codec)
    bridge.tearDown()

    XCTAssertEqual(started?.count, 1)
    XCTAssertEqual(stopped?.count, 1)
    XCTAssertEqual(messenger.sentCount(channel("ShakeFlutterApi", "shaken")), 0)
  }

  func testPhoneBridgesAnswerOverTheirChannels() throws {
    let messenger = FakeMessenger()
    let parts: [BridgePart] = [
      ThermalBridge(messenger: messenger),
      AudioBridge(messenger: messenger),
      DataSaverBridge(messenger: messenger),
      HdrBridge(messenger: messenger),
      PeripheralsBridge(messenger: messenger),
    ]

    parts.forEach { $0.setUp() }
    let thermal = messenger.call(
      channel("ThermalHostApi", "read"), arguments: [], codec: ThermalHostApiSetup.codec)
    let audio = messenger.call(
      channel("AudioHostApi", "read"), arguments: [], codec: AudioHostApiSetup.codec)
    let dataSaver = messenger.call(
      channel("DataSaverHostApi", "read"), arguments: [], codec: DataSaverHostApiSetup.codec)
    let hdr = messenger.call(
      channel("HdrHostApi", "read"), arguments: [], codec: HdrHostApiSetup.codec)
    let peripherals = messenger.call(
      channel("PeripheralsHostApi", "read"), arguments: [], codec: PeripheralsHostApiSetup.codec)
    parts.forEach { $0.tearDown() }

    XCTAssertEqual(
      (try XCTUnwrap(thermal?.first) as? ThermalMessage)?.state, ThermalObserver().current())
    XCTAssertNotNil(try XCTUnwrap(audio?.first) as? AudioMessage)
    XCTAssertEqual(dataSaver?.count, 1)
    XCTAssertEqual(hdr?.count, 1)
    XCTAssertEqual(
      try XCTUnwrap(peripherals?.first) as? PeripheralsMessage, PeripheralsObserver().current())
    XCTAssertTrue(messenger.handlers.isEmpty)
  }

  func testAccessBridgeAnswersAsynchronously() throws {
    let messenger = FakeMessenger()
    let bridge = AccessBridge(messenger: messenger)

    bridge.setUp()
    let answer = try XCTUnwrap(
      messenger.callAsync(
        channel("AccessHostApi", "read"), arguments: [], codec: AccessHostApiSetup.codec,
        test: self))
    bridge.tearDown()

    XCTAssertNotNil(answer.first as? AccessMessage)
  }

  func testEveryPhoneBridgeDropsItsChannelsOnTearDown() {
    let messenger = FakeMessenger()
    let parts: [BridgePart] = [
      NetworkBridge(messenger: messenger),
      BatteryBridge(messenger: messenger),
      StorageBridge(messenger: messenger),
      MemoryBridge(messenger: messenger),
      PeripheralsBridge(messenger: messenger),
      RegionBridge(messenger: messenger),
      IdentityBridge(messenger: messenger),
      ThermalBridge(messenger: messenger),
      AudioBridge(messenger: messenger),
      DataSaverBridge(messenger: messenger),
      HdrBridge(messenger: messenger),
      ShakeBridge(messenger: messenger),
      AccessBridge(messenger: messenger),
      ClockEventsBridge(messenger: messenger),
      LifecycleBridge(messenger: messenger, parts: { [] }),
    ]

    parts.forEach { $0.setUp() }
    let channels = messenger.handlers.count
    parts.forEach { $0.tearDown() }

    XCTAssertEqual(channels, 29)
    XCTAssertTrue(messenger.handlers.isEmpty)
  }

  func testDataSaverSharesTheNetworkMonitor() {
    let network = NetworkObserver()
    let observer = DataSaverObserver(network: network)
    let changed = expectation(description: "path")
    changed.assertForOverFulfill = false

    observer.start { changed.fulfill() }
    observer.start { changed.fulfill() }
    wait(for: [changed], timeout: 5)
    let subscribers = network.subscriberCount
    let isConstrained = observer.current()
    observer.stop()

    XCTAssertEqual(subscribers, 1)
    XCTAssertEqual(network.subscriberCount, 0)
    XCTAssertEqual(isConstrained, network.knownPath?.isConstrained)
  }

  func testBatteryMonitoringIsLeftOnWhenSomeoneElseTurnedItOn() throws {
    let device = UIDevice.current
    let before = device.isBatteryMonitoringEnabled
    defer { device.isBatteryMonitoringEnabled = before }
    let observer = BatteryObserver()

    device.isBatteryMonitoringEnabled = true
    guard device.isBatteryMonitoringEnabled else {
      throw XCTSkip("This simulator ignores battery monitoring.")
    }
    _ = observer.current()
    observer.start(onChange: {})
    observer.stop()
    let keptOn = device.isBatteryMonitoringEnabled
    device.isBatteryMonitoringEnabled = false
    observer.start(onChange: {})
    let onWhileListened = device.isBatteryMonitoringEnabled
    observer.stop()

    XCTAssertTrue(keptOn)
    XCTAssertTrue(onWhileListened)
    XCTAssertFalse(device.isBatteryMonitoringEnabled)
  }

  func testShakeSamplingPausesInTheBackground() throws {
    let visibility = foregroundVisibility()
    let observer = ShakeObserver(visibility: visibility)
    guard MotionHub.shared.isAccelerometerAvailable else {
      throw XCTSkip("No accelerometer on this device.")
    }

    observer.start(onShake: {})
    let sampling = observer.isSampling
    visibility.update(isForeground: false)
    let hidden = observer.isSampling
    visibility.update(isForeground: true)
    let shown = observer.isSampling
    observer.stop()

    XCTAssertTrue(sampling)
    XCTAssertFalse(hidden)
    XCTAssertTrue(shown)
    XCTAssertFalse(observer.isSampling)
  }

  func testThePluginRegistersOnAnEngine() throws {
    let engine = FlutterEngine(name: "fiber-services-test")
    XCTAssertTrue(engine.run())
    defer { engine.destroyContext() }
    let registrar = try XCTUnwrap(engine.registrar(forPlugin: "FiberServicesPluginTest"))

    FiberServicesPlugin.register(with: registrar)

    XCTAssertTrue(engine.valuePublished(byPlugin: "FiberServicesPluginTest") is FiberServicesPlugin)
  }
}

final class JobsWakeTests: XCTestCase {
  private func wake(_ mask: Int, at seconds: TimeInterval) -> WakeRequest {
    WakeRequest(mask: mask, at: Date(timeIntervalSince1970: seconds), isExpedited: false)
  }

  func testPlanReadsTheWakesItUnderstandsAndSkipsTheOthers() {
    let wakes = WakeRequest.list(from: [
      "wakes": [
        ["mask": 3, "at": 5000, "isExpedited": true],
        ["mask": "x", "at": 1],
        "broken",
      ]
    ])

    XCTAssertEqual(wakes, [WakeRequest(mask: 3, at: Date(timeIntervalSince1970: 5), isExpedited: true)])
    XCTAssertEqual(WakeRequest.list(from: nil), [])
  }

  func testSubmissionAsksForNothingWithoutWakes() {
    XCTAssertEqual(WakeSubmission.of([]), WakeSubmission(refreshAt: nil, processing: nil))
  }

  func testSubmissionAsksForBothTasksAtTheEarliestWake() {
    let submission = WakeSubmission.of([
      wake(WakeRequirement.charging, at: 50),
      wake(WakeRequirement.network, at: 10),
    ])

    XCTAssertEqual(submission.refreshAt, Date(timeIntervalSince1970: 10))
    XCTAssertEqual(
      submission.processing,
      WakeSubmission.Processing(at: Date(timeIntervalSince1970: 10), requiresNetwork: true, requiresPower: false)
    )
  }

  func testSubmissionAsksForPowerOnlyWhenEveryWakeNeedsIt() {
    let all = WakeSubmission.of([wake(WakeRequirement.charging, at: 1), wake(WakeRequirement.charging | 1, at: 2)])
    let some = WakeSubmission.of([wake(WakeRequirement.charging, at: 1), wake(0, at: 2)])

    XCTAssertEqual(all.processing?.requiresPower, true)
    XCTAssertEqual(some.processing?.requiresPower, false)
  }

  func testSubmissionCountsTheUnmeteredNetworkAsANetwork() {
    let submission = WakeSubmission.of([wake(WakeRequirement.unmeteredNetwork, at: 1)])

    XCTAssertEqual(submission.processing?.requiresNetwork, true)
  }

  func testSubmitterReplacesTheRequestsAndReportsTheFailures() {
    final class Recorder: WakeTaskScheduler {
      var calls: [String] = []
      func submitRefresh(at date: Date) throws {
        calls.append("refresh \(Int(date.timeIntervalSince1970))")
      }
      func submitProcessing(_ processing: WakeSubmission.Processing) throws {
        calls.append("processing \(Int(processing.at.timeIntervalSince1970))")
        throw NSError(domain: "test", code: 1)
      }
      func cancelAll() {
        calls.append("cancel")
      }
    }
    let recorder = Recorder()

    let failures = WakeSubmitter(scheduler: recorder).apply([wake(0, at: 7)])

    XCTAssertEqual(recorder.calls, ["cancel", "refresh 7", "processing 7"])
    XCTAssertEqual(failures.count, 1)
  }

  func testConditionsTellWhatTheDeviceOffers() {
    let wifi = WakeConditions.mask(
      isOnline: true, isExpensive: false, isConstrained: false, isCharging: false,
      batteryLevel: 0.8, freeBytes: 50, totalBytes: 100)
    let cellular = WakeConditions.mask(
      isOnline: true, isExpensive: true, isConstrained: false, isCharging: true,
      batteryLevel: 0.05, freeBytes: 4, totalBytes: 100)

    XCTAssertEqual(
      wifi,
      WakeRequirement.network | WakeRequirement.unmeteredNetwork | WakeRequirement.batteryNotLow
        | WakeRequirement.storageNotLow)
    XCTAssertEqual(cellular, WakeRequirement.network | WakeRequirement.charging | WakeRequirement.batteryNotLow)
  }

  func testConditionsCountALowBatteryOnlyWhenNotCharging() {
    let low = WakeConditions.mask(
      isOnline: false, isExpensive: false, isConstrained: false, isCharging: false,
      batteryLevel: 0.1, freeBytes: 0, totalBytes: 0)

    XCTAssertEqual(low & WakeRequirement.batteryNotLow, 0)
    XCTAssertEqual(low & WakeRequirement.storageNotLow, WakeRequirement.storageNotLow)
  }

  func testWakeLetsAttemptsStartForHalfItsBudget() {
    let start = Date(timeIntervalSince1970: 100)

    let refresh = WakeMessage.starting(id: "w", at: start, kind: .refresh, met: 1)

    XCTAssertEqual(refresh.deadline, Date(timeIntervalSince1970: 130))
    XCTAssertEqual(refresh.startUntil, Date(timeIntervalSince1970: 115))
    XCTAssertEqual(refresh.arguments["deadline"] as? Int64, 130_000)
    XCTAssertEqual(refresh.arguments["met"] as? Int, 1)
  }

  func testWakeCarriesTheOptionsOfTheDiagnosticsTheAppSaved() {
    let defaults = UserDefaults(suiteName: "fiber_services.tests.diagnostics")!
    defaults.removePersistentDomain(forName: "fiber_services.tests.diagnostics")
    let settings = WakeSettings(defaults: defaults)
    settings.save(WakeSettings.EntryPoint(library: "package:app/gen/services.g.dart", name: "run", diagnostics: "{}"))

    let wake = WakeMessage.starting(
      id: "w", at: Date(), kind: .processing, met: 0, diagnostics: settings.entryPoint?.diagnostics)

    XCTAssertEqual(settings.entryPoint?.diagnostics, "{}")
    XCTAssertEqual(wake.arguments["diagnostics"] as? String, "{}")
  }

  func testReportReadsHowTheWakeEnded() {
    let drained = WakeReport.of(["end": "drained", "wakes": [["mask": 0, "at": 1000]]])

    XCTAssertTrue(drained.isDrained)
    XCTAssertEqual(drained.wakes.count, 1)
    XCTAssertTrue(WakeReport.of(["end": "paused"]).isPaused)
    XCTAssertEqual(WakeReport.of(["end": "unavailable"]), .unavailable)
    XCTAssertEqual(WakeReport.of(nil), .unavailable)
  }

  func testSetupListsWhatIsMissing() {
    let identifiers = WakeIdentifiers(bundleIdentifier: "app")

    let nothing = WakeSetup.problem(isCalled: false, isRegistered: false, info: [:], identifiers: identifiers)

    XCTAssertNotNil(nothing)
    XCTAssertTrue(nothing!.contains("FiberServicesPlugin.registerBackgroundJobs"))
    XCTAssertTrue(nothing!.contains("UIBackgroundModes: fetch, processing"))
    XCTAssertTrue(nothing!.contains("app.fiber.jobs.refresh, app.fiber.jobs.processing"))
  }

  func testSetupIsCompleteWithTheLineAndTheKeys() {
    let identifiers = WakeIdentifiers(bundleIdentifier: "app")
    let info: [String: Any] = [
      "UIBackgroundModes": ["fetch", "processing"],
      "BGTaskSchedulerPermittedIdentifiers": [identifiers.refresh, identifiers.processing],
    ]

    XCTAssertNil(WakeSetup.problem(isCalled: true, isRegistered: true, info: info, identifiers: identifiers))
    XCTAssertNotNil(WakeSetup.problem(isCalled: true, isRegistered: false, info: info, identifiers: identifiers))
  }

  func testTheExampleIsSetUpForTheBackgroundJobs() {
    XCTAssertNil(WakeHost.shared.setupProblem)
  }

  func testSettingsKeepTheEntryPointAndThePlan() {
    let defaults = UserDefaults(suiteName: "fiber_services.tests.\(UUID().uuidString)")!
    let settings = WakeSettings(defaults: defaults)

    settings.save(WakeSettings.EntryPoint(library: "package:app/gen/services.g.dart", name: "run"))
    settings.save(plan: [wake(1, at: 3)])

    XCTAssertEqual(settings.entryPoint, WakeSettings.EntryPoint(library: "package:app/gen/services.g.dart", name: "run"))
    XCTAssertEqual(settings.plan, [wake(1, at: 3)])
  }
}

final class JobsWakeIntegrationTests: XCTestCase {
  private func waitForTheApp() {
    let ready = expectation(
      for: NSPredicate { _, _ in WakeHost.shared.isAppReady && WakeHost.shared.settings.entryPoint != nil },
      evaluatedWith: nil)
    wait(for: [ready], timeout: 120)
  }

  private func report(_ run: (@escaping (WakeReport?) -> Void) -> Void) -> WakeReport? {
    let ended = expectation(description: "wake")
    var answer: WakeReport?
    run { report in
      answer = report
      ended.fulfill()
    }
    wait(for: [ended], timeout: 120)
    return answer
  }

  func testAWakeRunsInTheAppWhileItRuns() {
    waitForTheApp()
    let wake = WakeMessage.starting(id: "in-app", at: Date(), kind: .processing, met: 31)

    let report = report { WakeHost.shared.run(wake, completion: $0) }

    XCTAssertEqual(report?.isDrained, true)
  }

  func testAWakeRunsInAnEngineOfItsOwn() {
    waitForTheApp()
    let wake = WakeMessage.starting(id: "headless", at: Date(), kind: .processing, met: 31)

    let report = report { WakeHost.shared.runHeadless(wake, completion: $0) }

    XCTAssertEqual(report?.isDrained, true)
  }

  func testTheSystemLaunchesTheRegisteredTask() throws {
    waitForTheApp()
    let before = WakeHost.shared.endedWakeCount
    let selector = NSSelectorFromString("_simulateLaunchForTaskWithIdentifier:")
    try XCTSkipUnless(BGTaskScheduler.shared.responds(to: selector), "No simulated launch on this system.")

    do {
      try SystemWakeScheduler(identifiers: WakeHost.shared.identifiers).submitRefresh(at: Date())
    } catch {
      throw XCTSkip("This system keeps no background task: \(error).")
    }

    BGTaskScheduler.shared.perform(selector, with: WakeHost.shared.identifiers.refresh)

    let ended = expectation(
      for: NSPredicate { _, _ in WakeHost.shared.endedWakeCount > before }, evaluatedWith: nil)
    wait(for: [ended], timeout: 30)
  }
}

final class FakePermissionHandler: PermissionKindHandler {
  var reading = PermissionReading(status: .notDetermined)

  var usageKeys: [String] { [] }

  func read(completion: @escaping (PermissionReading) -> Void) {
    completion(reading)
  }

  func request(_ request: PermissionRequestMessage, completion: @escaping () -> Void) {
    completion()
  }
}

final class PermissionsTests: XCTestCase {
  private let changed = "dev.flutter.pigeon.permissions.PermissionsFlutterApi.changed"
  private let activeNotification = UIApplication.didBecomeActiveNotification

  private func followedCamera(_ handler: FakePermissionHandler, on messenger: FakeMessenger) throws -> PermissionsBridge {
    let bridge = PermissionsBridge(messenger: messenger, makeHandler: { kind in kind == "camera" ? handler : nil })
    bridge.setUp()
    try bridge.follow(kinds: ["camera"])
    drainMainQueue(self)
    return bridge
  }

  private func sentStates(_ messenger: FakeMessenger) -> [PermissionStateMessage] {
    messenger.sentValues(changed, codec: PermissionsHostApiSetup.codec).compactMap { $0 as? [PermissionStateMessage] }
      .flatMap { $0 }
  }

  func testAPermissionChangedOutsideTheAppIsSentWhenTheAppIsActiveAgain() throws {
    let messenger = FakeMessenger()
    let handler = FakePermissionHandler()
    let bridge = try followedCamera(handler, on: messenger)
    defer { bridge.tearDown() }

    handler.reading = PermissionReading(status: .granted)
    post(activeNotification)
    waitUntil { messenger.sentCount(changed) == 1 }

    XCTAssertEqual(sentStates(messenger).map(\.status), [.granted])
    XCTAssertEqual(sentStates(messenger).map(\.kind), ["camera"])
  }

  func testNothingIsSentWhenNoPermissionChanged() throws {
    let messenger = FakeMessenger()
    let handler = FakePermissionHandler()
    let bridge = try followedCamera(handler, on: messenger)
    defer { bridge.tearDown() }

    post(activeNotification)
    pause(0.3)

    XCTAssertEqual(messenger.sentCount(changed), 0)
  }

  func testEachChangeIsSentOnce() throws {
    let messenger = FakeMessenger()
    let handler = FakePermissionHandler()
    let bridge = try followedCamera(handler, on: messenger)
    defer { bridge.tearDown() }

    handler.reading = PermissionReading(status: .permanentlyDenied)
    post(activeNotification)
    waitUntil { messenger.sentCount(changed) == 1 }
    post(activeNotification)
    pause(0.3)
    handler.reading = PermissionReading(status: .granted)
    post(activeNotification)
    waitUntil { messenger.sentCount(changed) == 2 }

    XCTAssertEqual(sentStates(messenger).map(\.status), [.permanentlyDenied, .granted])
  }

  func testAStatusTheAppAlreadyReadIsNotSentAgain() throws {
    let messenger = FakeMessenger()
    let handler = FakePermissionHandler()
    let bridge = try followedCamera(handler, on: messenger)
    defer { bridge.tearDown() }
    handler.reading = PermissionReading(status: .granted)
    let read = expectation(description: "read")

    Task { @MainActor in
      _ = try await bridge.read(kind: "camera")
      read.fulfill()
    }
    wait(for: [read], timeout: 5)
    post(activeNotification)
    pause(0.3)

    XCTAssertEqual(messenger.sentCount(changed), 0)
  }

  func testTheLocationReadingFollowsTheAuthorization() {
    let always = LocationHandler.reading(status: 3, accuracy: 0)
    let reduced = LocationHandler.reading(status: 4, accuracy: 1)

    XCTAssertEqual(LocationHandler.reading(status: 0, accuracy: 0).status, .notDetermined)
    XCTAssertEqual(LocationHandler.reading(status: 2, accuracy: 0).status, .permanentlyDenied)
    XCTAssertTrue(always.isAlways && always.isPrecise)
    XCTAssertEqual(reduced.status, .granted)
    XCTAssertFalse(reduced.isAlways || reduced.isPrecise)
  }

  func testAPreciseLocationNeedsItsPurposeKey() {
    let handler = LocationHandler()
    let request = PermissionRequestMessage(
      kind: "location", isPrecise: true, isAlways: false, isWriteOnly: false, isProvisional: false, uses: [])

    let keys = handler.usageKeys(for: request)

    XCTAssertTrue(keys.contains("NSLocationTemporaryUsageDescriptionDictionary/FiberPrecise"))
    XCTAssertFalse(UsageKeys.areDeclared(["NSLocationTemporaryUsageDescriptionDictionary/FiberPrecise"]))
  }
}
