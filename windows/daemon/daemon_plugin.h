#ifndef FLUTTER_PLUGIN_DAEMON_PLUGIN_H_
#define FLUTTER_PLUGIN_DAEMON_PLUGIN_H_

#include "daemon/parts/battery/battery_bridge.h"
#include "daemon/parts/cpu/cpu_bridge.h"
#include "daemon/identity/identity_bridge.h"
#include "daemon/lifecycle/lifecycle_bridge.h"
#include "daemon/parts/memory/memory_bridge.h"
#include "daemon/parts/network/network_bridge.h"
#include "daemon/events/power_events/power_events_bridge.h"
#include "daemon/parts/region/region_bridge.h"
#include "daemon/parts/storage/storage_bridge.h"
#include "daemon/parts/window/window_bridge.h"
#include "daemon/core/task_window.h"
#include "daemon/core/window_message_hub.h"

#include <flutter/plugin_registrar_windows.h>

namespace daemon_plugin {
class DaemonPlugin : public flutter::Plugin {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  explicit DaemonPlugin(flutter::PluginRegistrarWindows* registrar);

  ~DaemonPlugin() override;

  DaemonPlugin(const DaemonPlugin&) = delete;
  DaemonPlugin& operator=(const DaemonPlugin&) = delete;

 private:
  void StopAll();

  flutter::BinaryMessenger* messenger_;

  TaskWindow tasks_;
  WindowMessageHub hub_;

  NetworkBridge network_;
  BatteryBridge battery_;
  WindowBridge window_;
  StorageBridge storage_;
  IdentityBridge identity_;
  MemoryBridge memory_;
  RegionBridge region_;
  CpuBridge cpu_;
  PowerEventsBridge power_events_;
  LifecycleBridge lifecycle_;
};
}

#endif
