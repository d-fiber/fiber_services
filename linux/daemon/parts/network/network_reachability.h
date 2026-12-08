#ifndef FLUTTER_PLUGIN_DAEMON_NETWORK_REACHABILITY_H_
#define FLUTTER_PLUGIN_DAEMON_NETWORK_REACHABILITY_H_

#include <gio/gio.h>

#include "daemon/bridge/network.g.h"
#include "daemon/parts/network/probe_rules.h"

typedef enum {
  DAEMON_NETWORK_MANAGER_CONNECTIVITY_UNKNOWN = 0,
  DAEMON_NETWORK_MANAGER_CONNECTIVITY_NONE = 1,
  DAEMON_NETWORK_MANAGER_CONNECTIVITY_PORTAL = 2,
  DAEMON_NETWORK_MANAGER_CONNECTIVITY_LIMITED = 3,
  DAEMON_NETWORK_MANAGER_CONNECTIVITY_FULL = 4,
} DaemonNetworkManagerConnectivity;

enum {
  DAEMON_NETWORK_TRANSPORT_WIFI = 1,
  DAEMON_NETWORK_TRANSPORT_CELLULAR = 2,
  DAEMON_NETWORK_TRANSPORT_ETHERNET = 4,
  DAEMON_NETWORK_TRANSPORT_VPN = 8,
  DAEMON_NETWORK_TRANSPORT_OTHER = 16,
};

typedef struct {
  gboolean is_available;
  GNetworkConnectivity system_connectivity;
  gboolean is_checked_by_network_manager;
  guint32 network_manager_connectivity;
  DaemonProbeVerdict probe_verdict;
  gboolean is_confirmed;
} DaemonNetworkEvidence;

DaemonNetworkNetworkReachabilityMessage daemon_network_reachability(
    const DaemonNetworkEvidence* evidence);

gboolean daemon_network_manager_is_trusted(
    gboolean is_check_available,
    gboolean is_check_enabled,
    guint32 connectivity);

int64_t daemon_network_transports_from_connection_type(
    const gchar* connection_type);

#endif
