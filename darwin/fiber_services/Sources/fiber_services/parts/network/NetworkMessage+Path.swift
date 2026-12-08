import Network

extension NetworkMessage {
  private static let vpnInterfacePrefixes = ["utun", "ipsec", "ppp", "tun", "tap"]

  static let assumedOnline = NetworkMessage(
    kind: reportedKind(of: nil),
    reachability: .online,
    transports: 0,
    isMetered: false,
    isConstrained: false
  )

  static let unknownOffline = NetworkMessage(
    kind: reportedKind(of: nil),
    reachability: .offline,
    transports: 0,
    isMetered: false,
    isConstrained: false
  )

  init(path: NWPath, verdict: ProbeVerdict?) {
    let reachability = Self.reachability(of: path, verdict: verdict)
    self.init(
      kind: Self.reportedKind(of: path),
      reachability: reachability,
      transports: reachability == .offline ? 0 : Self.transports(of: path),
      isMetered: path.isExpensive,
      isConstrained: path.isConstrained || Self.isDenied(path)
    )
  }

  static func reachability(of path: NWPath, verdict: ProbeVerdict?) -> NetworkReachabilityMessage {
    switch path.status {
    case .satisfied: return verdict?.reachability ?? NetworkReachabilityMessage.online
    case .requiresConnection: return .waiting
    case .unsatisfied: return .offline
    @unknown default: return .offline
    }
  }

  static func transports(of path: NWPath) -> Int64 {
    var mask: Int64 = 0
    if path.usesInterfaceType(.wifi) { mask |= 1 }
    if path.usesInterfaceType(.cellular) { mask |= 2 }
    if path.usesInterfaceType(.wiredEthernet) { mask |= 4 }
    if path.usesInterfaceType(.other) {
      let others = path.availableInterfaces.filter { $0.type == .other }
      if others.contains(where: { isVpn($0.name) }) { mask |= 8 }
      if others.isEmpty || others.contains(where: { !isVpn($0.name) }) { mask |= 16 }
    }
    return mask
  }

  static func reportedKind(of path: NWPath?) -> NetworkKindMessage? {
    #if os(iOS)
      guard let path = path, path.status != .unsatisfied else { return NetworkKindMessage.none }
      if path.usesInterfaceType(.wifi) { return NetworkKindMessage.wifi }
      if path.usesInterfaceType(.cellular) { return NetworkKindMessage.cellular }
      if path.usesInterfaceType(.wiredEthernet) { return NetworkKindMessage.ethernet }
      if path.usesInterfaceType(.other) { return NetworkKindMessage.other }
      return NetworkKindMessage.none
    #else
      return nil
    #endif
  }

  static func isVpn(_ interfaceName: String) -> Bool {
    vpnInterfacePrefixes.contains { interfaceName.hasPrefix($0) }
  }

  private static func isDenied(_ path: NWPath) -> Bool {
    guard path.status == .unsatisfied, #available(iOS 14.2, macOS 11.0, *) else { return false }
    switch path.unsatisfiedReason {
    case .cellularDenied, .wifiDenied: return true
    default: return false
    }
  }
}
