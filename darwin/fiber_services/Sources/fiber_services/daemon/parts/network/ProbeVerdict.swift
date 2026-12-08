enum ProbeVerdict: Equatable {
  case online
  case degraded
  case captive

  var reachability: NetworkReachabilityMessage {
    switch self {
    case .online: return .online
    case .degraded: return .degraded
    case .captive: return .captive
    }
  }

  var needsRetry: Bool {
    self != .online
  }
}
