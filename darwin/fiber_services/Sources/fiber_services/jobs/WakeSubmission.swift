#if os(iOS)
  import Foundation

  struct WakeSubmission: Equatable {
    struct Processing: Equatable {
      let at: Date
      let requiresNetwork: Bool
      let requiresPower: Bool
    }

    let refreshAt: Date?
    let processing: Processing?

    static func of(_ wakes: [WakeRequest]) -> WakeSubmission {
      guard let earliest = wakes.min(by: { $0.at < $1.at }) else {
        return WakeSubmission(refreshAt: nil, processing: nil)
      }
      let needsNetwork =
        WakeRequirement.has(earliest.mask, WakeRequirement.network)
        || WakeRequirement.has(earliest.mask, WakeRequirement.unmeteredNetwork)
      let needsPower = wakes.allSatisfy { WakeRequirement.has($0.mask, WakeRequirement.charging) }
      return WakeSubmission(
        refreshAt: earliest.at,
        processing: Processing(at: earliest.at, requiresNetwork: needsNetwork, requiresPower: needsPower)
      )
    }
  }

  protocol WakeTaskScheduler {
    func submitRefresh(at date: Date) throws
    func submitProcessing(_ processing: WakeSubmission.Processing) throws
    func cancelAll()
  }

  final class WakeSubmitter {
    private let scheduler: WakeTaskScheduler

    init(scheduler: WakeTaskScheduler) {
      self.scheduler = scheduler
    }

    @discardableResult
    func apply(_ wakes: [WakeRequest]) -> [Error] {
      let submission = WakeSubmission.of(wakes)
      scheduler.cancelAll()
      var failures: [Error] = []
      if let at = submission.refreshAt {
        do { try scheduler.submitRefresh(at: at) } catch { failures.append(error) }
      }
      if let processing = submission.processing {
        do { try scheduler.submitProcessing(processing) } catch { failures.append(error) }
      }
      return failures
    }
  }
#endif
