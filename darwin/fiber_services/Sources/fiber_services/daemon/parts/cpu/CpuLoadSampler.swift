#if os(macOS)
  import Foundation

  struct CpuLoadSampler {
    static let shortestWindow: TimeInterval = 1

    private var baseline: (ticks: [UInt32], time: TimeInterval)?
    private var lastLoad: Double?

    mutating func load(ticks: [UInt32]?, at time: TimeInterval) -> Double? {
      guard let ticks = ticks else { return nil }
      guard let baseline = baseline else {
        self.baseline = (ticks, time)
        return nil
      }
      guard time - baseline.time >= Self.shortestWindow,
        let load = Self.load(from: baseline.ticks, to: ticks)
      else { return lastLoad }
      self.baseline = (ticks, time)
      lastLoad = load
      return load
    }

    static func load(from previous: [UInt32], to ticks: [UInt32]) -> Double? {
      guard previous.count == ticks.count, ticks.count > Int(CPU_STATE_NICE) else { return nil }
      let deltas = zip(ticks, previous).map { UInt64($0 &- $1) }
      let busy =
        deltas[Int(CPU_STATE_USER)] + deltas[Int(CPU_STATE_SYSTEM)] + deltas[Int(CPU_STATE_NICE)]
      let total = busy + deltas[Int(CPU_STATE_IDLE)]
      guard total > 0 else { return nil }
      return (min(max(Double(busy) / Double(total), 0), 1) * 100).rounded() / 100
    }
  }
#endif
