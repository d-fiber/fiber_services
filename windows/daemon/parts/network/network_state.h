#ifndef FLUTTER_PLUGIN_DAEMON_NETWORK_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_NETWORK_STATE_H_

#include <winsock2.h>
#include <windows.h>

#include <cstdint>
#include <optional>

#include "daemon/bridge/network.g.h"
#include "daemon/parts/network/network_probe.h"

namespace daemon_plugin {
using daemon_network::NetworkMessage;
using daemon_network::NetworkReachabilityMessage;

enum class ConnectivityLevel { kUnknown, kNone, kLocal, kInternet, kCaptive };

constexpr int64_t kTransportWifi = 1;
constexpr int64_t kTransportCellular = 2;
constexpr int64_t kTransportEthernet = 4;
constexpr int64_t kTransportVpn = 8;
constexpr int64_t kTransportOther = 16;

struct SystemNetwork {
  bool has_route = false;
  ConnectivityLevel level = ConnectivityLevel::kUnknown;
  int64_t transports = 0;
  ULONG route_interface = 0;
  bool is_metered = false;
  bool is_constrained = false;

  bool IsSamePath(const SystemNetwork& other) const {
    return has_route == other.has_route && level == other.level &&
           transports == other.transports &&
           route_interface == other.route_interface;
  }
};

SystemNetwork ReadSystemNetwork();

ConnectivityLevel LevelOfHint(int hint_level);

int64_t TransportOfInterfaceType(ULONG interface_type);

bool HasLink(const SystemNetwork& network);

NetworkReachabilityMessage ReachabilityOf(const SystemNetwork& network,
                                          std::optional<ProbeVerdict> verdict,
                                          bool is_probe_pending);

NetworkMessage NetworkMessageOf(const SystemNetwork& network,
                                NetworkReachabilityMessage reachability);
}

#endif
