#include "daemon/parts/network/network_state.h"

#include <ws2tcpip.h>
#include <iphlpapi.h>
#include <objbase.h>
#include <netlistmgr.h>
#include <wrl/client.h>

#include <vector>

#include "daemon/core/connectivity_hint.h"

namespace daemon_plugin {
namespace {
using Microsoft::WRL::ComPtr;

constexpr ULONG kAdapterFlags = GAA_FLAG_INCLUDE_GATEWAYS |
                                GAA_FLAG_SKIP_ANYCAST |
                                GAA_FLAG_SKIP_MULTICAST |
                                GAA_FLAG_SKIP_DNS_SERVER |
                                GAA_FLAG_SKIP_FRIENDLY_NAME;

constexpr ULONG kPublicIpv4Address = 0x08080808;

constexpr UCHAR kPublicIpv6Address[16] = {0x20, 0x01, 0x48, 0x60, 0x48, 0x60,
                                          0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                                          0x00, 0x00, 0x88, 0x88};

constexpr DWORD kNetworkListMeteredCosts =
    NLM_CONNECTION_COST_FIXED | NLM_CONNECTION_COST_VARIABLE |
    NLM_CONNECTION_COST_ROAMING;

constexpr DWORD kNetworkListConstrainedCosts =
    NLM_CONNECTION_COST_APPROACHINGDATALIMIT |
    NLM_CONNECTION_COST_OVERDATALIMIT;

class ComScope {
 public:
  ComScope() : result_(CoInitializeEx(nullptr, COINIT_MULTITHREADED)) {}
  ~ComScope() {
    if (SUCCEEDED(result_)) {
      CoUninitialize();
    }
  }

  ComScope(const ComScope&) = delete;
  ComScope& operator=(const ComScope&) = delete;

 private:
  HRESULT result_;
};

void ApplyConnectivityHint(const ConnectivityHint& hint,
                           SystemNetwork& network) {
  network.level = LevelOfHint(hint.level);
  network.is_metered = hint.cost == kConnectivityCostFixed ||
                       hint.cost == kConnectivityCostVariable ||
                       hint.roaming != FALSE;
  network.is_constrained =
      hint.approaching_data_limit != FALSE || hint.over_data_limit != FALSE;
}

void ApplyNetworkList(SystemNetwork& network) {
  ComScope com;
  ComPtr<INetworkListManager> network_list;
  if (FAILED(CoCreateInstance(CLSID_NetworkListManager, nullptr, CLSCTX_ALL,
                              IID_PPV_ARGS(&network_list)))) {
    return;
  }
  NLM_CONNECTIVITY connectivity = NLM_CONNECTIVITY_DISCONNECTED;
  if (SUCCEEDED(network_list->GetConnectivity(&connectivity))) {
    if ((connectivity & (NLM_CONNECTIVITY_IPV4_INTERNET |
                         NLM_CONNECTIVITY_IPV6_INTERNET)) != 0) {
      network.level = ConnectivityLevel::kInternet;
    } else if (connectivity == NLM_CONNECTIVITY_DISCONNECTED) {
      network.level = ConnectivityLevel::kNone;
    } else {
      network.level = ConnectivityLevel::kLocal;
    }
  }
  ComPtr<INetworkCostManager> cost_manager;
  DWORD cost = NLM_CONNECTION_COST_UNKNOWN;
  if (SUCCEEDED(network_list.As(&cost_manager)) &&
      SUCCEEDED(cost_manager->GetCost(&cost, nullptr))) {
    network.is_metered = (cost & kNetworkListMeteredCosts) != 0;
    network.is_constrained = (cost & kNetworkListConstrainedCosts) != 0;
  }
}

std::vector<BYTE> ReadAdapters() {
  ULONG size = 16 * 1024;
  std::vector<BYTE> buffer;
  for (int attempt = 0; attempt < 3; ++attempt) {
    buffer.resize(size);
    const ULONG result = GetAdaptersAddresses(
        AF_UNSPEC, kAdapterFlags, nullptr,
        reinterpret_cast<IP_ADAPTER_ADDRESSES*>(buffer.data()), &size);
    if (result == NO_ERROR) {
      return buffer;
    }
    if (result != ERROR_BUFFER_OVERFLOW) {
      break;
    }
  }
  return {};
}

std::optional<DWORD> DefaultRouteInterface() {
  sockaddr_in ipv4{};
  ipv4.sin_family = AF_INET;
  ipv4.sin_addr.S_un.S_addr = kPublicIpv4Address;
  DWORD index = 0;
  if (GetBestInterfaceEx(reinterpret_cast<sockaddr*>(&ipv4), &index) ==
      NO_ERROR) {
    return index;
  }
  sockaddr_in6 ipv6{};
  ipv6.sin6_family = AF_INET6;
  for (size_t byte = 0; byte < sizeof(kPublicIpv6Address); ++byte) {
    ipv6.sin6_addr.u.Byte[byte] = kPublicIpv6Address[byte];
  }
  if (GetBestInterfaceEx(reinterpret_cast<sockaddr*>(&ipv6), &index) ==
      NO_ERROR) {
    return index;
  }
  return std::nullopt;
}

bool IsUsableAdapter(const IP_ADAPTER_ADDRESSES* adapter) {
  return adapter->OperStatus == IfOperStatusUp &&
         adapter->IfType != IF_TYPE_SOFTWARE_LOOPBACK;
}

const IP_ADAPTER_ADDRESSES* FindDefaultAdapter(
    const IP_ADAPTER_ADDRESSES* adapters) {
  const std::optional<DWORD> route_interface = DefaultRouteInterface();
  const IP_ADAPTER_ADDRESSES* first_with_gateway = nullptr;
  for (const IP_ADAPTER_ADDRESSES* adapter = adapters; adapter != nullptr;
       adapter = adapter->Next) {
    if (!IsUsableAdapter(adapter)) {
      continue;
    }
    if (route_interface && (adapter->IfIndex == *route_interface ||
                            adapter->Ipv6IfIndex == *route_interface)) {
      return adapter;
    }
    if (first_with_gateway == nullptr &&
        adapter->FirstGatewayAddress != nullptr) {
      first_with_gateway = adapter;
    }
  }
  return first_with_gateway;
}

int64_t UnderlyingTransport(const IP_ADAPTER_ADDRESSES* adapters,
                            const IP_ADAPTER_ADDRESSES* tunnel) {
  const IP_ADAPTER_ADDRESSES* underlying = nullptr;
  for (const IP_ADAPTER_ADDRESSES* adapter = adapters; adapter != nullptr;
       adapter = adapter->Next) {
    if (adapter == tunnel || !IsUsableAdapter(adapter) ||
        adapter->FirstGatewayAddress == nullptr ||
        TransportOfInterfaceType(adapter->IfType) == kTransportVpn) {
      continue;
    }
    if (underlying == nullptr || adapter->Ipv4Metric < underlying->Ipv4Metric) {
      underlying = adapter;
    }
  }
  return underlying == nullptr ? 0
                               : TransportOfInterfaceType(underlying->IfType);
}

void ApplyAdapters(SystemNetwork& network) {
  const std::vector<BYTE> buffer = ReadAdapters();
  if (buffer.empty()) {
    return;
  }
  const auto* adapters =
      reinterpret_cast<const IP_ADAPTER_ADDRESSES*>(buffer.data());
  const IP_ADAPTER_ADDRESSES* adapter = FindDefaultAdapter(adapters);
  if (adapter == nullptr) {
    return;
  }
  network.has_route = true;
  network.route_interface = adapter->IfIndex;
  network.transports = TransportOfInterfaceType(adapter->IfType);
  if (network.transports == kTransportVpn) {
    network.transports |= UnderlyingTransport(adapters, adapter);
  }
}
}

SystemNetwork ReadSystemNetwork() {
  SystemNetwork network;
  if (const std::optional<ConnectivityHint> hint = ReadConnectivityHint()) {
    ApplyConnectivityHint(*hint, network);
  } else {
    ApplyNetworkList(network);
  }
  ApplyAdapters(network);
  return network;
}

ConnectivityLevel LevelOfHint(int hint_level) {
  switch (hint_level) {
    case kConnectivityLevelNone:
      return ConnectivityLevel::kNone;
    case kConnectivityLevelLocalAccess:
      return ConnectivityLevel::kLocal;
    case kConnectivityLevelInternetAccess:
      return ConnectivityLevel::kInternet;
    case kConnectivityLevelConstrainedInternetAccess:
      return ConnectivityLevel::kCaptive;
    default:
      return ConnectivityLevel::kUnknown;
  }
}

int64_t TransportOfInterfaceType(ULONG interface_type) {
  switch (interface_type) {
    case IF_TYPE_IEEE80211:
      return kTransportWifi;
    case IF_TYPE_ETHERNET_CSMACD:
      return kTransportEthernet;
    case IF_TYPE_WWANPP:
    case IF_TYPE_WWANPP2:
      return kTransportCellular;
    case IF_TYPE_PPP:
    case IF_TYPE_TUNNEL:
    case IF_TYPE_PROP_VIRTUAL:
      return kTransportVpn;
    default:
      return kTransportOther;
  }
}

bool HasLink(const SystemNetwork& network) {
  switch (network.level) {
    case ConnectivityLevel::kNone:
      return false;
    case ConnectivityLevel::kInternet:
    case ConnectivityLevel::kCaptive:
      return true;
    default:
      return network.has_route;
  }
}

NetworkReachabilityMessage ReachabilityOf(const SystemNetwork& network,
                                          std::optional<ProbeVerdict> verdict,
                                          bool is_probe_pending) {
  if (!HasLink(network)) {
    return NetworkReachabilityMessage::kOffline;
  }
  if (verdict) {
    switch (*verdict) {
      case ProbeVerdict::kOnline:
        return NetworkReachabilityMessage::kOnline;
      case ProbeVerdict::kCaptive:
        return NetworkReachabilityMessage::kCaptive;
      case ProbeVerdict::kFailed:
        return NetworkReachabilityMessage::kDegraded;
      case ProbeVerdict::kInconclusive:
        break;
    }
  }
  switch (network.level) {
    case ConnectivityLevel::kCaptive:
      return NetworkReachabilityMessage::kCaptive;
    case ConnectivityLevel::kLocal:
      return is_probe_pending ? NetworkReachabilityMessage::kWaiting
                              : NetworkReachabilityMessage::kDegraded;
    default:
      return NetworkReachabilityMessage::kOnline;
  }
}

NetworkMessage NetworkMessageOf(const SystemNetwork& network,
                                NetworkReachabilityMessage reachability) {
  const bool is_offline =
      reachability == NetworkReachabilityMessage::kOffline;
  return NetworkMessage(nullptr, reachability,
                        is_offline ? 0 : network.transports,
                        network.is_metered, network.is_constrained, nullptr);
}
}
