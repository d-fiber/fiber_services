#if os(iOS)
  import CoreMotion
  import Foundation

  final class ShakeObserver {
    private static let updateInterval: TimeInterval = 1.0 / 25.0

    private let motion = MotionHub.shared
    private let visibility: AppVisibility

    private var subscription: MotionSubscription?
    private var onShake: (() -> Void)?

    init(visibility: AppVisibility = AppVisibility()) {
      self.visibility = visibility
    }

    deinit {
      stop()
    }

    var isSampling: Bool {
      subscription != nil
    }

    func start(onShake: @escaping () -> Void) {
      guard self.onShake == nil, motion.isAccelerometerAvailable else { return }
      self.onShake = onShake
      visibility.start { [weak self] isForeground, _ in
        if isForeground {
          self?.sample()
        } else {
          self?.pause()
        }
      }
      if visibility.isForeground {
        sample()
      }
    }

    func stop() {
      visibility.stop()
      onShake = nil
      pause()
    }

    private func sample() {
      guard subscription == nil, let onShake = onShake else { return }
      var detector = ShakeDetector()
      subscription = motion.subscribe(interval: Self.updateInterval) { [weak self] data in
        let acceleration = data.acceleration
        let magnitude = (acceleration.x * acceleration.x
          + acceleration.y * acceleration.y
          + acceleration.z * acceleration.z).squareRoot()
        guard detector.isShake(at: data.timestamp, magnitude: magnitude) else { return }
        DispatchQueue.main.async {
          guard self?.subscription != nil else { return }
          onShake()
        }
      }
    }

    private func pause() {
      guard let subscription = subscription else { return }
      self.subscription = nil
      motion.unsubscribe(subscription)
    }
  }
#endif
