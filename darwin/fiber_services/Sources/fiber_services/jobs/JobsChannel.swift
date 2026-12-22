#if os(iOS)
  import Flutter

  final class JobsChannel {
    static let name = "fiber_services/jobs"

    private let channel: FlutterMethodChannel
    private let host: WakeHost

    init(messenger: FlutterBinaryMessenger, host: WakeHost = .shared) {
      channel = FlutterMethodChannel(name: Self.name, binaryMessenger: messenger)
      self.host = host
      channel.setMethodCallHandler { [weak self] call, result in
        self?.handle(call, result: result) ?? result(FlutterMethodNotImplemented)
      }
    }

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
      let arguments = call.arguments as? [String: Any]
      switch call.method {
      case "setEntryPoint":
        guard let library = arguments?["library"] as? String, let name = arguments?["name"] as? String else {
          result(FlutterError(code: "invalid", message: "setEntryPoint needs a library and a name.", details: nil))
          return
        }
        host.settings.save(
          WakeSettings.EntryPoint(
            library: library, name: name, diagnostics: arguments?["diagnostics"] as? String))
        result(host.setupProblem)
      case "schedule":
        host.schedule(WakeRequest.list(from: arguments))
        result(nil)
      case "ready":
        host.ready(channel, isApp: arguments?["isApp"] as? Bool ?? false)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    func detach() {
      channel.setMethodCallHandler(nil)
      host.forget(channel)
    }
  }
#endif
