#if os(macOS)
  import Foundation

  final class CpuObserver {
    private static let refreshInterval: TimeInterval = 5

    private static let host = mach_host_self()

    private lazy var cores = Int64(ProcessInfo.processInfo.processorCount)
    private lazy var model = Self.systemString(named: "machdep.cpu.brand_string") ?? ""
    private lazy var architecture: CpuArchitectureMessage =
      Self.systemInt(named: "hw.optional.arm64") == 1 ? .arm64 : .x64

    private let clock: () -> TimeInterval
    private let timer: ForegroundTimer
    private var readSampler = CpuLoadSampler()
    private var listenSampler = CpuLoadSampler()

    init(
      clock: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime },
      visibility: AppVisibility = AppVisibility()
    ) {
      self.clock = clock
      timer = ForegroundTimer(interval: Self.refreshInterval, visibility: visibility)
    }

    deinit {
      stop()
    }

    var isTicking: Bool {
      timer.isTicking
    }

    func current() -> CpuMessage? {
      message(load: readSampler.load(ticks: Self.ticks(), at: clock()))
    }

    func listened() -> CpuMessage? {
      message(load: listenSampler.load(ticks: Self.ticks(), at: clock()))
    }

    func start(onChange: @escaping () -> Void) {
      guard !timer.isStarted else { return }
      listenSampler = CpuLoadSampler()
      timer.start(onFire: onChange)
    }

    func stop() {
      timer.stop()
    }

    private func message(load: Double?) -> CpuMessage {
      CpuMessage(cores: cores, model: model, architecture: architecture, load: load)
    }

    private static func ticks() -> [UInt32]? {
      var info = host_cpu_load_info_data_t()
      var count = mach_msg_type_number_t(
        MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
      )
      let result = withUnsafeMutablePointer(to: &info) { pointer in
        pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reboundPointer in
          host_statistics(host, HOST_CPU_LOAD_INFO, reboundPointer, &count)
        }
      }
      guard result == KERN_SUCCESS else { return nil }
      return [
        info.cpu_ticks.0,
        info.cpu_ticks.1,
        info.cpu_ticks.2,
        info.cpu_ticks.3,
      ]
    }

    private static func systemInt(named name: String) -> Int32? {
      var value: Int32 = 0
      var size = MemoryLayout<Int32>.size
      guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
      return value
    }

    private static func systemString(named name: String) -> String? {
      var size = 0
      guard sysctlbyname(name, nil, &size, nil, 0) == 0, size > 0 else { return nil }
      var buffer = [CChar](repeating: 0, count: size)
      guard sysctlbyname(name, &buffer, &size, nil, 0) == 0 else { return nil }
      let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
      let value = String(decoding: bytes, as: UTF8.self)
      return value.isEmpty ? nil : value
    }
  }
#endif
