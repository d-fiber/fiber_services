#if os(iOS)
  import BackgroundTasks
  import Foundation

  struct WakeIdentifiers: Equatable {
    let refresh: String
    let processing: String

    init(bundleIdentifier: String) {
      refresh = "\(bundleIdentifier).fiber.jobs.refresh"
      processing = "\(bundleIdentifier).fiber.jobs.processing"
    }

    static var main: WakeIdentifiers {
      WakeIdentifiers(bundleIdentifier: Bundle.main.bundleIdentifier ?? "")
    }
  }

  final class SystemWakeScheduler: WakeTaskScheduler {
    private let identifiers: WakeIdentifiers

    init(identifiers: WakeIdentifiers) {
      self.identifiers = identifiers
    }

    func submitRefresh(at date: Date) throws {
      let request = BGAppRefreshTaskRequest(identifier: identifiers.refresh)
      request.earliestBeginDate = date
      try BGTaskScheduler.shared.submit(request)
    }

    func submitProcessing(_ processing: WakeSubmission.Processing) throws {
      let request = BGProcessingTaskRequest(identifier: identifiers.processing)
      request.earliestBeginDate = processing.at
      request.requiresNetworkConnectivity = processing.requiresNetwork
      request.requiresExternalPower = processing.requiresPower
      try BGTaskScheduler.shared.submit(request)
    }

    func cancelAll() {
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifiers.refresh)
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifiers.processing)
    }
  }
#endif
