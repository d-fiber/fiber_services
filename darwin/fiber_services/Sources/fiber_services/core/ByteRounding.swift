enum ByteRounding {
  static let granularity: Int64 = 100 * 1024 * 1024

  static func roundedDown(_ bytes: Int64) -> Int64 {
    guard bytes > 0 else { return 0 }
    return bytes - bytes % granularity
  }
}
