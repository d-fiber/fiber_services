#if os(iOS)
  import CoreMotion
  import Foundation

  final class MotionHub: @unchecked Sendable {
    static let shared = MotionHub()

    private let manager = CMMotionManager()
    private let queue: OperationQueue = {
      let queue = OperationQueue()
      queue.name = "dev.caleb.daemon.motion"
      queue.maxConcurrentOperationCount = 1
      queue.qualityOfService = .utility
      return queue
    }()
    private let lock = NSLock()
    private var subscriptions: [MotionSubscription] = []

    private init() {}

    var isAccelerometerAvailable: Bool {
      manager.isAccelerometerAvailable
    }

    func subscribe(
      interval: TimeInterval,
      handler: @escaping (CMAccelerometerData) -> Void
    ) -> MotionSubscription {
      let subscription = MotionSubscription(interval: interval, handler: handler)
      lock.lock()
      subscriptions.append(subscription)
      lock.unlock()
      updateSampling()
      return subscription
    }

    func unsubscribe(_ subscription: MotionSubscription) {
      lock.lock()
      subscriptions.removeAll { $0 === subscription }
      lock.unlock()
      updateSampling()
    }

    private func updateSampling() {
      lock.lock()
      let fastest = subscriptions.map(\.interval).min()
      lock.unlock()
      guard let fastest = fastest else {
        manager.stopAccelerometerUpdates()
        return
      }
      manager.accelerometerUpdateInterval = fastest
      guard !manager.isAccelerometerActive else { return }
      manager.startAccelerometerUpdates(to: queue) { [weak self] data, _ in
        guard let self = self, let data = data else { return }
        self.deliver(data)
      }
    }

    private func deliver(_ data: CMAccelerometerData) {
      lock.lock()
      let receivers = subscriptions
      lock.unlock()
      for subscription in receivers {
        subscription.receive(data)
      }
    }
  }

  final class MotionSubscription {
    private static let intervalTolerance = 0.9

    fileprivate let interval: TimeInterval
    private let handler: (CMAccelerometerData) -> Void
    private var lastTimestamp: TimeInterval?

    fileprivate init(interval: TimeInterval, handler: @escaping (CMAccelerometerData) -> Void) {
      self.interval = interval
      self.handler = handler
    }

    fileprivate func receive(_ data: CMAccelerometerData) {
      if let lastTimestamp = lastTimestamp, data.timestamp - lastTimestamp < interval * Self.intervalTolerance {
        return
      }
      lastTimestamp = data.timestamp
      handler(data)
    }
  }
#endif
