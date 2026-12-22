#if os(iOS)
  import BackgroundTasks
  import Flutter
  import Foundation
  import os

  final class WakeHost {
    static let shared = WakeHost()

    private static let readyTimeout: TimeInterval = 20
    private static let idleTime: TimeInterval = 20
    private static let expireGrace: TimeInterval = 3
    private static let log = Logger(subsystem: "fiber_services", category: "jobs")

    let identifiers = WakeIdentifiers.main
    let settings = WakeSettings()
    private(set) var registerPlugins: ((FlutterEngine) -> Void)?
    private(set) var isRegistered = false
    private lazy var submitter = WakeSubmitter(scheduler: SystemWakeScheduler(identifiers: identifiers))
    private var appChannel: FlutterMethodChannel?
    private var headless: FlutterEngine?
    private var headlessChannel: FlutterMethodChannel?
    private var onHeadlessReady: ((FlutterMethodChannel?) -> Void)?
    private var idle: DispatchWorkItem?
    private var isRunning = false
    private var waiting: [() -> Void] = []
    private var runningChannel: FlutterMethodChannel?
    private(set) var endedWakeCount = 0

    var isAppReady: Bool {
      appChannel != nil
    }

    func registerTasks(registerPlugins: @escaping (FlutterEngine) -> Void) {
      guard self.registerPlugins == nil else { return }
      self.registerPlugins = registerPlugins
      let scheduler = BGTaskScheduler.shared
      let refresh = scheduler.register(forTaskWithIdentifier: identifiers.refresh, using: .main) { task in
        WakeHost.shared.launch(task, kind: .refresh)
      }
      let processing = scheduler.register(forTaskWithIdentifier: identifiers.processing, using: .main) { task in
        WakeHost.shared.launch(task, kind: .processing)
      }
      isRegistered = refresh && processing
    }

    var setupProblem: String? {
      WakeSetup.problem(
        isCalled: registerPlugins != nil,
        isRegistered: isRegistered,
        info: Bundle.main.infoDictionary ?? [:],
        identifiers: identifiers
      )
    }

    func schedule(_ wakes: [WakeRequest]) {
      settings.save(plan: wakes)
      guard isRegistered else { return }
      for failure in submitter.apply(wakes) {
        Self.log.error("The wakes could not be kept: \(failure.localizedDescription, privacy: .public)")
      }
    }

    func ready(_ channel: FlutterMethodChannel, isApp: Bool) {
      if isApp {
        appChannel = channel
      } else {
        headlessChannel = channel
        let ready = onHeadlessReady
        onHeadlessReady = nil
        ready?(channel)
      }
    }

    func forget(_ channel: FlutterMethodChannel) {
      if appChannel === channel { appChannel = nil }
      if headlessChannel === channel { headlessChannel = nil }
    }

    private func launch(_ task: BGTask, kind: WakeKind) {
      let id = UUID().uuidString
      var isExpired = false
      task.expirationHandler = {
        DispatchQueue.main.async {
          isExpired = true
          WakeHost.shared.expire(id)
        }
      }
      WakeConditions.read { met in
        let wake = WakeMessage.starting(
          id: id, at: Date(), kind: kind, met: met, diagnostics: self.settings.entryPoint?.diagnostics)
        self.serially { done in
          self.run(wake) { report in
            self.end(wake, report: report)
            task.setTaskCompleted(success: report?.isDrained == true && !isExpired)
            done()
          }
        }
      }
    }

    private func end(_ wake: WakeMessage, report: WakeReport?) {
      endedWakeCount += 1
      guard let report else {
        Self.log.info("Wake \(wake.id, privacy: .public) has no entry point: the app was not opened since its install.")
        return
      }
      if report.isDrained {
        Self.log.info("Wake \(wake.id, privacy: .public) drained, next wakes: \(report.wakes.count).")
        schedule(report.wakes)
      } else if report.isPaused {
        Self.log.info("Wake \(wake.id, privacy: .public) found the jobs paused by the app.")
      } else {
        Self.log.info("Wake \(wake.id, privacy: .public) could not open the jobs and runs again later.")
        schedule(settings.plan)
      }
    }

    private func serially(_ work: @escaping (@escaping () -> Void) -> Void) {
      let start = { [unowned self] in
        self.isRunning = true
        self.idle?.cancel()
        work {
          self.isRunning = false
          self.keepHeadlessAWhile()
          if !self.waiting.isEmpty { self.waiting.removeFirst()() }
        }
      }
      if isRunning { waiting.append(start) } else { start() }
    }

    func run(_ wake: WakeMessage, completion: @escaping (WakeReport?) -> Void) {
      guard let app = appChannel else {
        runHeadless(wake, completion: completion)
        return
      }
      runOn(app, wake) { report in
        if report.isDrained || report.isPaused {
          Self.log.info("Wake \(wake.id, privacy: .public) ran in the app.")
          completion(report)
        } else {
          self.runHeadless(wake, completion: completion)
        }
      }
    }

    func runHeadless(_ wake: WakeMessage, completion: @escaping (WakeReport?) -> Void) {
      guard let entryPoint = settings.entryPoint, let registerPlugins else {
        completion(nil)
        return
      }
      let go: (FlutterMethodChannel?) -> Void = { channel in
        guard let channel else {
          Self.log.error("Wake \(wake.id, privacy: .public) could not start \(entryPoint.name, privacy: .public).")
          completion(.unavailable)
          return
        }
        self.runOn(channel, wake) { report in
          Self.log.info("Wake \(wake.id, privacy: .public) ran in a background engine.")
          completion(report)
        }
      }
      if let channel = headlessChannel {
        go(channel)
        return
      }
      let engine = FlutterEngine(name: "fiber_services.jobs", project: nil, allowHeadlessExecution: true)
      headless = engine
      onHeadlessReady = go
      guard engine.run(withEntrypoint: entryPoint.name, libraryURI: entryPoint.library) else {
        onHeadlessReady = nil
        destroyHeadless()
        go(nil)
        return
      }
      registerPlugins(engine)
      DispatchQueue.main.asyncAfter(deadline: .now() + Self.readyTimeout) { [weak self, weak engine] in
        guard let self, let engine, self.headless === engine, let ready = self.onHeadlessReady else { return }
        self.onHeadlessReady = nil
        self.destroyHeadless()
        ready(nil)
      }
    }

    private func runOn(_ channel: FlutterMethodChannel, _ wake: WakeMessage, completion: @escaping (WakeReport) -> Void) {
      runningChannel = channel
      var isAnswered = false
      channel.invokeMethod("runWake", arguments: wake.arguments) { reply in
        guard !isAnswered else { return }
        isAnswered = true
        self.runningChannel = nil
        completion(reply is FlutterError ? .unavailable : WakeReport.of(reply))
      }
    }

    private func expire(_ id: String) {
      runningChannel?.invokeMethod("expireWake", arguments: id)
    }

    private func keepHeadlessAWhile() {
      guard headless != nil else { return }
      let item = DispatchWorkItem { [weak self] in self?.destroyHeadless() }
      idle = item
      DispatchQueue.main.asyncAfter(deadline: .now() + Self.idleTime, execute: item)
    }

    private func destroyHeadless() {
      guard let engine = headless else { return }
      headless = nil
      headlessChannel = nil
      engine.destroyContext()
    }
  }
#endif
