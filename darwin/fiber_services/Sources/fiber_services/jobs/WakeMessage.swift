#if os(iOS)
  import Foundation

  enum WakeKind {
    case refresh
    case processing

    var budget: TimeInterval {
      switch self {
      case .refresh: return 30
      case .processing: return 300
      }
    }
  }

  struct WakeMessage: Equatable {
    let id: String
    let deadline: Date
    let startUntil: Date
    let met: Int

    static func starting(id: String, at now: Date, kind: WakeKind, met: Int) -> WakeMessage {
      WakeMessage(
        id: id,
        deadline: now.addingTimeInterval(kind.budget),
        startUntil: now.addingTimeInterval(kind.budget / 2),
        met: met
      )
    }

    var arguments: [String: Any] {
      [
        "id": id,
        "deadline": Int64((deadline.timeIntervalSince1970 * 1000).rounded()),
        "startUntil": Int64((startUntil.timeIntervalSince1970 * 1000).rounded()),
        "met": met,
      ]
    }
  }

  struct WakeReport: Equatable {
    let isDrained: Bool
    let isPaused: Bool
    let wakes: [WakeRequest]

    static let unavailable = WakeReport(isDrained: false, isPaused: false, wakes: [])

    static func of(_ reply: Any?) -> WakeReport {
      guard let message = reply as? [String: Any] else { return unavailable }
      switch message["end"] as? String {
      case "drained": return WakeReport(isDrained: true, isPaused: false, wakes: WakeRequest.list(from: message))
      case "paused": return WakeReport(isDrained: false, isPaused: true, wakes: [])
      default: return unavailable
      }
    }
  }

  final class WakeSettings {
    struct EntryPoint: Equatable {
      let library: String
      let name: String
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
      self.defaults = defaults
    }

    var entryPoint: EntryPoint? {
      guard let library = defaults.string(forKey: Self.library), let name = defaults.string(forKey: Self.name)
      else { return nil }
      return EntryPoint(library: library, name: name)
    }

    func save(_ entryPoint: EntryPoint) {
      defaults.set(entryPoint.library, forKey: Self.library)
      defaults.set(entryPoint.name, forKey: Self.name)
    }

    var plan: [WakeRequest] {
      WakeRequest.list(from: ["wakes": defaults.array(forKey: Self.wakes) ?? []])
    }

    func save(plan: [WakeRequest]) {
      defaults.set(plan.map { $0.message }, forKey: Self.wakes)
    }

    private static let library = "fiber_services.jobs.library"
    private static let name = "fiber_services.jobs.name"
    private static let wakes = "fiber_services.jobs.wakes"
  }
#endif
