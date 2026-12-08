#ifndef FLUTTER_PLUGIN_DAEMON_CONNECTIVITY_HINT_H_
#define FLUTTER_PLUGIN_DAEMON_CONNECTIVITY_HINT_H_

#include <winsock2.h>
#include <windows.h>

#include <optional>

namespace daemon_plugin {
struct ConnectivityHint {
  int level;
  int cost;
  BOOLEAN approaching_data_limit;
  BOOLEAN over_data_limit;
  BOOLEAN roaming;
};

constexpr int kConnectivityLevelUnknown = 0;
constexpr int kConnectivityLevelNone = 1;
constexpr int kConnectivityLevelLocalAccess = 2;
constexpr int kConnectivityLevelInternetAccess = 3;
constexpr int kConnectivityLevelConstrainedInternetAccess = 4;
constexpr int kConnectivityLevelHidden = 5;

constexpr int kConnectivityCostUnknown = 0;
constexpr int kConnectivityCostUnrestricted = 1;
constexpr int kConnectivityCostFixed = 2;
constexpr int kConnectivityCostVariable = 3;

using ConnectivityHintCallback = void(WINAPI*)(PVOID context,
                                               ConnectivityHint hint);

using NotifyConnectivityHintChangeFunction =
    DWORD(WINAPI*)(ConnectivityHintCallback callback,
                   PVOID context,
                   BOOLEAN initial_notification,
                   HANDLE* notification);

NotifyConnectivityHintChangeFunction FindNotifyConnectivityHintChange();

std::optional<ConnectivityHint> ReadConnectivityHint();
}

#endif
