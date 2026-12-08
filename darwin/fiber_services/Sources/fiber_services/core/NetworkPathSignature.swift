import Network

struct NetworkPathSignature: Equatable {
  let status: NWPath.Status
  let interfaces: [String]

  init(path: NWPath) {
    status = path.status
    interfaces = path.availableInterfaces.map { "\($0.name):\($0.type)" }
  }
}
