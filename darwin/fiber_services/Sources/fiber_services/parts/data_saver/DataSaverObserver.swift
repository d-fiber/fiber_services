#if os(iOS)
  import Foundation

  final class DataSaverObserver {
    private let network: NetworkObserver

    private var subscriber: Int?

    init(network: NetworkObserver = .shared) {
      self.network = network
    }

    deinit {
      stop()
    }

    func current() -> Bool? {
      network.currentPath()?.isConstrained
    }

    func start(onChange: @escaping () -> Void) {
      guard subscriber == nil else { return }
      subscriber = network.subscribe(onChange: onChange)
    }

    func stop() {
      guard let subscriber = subscriber else { return }
      network.unsubscribe(subscriber)
      self.subscriber = nil
    }
  }
#endif
