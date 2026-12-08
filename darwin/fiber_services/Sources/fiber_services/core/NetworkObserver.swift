import Foundation
import Network

final class NetworkObserver: @unchecked Sendable {
  static let shared = NetworkObserver()

  static let defaultIdleLifetime: TimeInterval = 60
  static let firstPathLimit: TimeInterval = 0.05

  private let idleLifetime: TimeInterval
  private let queue: DispatchQueue
  private let lock = NSLock()

  private var latestPath: NWPath?
  private var generation = 0

  private var monitor: NWPathMonitor?
  private var firstPath: DispatchSemaphore?
  private var hasAwaitedFirstPath = false
  private var subscribers: [Int: () -> Void] = [:]
  private var nextSubscriber = 0
  private var pathWaiters: [(NWPath?) -> Void] = []
  private var idleStop: DispatchWorkItem?

  init(
    idleLifetime: TimeInterval = NetworkObserver.defaultIdleLifetime,
    queue: DispatchQueue = DispatchQueue(label: "dev.caleb.daemon.network")
  ) {
    self.idleLifetime = idleLifetime
    self.queue = queue
  }

  deinit {
    monitor?.cancel()
  }

  var isRunning: Bool {
    monitor != nil
  }

  var subscriberCount: Int {
    subscribers.count
  }

  var knownPath: NWPath? {
    lock.lock()
    defer { lock.unlock() }
    return latestPath
  }

  func currentPath() -> NWPath? {
    startIfNeeded()
    if subscribers.isEmpty {
      scheduleIdleStop()
    }
    if let path = knownPath {
      return path
    }
    awaitFirstPath()
    return knownPath
  }

  func whenPathKnown(_ completion: @escaping (NWPath?) -> Void) {
    startIfNeeded()
    if subscribers.isEmpty {
      scheduleIdleStop()
    }
    if let path = knownPath {
      completion(path)
    } else {
      pathWaiters.append(completion)
    }
  }

  func subscribe(onChange: @escaping () -> Void) -> Int {
    idleStop?.cancel()
    idleStop = nil
    startIfNeeded()
    nextSubscriber += 1
    subscribers[nextSubscriber] = onChange
    return nextSubscriber
  }

  func unsubscribe(_ subscriber: Int) {
    guard subscribers.removeValue(forKey: subscriber) != nil, subscribers.isEmpty else { return }
    scheduleIdleStop()
  }

  func reset() {
    guard subscribers.isEmpty else { return }
    stop()
  }

  private func startIfNeeded() {
    guard monitor == nil else { return }
    let firstPath = DispatchSemaphore(value: 0)
    lock.lock()
    generation += 1
    let generation = self.generation
    latestPath = nil
    lock.unlock()
    let monitor = NWPathMonitor()
    monitor.pathUpdateHandler = { [weak self] path in
      guard let self = self, self.store(path, generation: generation) else { return }
      firstPath.signal()
      DispatchQueue.main.async { [weak self] in
        self?.deliver(generation: generation)
      }
    }
    self.monitor = monitor
    self.firstPath = firstPath
    hasAwaitedFirstPath = false
    monitor.start(queue: queue)
  }

  private func stop() {
    idleStop?.cancel()
    idleStop = nil
    monitor?.cancel()
    monitor = nil
    firstPath = nil
    lock.lock()
    generation += 1
    latestPath = nil
    lock.unlock()
    let waiters = pathWaiters
    pathWaiters = []
    for waiter in waiters {
      waiter(nil)
    }
  }

  private func awaitFirstPath() {
    guard !hasAwaitedFirstPath, let firstPath = firstPath else { return }
    hasAwaitedFirstPath = true
    _ = firstPath.wait(timeout: .now() + Self.firstPathLimit)
  }

  private func store(_ path: NWPath, generation: Int) -> Bool {
    lock.lock()
    defer { lock.unlock() }
    guard generation == self.generation else { return false }
    latestPath = path
    return true
  }

  private func deliver(generation: Int) {
    lock.lock()
    let isCurrent = generation == self.generation
    let path = latestPath
    lock.unlock()
    guard isCurrent else { return }
    let waiters = pathWaiters
    pathWaiters = []
    for waiter in waiters {
      waiter(path)
    }
    for subscriber in subscribers.values {
      subscriber()
    }
  }

  private func scheduleIdleStop() {
    idleStop?.cancel()
    let idleStop = DispatchWorkItem { [weak self] in
      guard let self = self, self.subscribers.isEmpty else { return }
      self.stop()
    }
    self.idleStop = idleStop
    DispatchQueue.main.asyncAfter(deadline: .now() + idleLifetime, execute: idleStop)
  }
}
