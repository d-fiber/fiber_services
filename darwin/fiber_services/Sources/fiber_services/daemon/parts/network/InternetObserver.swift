import Foundation
import Network

final class InternetObserver: @unchecked Sendable {
  private let network: NetworkObserver
  private let probe: InternetProbe
  private let visibility: AppVisibility
  private let timing: ProbeTiming

  private var customUrl: URL?
  private var verdict: ProbeVerdict?
  private var verdictSignature: NetworkPathSignature?
  private var lastSignature: NetworkPathSignature?
  private var probedSignature: NetworkPathSignature?
  private var confirmations = 0
  private var nextRetry: TimeInterval?
  private var scheduledProbe: DispatchWorkItem?
  private var probesOnForeground = false
  private var subscriber: Int?
  private var onChange: (() -> Void)?
  private var waiters: [(NetworkMessage) -> Void] = []

  init(
    network: NetworkObserver = .shared,
    probe: InternetProbe = InternetProbe(),
    visibility: AppVisibility = AppVisibility(),
    timing: ProbeTiming = .standard
  ) {
    self.network = network
    self.probe = probe
    self.visibility = visibility
    self.timing = timing
  }

  deinit {
    stop()
  }

  var isListening: Bool {
    onChange != nil
  }

  var hasScheduledProbe: Bool {
    scheduledProbe != nil
  }

  var isProbing: Bool {
    probe.isRunning
  }

  func current() -> NetworkMessage? {
    guard let path = network.currentPath() else { return nil }
    return message(for: path)
  }

  func read() -> NetworkMessage {
    current() ?? NetworkMessage.assumedOnline
  }

  func start(onChange: @escaping () -> Void) {
    guard self.onChange == nil else { return }
    self.onChange = onChange
    subscriber = network.subscribe { [weak self] in self?.pathDidChange() }
    visibility.start { [weak self] isForeground, hiddenFor in
      self?.visibilityDidChange(isForeground: isForeground, hiddenFor: hiddenFor)
    }
    followPath()
  }

  func stop() {
    guard onChange != nil else { return }
    onChange = nil
    if let subscriber = subscriber {
      network.unsubscribe(subscriber)
    }
    subscriber = nil
    visibility.stop()
    cancelScheduledProbe()
    probesOnForeground = false
    nextRetry = nil
    if waiters.isEmpty {
      probe.cancel()
    }
  }

  func reset() {
    stop()
    probe.cancel()
    answerWaiters()
    verdict = nil
    verdictSignature = nil
    lastSignature = nil
    probedSignature = nil
  }

  func setProbeUrl(_ url: String?) {
    customUrl = url.flatMap(URL.init(string:)).flatMap { url in
      ["http", "https"].contains(url.scheme?.lowercased() ?? "") ? url : nil
    }
  }

  func revalidate(completion: @escaping (NetworkMessage) -> Void) {
    waiters.append(completion)
    let pathWait = DispatchWorkItem { [weak self] in
      guard let self = self, self.network.knownPath == nil else { return }
      self.answerWaiters()
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + timing.pathWait, execute: pathWait)
    network.whenPathKnown { [weak self] path in
      pathWait.cancel()
      guard let self = self, !self.waiters.isEmpty else { return }
      guard let path = path, path.status == .satisfied else {
        self.answerWaiters()
        return
      }
      self.cancelScheduledProbe()
      self.runProbe()
    }
  }

  func confirm() {
    guard let path = network.knownPath, path.status == .satisfied else { return }
    confirmations += 1
    record(.online, for: NetworkPathSignature(path: path))
    nextRetry = nil
    cancelScheduledProbe()
    probesOnForeground = false
    onChange?()
  }

  private func pathDidChange() {
    guard onChange != nil else { return }
    followPath()
    onChange?()
  }

  private func followPath() {
    guard let path = network.knownPath else { return }
    let signature = NetworkPathSignature(path: path)
    guard signature != lastSignature else { return }
    lastSignature = signature
    linkDidChange(path, signature: signature)
  }

  private func linkDidChange(_ path: NWPath, signature: NetworkPathSignature) {
    cancelScheduledProbe()
    nextRetry = nil
    if probe.isRunning, probedSignature != signature, waiters.isEmpty {
      probe.cancel()
    }
    guard path.status == .satisfied, verdictSignature != signature else { return }
    verdict = nil
    verdictSignature = nil
    scheduleProbe(after: timing.pathSettling)
  }

  private func visibilityDidChange(isForeground: Bool, hiddenFor: TimeInterval) {
    guard onChange != nil else { return }
    guard isForeground else {
      if scheduledProbe != nil {
        probesOnForeground = true
      }
      cancelScheduledProbe()
      return
    }
    guard probesOnForeground || hiddenFor >= timing.foregroundAge else { return }
    probesOnForeground = false
    runProbe()
  }

  private func scheduleProbe(after delay: TimeInterval) {
    cancelScheduledProbe()
    let scheduledProbe = DispatchWorkItem { [weak self] in
      guard let self = self, self.onChange != nil else { return }
      self.scheduledProbe = nil
      guard self.visibility.isForeground else {
        self.probesOnForeground = true
        return
      }
      self.runProbe()
    }
    self.scheduledProbe = scheduledProbe
    DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: scheduledProbe)
  }

  private func cancelScheduledProbe() {
    scheduledProbe?.cancel()
    scheduledProbe = nil
  }

  private func runProbe() {
    guard let path = network.knownPath, path.status == .satisfied else {
      answerWaiters()
      return
    }
    let signature = NetworkPathSignature(path: path)
    if probe.isRunning, probedSignature == signature {
      return
    }
    probedSignature = signature
    let confirmations = self.confirmations
    probe.run(customUrl: customUrl) { [weak self] verdict in
      self?.probeDidFinish(verdict, signature: signature, confirmations: confirmations)
    }
  }

  private func probeDidFinish(
    _ verdict: ProbeVerdict?,
    signature: NetworkPathSignature,
    confirmations: Int
  ) {
    probedSignature = nil
    let isCurrent = network.knownPath.map(NetworkPathSignature.init(path:)) == signature
    if isCurrent, confirmations == self.confirmations {
      let verdict: ProbeVerdict = verdict ?? ProbeVerdict.online
      record(verdict, for: signature)
      if verdict.needsRetry {
        scheduleRetry()
      } else {
        nextRetry = nil
      }
    }
    answerWaiters()
    onChange?()
  }

  private func scheduleRetry() {
    guard onChange != nil else { return }
    let delay = nextRetry ?? timing.firstRetry
    nextRetry = min(delay * 2, timing.longestRetry)
    scheduleProbe(after: delay)
  }

  private func record(_ verdict: ProbeVerdict, for signature: NetworkPathSignature) {
    self.verdict = verdict
    verdictSignature = signature
  }

  private func answerWaiters() {
    guard !waiters.isEmpty else { return }
    let waiters = self.waiters
    self.waiters = []
    let message: NetworkMessage = network.knownPath.map { self.message(for: $0) } ?? NetworkMessage.unknownOffline
    for waiter in waiters {
      waiter(message)
    }
  }

  private func message(for path: NWPath) -> NetworkMessage {
    let signature = NetworkPathSignature(path: path)
    let isJudged = path.status == .satisfied && verdictSignature == signature
    return NetworkMessage(path: path, verdict: isJudged ? verdict : nil)
  }
}
