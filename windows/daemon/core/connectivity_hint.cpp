#include "daemon/core/connectivity_hint.h"

namespace daemon_plugin {
namespace {
using GetConnectivityHintFunction = DWORD(WINAPI*)(ConnectivityHint* hint);

HMODULE IpHelperModule() {
  return GetModuleHandleW(L"iphlpapi.dll");
}

GetConnectivityHintFunction FindGetConnectivityHint() {
  static const GetConnectivityHintFunction function = [] {
    const HMODULE module = IpHelperModule();
    return module == nullptr
               ? nullptr
               : reinterpret_cast<GetConnectivityHintFunction>(
                     GetProcAddress(module, "GetNetworkConnectivityHint"));
  }();
  return function;
}
}

NotifyConnectivityHintChangeFunction FindNotifyConnectivityHintChange() {
  static const NotifyConnectivityHintChangeFunction function = [] {
    const HMODULE module = IpHelperModule();
    return module == nullptr
               ? nullptr
               : reinterpret_cast<NotifyConnectivityHintChangeFunction>(
                     GetProcAddress(module,
                                    "NotifyNetworkConnectivityHintChange"));
  }();
  return function;
}

std::optional<ConnectivityHint> ReadConnectivityHint() {
  const GetConnectivityHintFunction get_connectivity_hint =
      FindGetConnectivityHint();
  if (get_connectivity_hint == nullptr) {
    return std::nullopt;
  }
  ConnectivityHint hint{};
  if (get_connectivity_hint(&hint) != NO_ERROR) {
    return std::nullopt;
  }
  return hint;
}
}
