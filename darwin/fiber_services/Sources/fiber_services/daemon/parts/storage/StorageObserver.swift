import Foundation

final class StorageObserver {
  private static let refreshInterval: TimeInterval = 60
  private static let readQueue = DispatchQueue(label: "dev.caleb.daemon.storage", qos: .utility)

  private let timer: ForegroundTimer

  private var latest: StorageMessage?
  private var generation = 0

  init(visibility: AppVisibility = AppVisibility()) {
    timer = ForegroundTimer(
      interval: Self.refreshInterval,
      firesOnForeground: true,
      visibility: visibility
    )
  }

  deinit {
    stop()
  }

  var isTicking: Bool {
    timer.isTicking
  }

  func current() -> StorageMessage? {
    timer.isStarted ? latest : Self.read()
  }

  func refresh() {
    guard timer.isStarted else { return }
    latest = Self.read()
  }

  func start(onChange: @escaping () -> Void) {
    guard !timer.isStarted else { return }
    latest = Self.read()
    timer.start { [weak self] in self?.refreshAside(then: onChange) }
  }

  func stop() {
    timer.stop()
    generation += 1
    latest = nil
  }

  private func refreshAside(then onChange: @escaping () -> Void) {
    let generation = self.generation
    Self.readQueue.async { [weak self] in
      let storage = Self.read()
      DispatchQueue.main.async {
        guard let self = self, self.generation == generation, self.timer.isStarted else { return }
        self.latest = storage
        onChange()
      }
    }
  }

  private static func read() -> StorageMessage? {
    let home = URL(fileURLWithPath: NSHomeDirectory())
    let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityKey]
    guard let values = try? home.resourceValues(forKeys: keys),
      let total = values.volumeTotalCapacity
    else {
      return nil
    }
    let free = Int64(values.volumeAvailableCapacity ?? 0)
    return StorageMessage(totalBytes: Int64(total), freeBytes: ByteRounding.roundedDown(free))
  }
}
