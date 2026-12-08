#if os(iOS)
  import Foundation

  struct ShakeDetector {
    static let joltThreshold = 2.5
    static let minJolts = 2
    static let window: TimeInterval = 0.5
    static let cooldown: TimeInterval = 1.0

    private var jolts: [TimeInterval] = []
    private var isAboveThreshold = false
    private var lastShake: TimeInterval?

    mutating func isShake(at timestamp: TimeInterval, magnitude: Double) -> Bool {
      let wasAboveThreshold = isAboveThreshold
      isAboveThreshold = magnitude > Self.joltThreshold
      guard isAboveThreshold, !wasAboveThreshold else { return false }
      if let lastShake = lastShake, timestamp - lastShake < Self.cooldown { return false }
      jolts.removeAll { timestamp - $0 > Self.window }
      jolts.append(timestamp)
      guard jolts.count >= Self.minJolts else { return false }
      jolts.removeAll()
      lastShake = timestamp
      return true
    }

    mutating func reset() {
      jolts.removeAll()
      isAboveThreshold = false
      lastShake = nil
    }
  }
#endif
