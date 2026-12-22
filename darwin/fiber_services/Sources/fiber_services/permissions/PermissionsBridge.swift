#if os(iOS)
  import Flutter
  import UIKit
#elseif os(macOS)
  import AppKit
  import FlutterMacOS
#endif

final class PermissionsBridge: PermissionsHostApi {
  private let messenger: FlutterBinaryMessenger
  private let flutter: PermissionsFlutterApi
  private var handlers: [String: PermissionKindHandler] = [:]
  private var followed: [String] = []
  private var sent: [String: PermissionStateMessage] = [:]
  private var token: NSObjectProtocol?
  private let makeHandler: (String) -> PermissionKindHandler?

  init(
    messenger: FlutterBinaryMessenger,
    makeHandler: @escaping (String) -> PermissionKindHandler? = PermissionsBridge.systemHandler(of:)
  ) {
    self.messenger = messenger
    self.makeHandler = makeHandler
    flutter = PermissionsFlutterApi(binaryMessenger: messenger)
  }

  func setUp() {
    PermissionsHostApiSetup.setUp(binaryMessenger: messenger, api: self)
    #if os(iOS)
      let active = UIApplication.didBecomeActiveNotification
    #elseif os(macOS)
      let active = NSApplication.didBecomeActiveNotification
    #endif
    token = NotificationCenter.default.addObserver(forName: active, object: nil, queue: .main) { [weak self] _ in
      Task { @MainActor in self?.refresh() }
    }
  }

  func tearDown() {
    PermissionsHostApiSetup.setUp(binaryMessenger: messenger, api: nil)
    if let token { NotificationCenter.default.removeObserver(token) }
    token = nil
  }

  @MainActor
  func read(kind: String) async throws -> PermissionStateMessage {
    remember(await state(of: kind))
  }

  @MainActor
  func request(request: PermissionRequestMessage) async throws -> PermissionStateMessage {
    guard let handler = handler(of: request.kind) else { return remember(await state(of: request.kind)) }
    guard UsageKeys.areDeclared(handler.usageKeys(for: request)) else {
      var current = await state(of: request.kind)
      current.isSetUp = false
      return current
    }
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
      handler.request(request) { continuation.resume() }
    }
    return remember(await state(of: request.kind))
  }

  @MainActor
  func selectMore(kind: String) async throws -> PermissionStateMessage {
    if let handler = handler(of: kind), UsageKeys.areDeclared(handler.usageKeys) {
      await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
        handler.selectMore { continuation.resume() }
      }
    }
    return remember(await state(of: kind))
  }

  @MainActor
  func openSettings(kind: String?) async throws -> Bool {
    #if os(iOS)
      var address = UIApplication.openSettingsURLString
      if kind == "notifications", #available(iOS 16.0, *) {
        address = UIApplication.openNotificationSettingsURLString
      }
      guard let url = URL(string: address) else { return false }
      return await UIApplication.shared.open(url)
    #elseif os(macOS)
      let pane =
        kind == "notifications"
        ? "x-apple.systempreferences:com.apple.preference.notifications"
        : "x-apple.systempreferences:com.apple.preference.security?\(Self.privacyAnchor(of: kind))"
      guard let url = URL(string: pane) else { return false }
      return NSWorkspace.shared.open(url)
    #endif
  }

  func follow(kinds: [String]) throws {
    let added = kinds.filter { !followed.contains($0) }
    followed.append(contentsOf: added)
    Task { @MainActor in
      for kind in added where sent[kind] == nil {
        let current = await state(of: kind)
        if sent[kind] == nil { sent[kind] = current }
      }
    }
  }

  @MainActor
  private func remember(_ message: PermissionStateMessage) -> PermissionStateMessage {
    if followed.contains(message.kind) { sent[message.kind] = message }
    return message
  }

  @MainActor
  private func refresh() {
    guard !followed.isEmpty else { return }
    let kinds = followed
    Task { @MainActor in
      var changed: [PermissionStateMessage] = []
      for kind in kinds {
        let current = await state(of: kind)
        if sent[kind] != current {
          sent[kind] = current
          changed.append(current)
        }
      }
      guard !changed.isEmpty else { return }
      try? await flutter.changed(states: changed)
    }
  }

  @MainActor
  private func state(of kind: String) async -> PermissionStateMessage {
    guard let handler = handler(of: kind) else {
      return Self.message(kind: kind, reading: .unavailable, isSetUp: true)
    }
    let isSetUp = UsageKeys.areDeclared(handler.usageKeys)
    let reading = await withCheckedContinuation { (continuation: CheckedContinuation<PermissionReading, Never>) in
      handler.read { continuation.resume(returning: $0) }
    }
    return Self.message(kind: kind, reading: reading, isSetUp: isSetUp)
  }

  private func handler(of kind: String) -> PermissionKindHandler? {
    if let handler = handlers[kind] { return handler }
    let created = makeHandler(kind)
    handlers[kind] = created
    return created
  }

  static func systemHandler(of kind: String) -> PermissionKindHandler? {
    let created: PermissionKindHandler?
    switch kind {
    case "camera": created = MediaCaptureHandler(isCamera: true)
    case "microphone": created = MediaCaptureHandler(isCamera: false)
    case "location": created = LocationHandler()
    case "photos": created = PhotosHandler(isAddingOnly: false)
    case "savePhotos": created = PhotosHandler(isAddingOnly: true)
    case "notifications": created = NotificationsHandler()
    case "contacts": created = ContactsHandler()
    case "calendar": created = EventsHandler(isReminders: false)
    case "reminders": created = EventsHandler(isReminders: true)
    case "bluetooth": created = BluetoothHandler()
    case "speech": created = SpeechHandler()
    #if os(iOS)
      case "motion": created = MotionHandler()
      case "tracking": created = TrackingHandler()
      case "biometrics": created = BiometricsHandler()
    #endif
    default: created = nil
    }
    return created
  }

  private static func message(kind: String, reading: PermissionReading, isSetUp: Bool) -> PermissionStateMessage {
    PermissionStateMessage(
      kind: kind,
      status: reading.status,
      isRationaleNeeded: false,
      isPrecise: reading.isPrecise,
      isAlways: reading.isAlways,
      isWriteOnly: reading.isWriteOnly,
      isSetUp: isSetUp
    )
  }

  #if os(macOS)
    private static func privacyAnchor(of kind: String?) -> String {
      switch kind {
      case "camera": return "Privacy_Camera"
      case "microphone": return "Privacy_Microphone"
      case "location": return "Privacy_LocationServices"
      case "photos", "savePhotos": return "Privacy_Photos"
      case "contacts": return "Privacy_Contacts"
      case "calendar": return "Privacy_Calendars"
      case "reminders": return "Privacy_Reminders"
      case "bluetooth": return "Privacy_Bluetooth"
      case "speech": return "Privacy_SpeechRecognition"
      default: return "Privacy"
      }
    }
  #endif
}
