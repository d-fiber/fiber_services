#include "daemon/parts/network/network_reachability.h"

#include <cstring>

typedef struct {
  const gchar* connection_type;
  int64_t transport;
} ConnectionTypeTransport;

static const ConnectionTypeTransport kConnectionTypeTransports[] = {
    {"802-11-wireless", DAEMON_NETWORK_TRANSPORT_WIFI},
    {"802-11-olpc-mesh", DAEMON_NETWORK_TRANSPORT_WIFI},
    {"wifi-p2p", DAEMON_NETWORK_TRANSPORT_WIFI},
    {"802-3-ethernet", DAEMON_NETWORK_TRANSPORT_ETHERNET},
    {"pppoe", DAEMON_NETWORK_TRANSPORT_ETHERNET},
    {"bond", DAEMON_NETWORK_TRANSPORT_ETHERNET},
    {"bridge", DAEMON_NETWORK_TRANSPORT_ETHERNET},
    {"team", DAEMON_NETWORK_TRANSPORT_ETHERNET},
    {"vlan", DAEMON_NETWORK_TRANSPORT_ETHERNET},
    {"macvlan", DAEMON_NETWORK_TRANSPORT_ETHERNET},
    {"gsm", DAEMON_NETWORK_TRANSPORT_CELLULAR},
    {"cdma", DAEMON_NETWORK_TRANSPORT_CELLULAR},
    {"vpn", DAEMON_NETWORK_TRANSPORT_VPN},
    {"wireguard", DAEMON_NETWORK_TRANSPORT_VPN},
    {"tun", DAEMON_NETWORK_TRANSPORT_VPN},
    {"ip-tunnel", DAEMON_NETWORK_TRANSPORT_VPN},
};

static gboolean network_manager_reachability(
    const DaemonNetworkEvidence* evidence,
    DaemonNetworkNetworkReachabilityMessage* reachability) {
  if (!evidence->is_checked_by_network_manager) {
    return FALSE;
  }
  switch (evidence->network_manager_connectivity) {
    case DAEMON_NETWORK_MANAGER_CONNECTIVITY_NONE:
      *reachability = DAEMON_NETWORK_REACHABILITY_MESSAGE_OFFLINE;
      return TRUE;
    case DAEMON_NETWORK_MANAGER_CONNECTIVITY_PORTAL:
      *reachability = DAEMON_NETWORK_REACHABILITY_MESSAGE_CAPTIVE;
      return TRUE;
    case DAEMON_NETWORK_MANAGER_CONNECTIVITY_LIMITED:
      *reachability = evidence->is_confirmed
                          ? DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE
                          : DAEMON_NETWORK_REACHABILITY_MESSAGE_DEGRADED;
      return TRUE;
    case DAEMON_NETWORK_MANAGER_CONNECTIVITY_FULL:
      *reachability = DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE;
      return TRUE;
    default:
      return FALSE;
  }
}

DaemonNetworkNetworkReachabilityMessage daemon_network_reachability(
    const DaemonNetworkEvidence* evidence) {
  DaemonNetworkNetworkReachabilityMessage reachability;
  if (network_manager_reachability(evidence, &reachability)) {
    return reachability;
  }
  if (!evidence->is_available) {
    return DAEMON_NETWORK_REACHABILITY_MESSAGE_OFFLINE;
  }
  switch (evidence->probe_verdict) {
    case DAEMON_PROBE_VERDICT_ONLINE:
      return DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE;
    case DAEMON_PROBE_VERDICT_CAPTIVE:
      return DAEMON_NETWORK_REACHABILITY_MESSAGE_CAPTIVE;
    case DAEMON_PROBE_VERDICT_FAILED:
      return evidence->is_confirmed
                 ? DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE
                 : DAEMON_NETWORK_REACHABILITY_MESSAGE_DEGRADED;
    default:
      break;
  }
  if (evidence->system_connectivity == G_NETWORK_CONNECTIVITY_PORTAL) {
    return DAEMON_NETWORK_REACHABILITY_MESSAGE_CAPTIVE;
  }
  if (evidence->system_connectivity == G_NETWORK_CONNECTIVITY_LIMITED &&
      !evidence->is_confirmed) {
    return DAEMON_NETWORK_REACHABILITY_MESSAGE_DEGRADED;
  }
  return DAEMON_NETWORK_REACHABILITY_MESSAGE_ONLINE;
}

gboolean daemon_network_manager_is_trusted(gboolean is_check_available,
                                           gboolean is_check_enabled,
                                           guint32 connectivity) {
  return is_check_available && is_check_enabled &&
         connectivity >= DAEMON_NETWORK_MANAGER_CONNECTIVITY_NONE &&
         connectivity <= DAEMON_NETWORK_MANAGER_CONNECTIVITY_FULL;
}

int64_t daemon_network_transports_from_connection_type(
    const gchar* connection_type) {
  if (connection_type == nullptr || connection_type[0] == '\0') {
    return 0;
  }
  for (gsize index = 0; index < G_N_ELEMENTS(kConnectionTypeTransports);
       index++) {
    if (strcmp(connection_type,
               kConnectionTypeTransports[index].connection_type) == 0) {
      return kConnectionTypeTransports[index].transport;
    }
  }
  return DAEMON_NETWORK_TRANSPORT_OTHER;
}
