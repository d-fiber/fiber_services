import Foundation

#if os(iOS)
  import os
#endif

final class MemoryObserver {
  static let refreshInterval: TimeInterval = 30

  #if os(macOS)
    private static let host = mach_host_self()
  #endif

  private let pressure: MemoryPressureObserver
  private let timer: ForegroundTimer

  init(
    pressure: MemoryPressureObserver = MemoryPressureObserver(),
    timer: ForegroundTimer = ForegroundTimer(interval: MemoryObserver.refreshInterval)
  ) {
    self.pressure = pressure
    self.timer = timer
  }

  var isRefreshing: Bool {
    timer.isTicking
  }

  deinit {
    stop()
  }

  func current() -> MemoryMessage? {
    MemoryMessage(
      totalBytes: Int64(clamping: ProcessInfo.processInfo.physicalMemory),
      availableBytes: Self.availableBytes(),
      pressure: pressure.current()
    )
  }

  func start(onChange: @escaping () -> Void) {
    pressure.start(onChange: onChange)
    timer.start(onFire: onChange)
  }

  func stop() {
    pressure.stop()
    timer.stop()
  }

  static func availableBytes() -> Int64? {
    #if os(macOS)
      return hostAvailableBytes().map(ByteRounding.roundedDown)
    #else
      return appAvailableBytes(os_proc_available_memory()).map(ByteRounding.roundedDown)
    #endif
  }

  static func appAvailableBytes(_ bytes: Int) -> Int64? {
    bytes > 0 ? Int64(bytes) : nil
  }

  #if os(macOS)
    private static func hostAvailableBytes() -> Int64? {
      var statistics = vm_statistics64_data_t()
      var count = mach_msg_type_number_t(
        MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
      )
      let result = withUnsafeMutablePointer(to: &statistics) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reboundPointer in
          host_statistics64(host, HOST_VM_INFO64, reboundPointer, &count)
        }
      }
      guard result == KERN_SUCCESS else { return nil }
      var pageSize: vm_size_t = 0
      guard host_page_size(host, &pageSize) == KERN_SUCCESS else { return nil }
      let total = ProcessInfo.processInfo.physicalMemory
      let appPages = UInt64(statistics.internal_page_count) &- min(
        UInt64(statistics.purgeable_count), UInt64(statistics.internal_page_count))
      let usedPages =
        UInt64(statistics.wire_count) + appPages + UInt64(statistics.compressor_page_count)
      let used = usedPages * UInt64(pageSize)
      return Int64(clamping: total > used ? total - used : 0)
    }
  #endif
}
