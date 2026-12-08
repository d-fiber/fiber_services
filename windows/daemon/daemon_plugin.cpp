#include "daemon/daemon_plugin.h"

#include <memory>

namespace daemon_plugin {
void DaemonPlugin::RegisterWithRegistrar(
    flutter::PluginRegistrarWindows* registrar) {
  registrar->AddPlugin(std::make_unique<DaemonPlugin>(registrar));
}

DaemonPlugin::DaemonPlugin(flutter::PluginRegistrarWindows* registrar)
    : messenger_(registrar->messenger()),
      tasks_(),
      hub_(registrar),
      network_(messenger_, hub_, tasks_),
      battery_(messenger_, hub_),
      window_(messenger_, hub_),
      storage_(messenger_, tasks_),
      identity_(),
      memory_(messenger_, tasks_),
      region_(messenger_, hub_),
      cpu_(messenger_, tasks_),
      power_events_(messenger_, hub_),
      lifecycle_([this] { StopAll(); }) {
  daemon_lifecycle::LifecycleHostApi::SetUp(messenger_, &lifecycle_);
  daemon_network::NetworkHostApi::SetUp(messenger_, &network_);
  daemon_battery::BatteryHostApi::SetUp(messenger_, &battery_);
  daemon_window::WindowHostApi::SetUp(messenger_, &window_);
  daemon_storage::StorageHostApi::SetUp(messenger_, &storage_);
  daemon_identity::IdentityHostApi::SetUp(messenger_, &identity_);
  daemon_memory::MemoryHostApi::SetUp(messenger_, &memory_);
  daemon_region::RegionHostApi::SetUp(messenger_, &region_);
  daemon_cpu::CpuHostApi::SetUp(messenger_, &cpu_);
  daemon_power_events::PowerEventsHostApi::SetUp(messenger_,
                                                       &power_events_);
}

DaemonPlugin::~DaemonPlugin() {
  daemon_lifecycle::LifecycleHostApi::SetUp(messenger_, nullptr);
  daemon_network::NetworkHostApi::SetUp(messenger_, nullptr);
  daemon_battery::BatteryHostApi::SetUp(messenger_, nullptr);
  daemon_window::WindowHostApi::SetUp(messenger_, nullptr);
  daemon_storage::StorageHostApi::SetUp(messenger_, nullptr);
  daemon_identity::IdentityHostApi::SetUp(messenger_, nullptr);
  daemon_memory::MemoryHostApi::SetUp(messenger_, nullptr);
  daemon_region::RegionHostApi::SetUp(messenger_, nullptr);
  daemon_cpu::CpuHostApi::SetUp(messenger_, nullptr);
  daemon_power_events::PowerEventsHostApi::SetUp(messenger_, nullptr);
  tasks_.queue()->Close();
  network_.Listen(false);
  battery_.Listen(false);
  window_.Listen(false);
  storage_.Listen(false);
  memory_.Listen(false);
  region_.Listen(false);
  cpu_.Listen(false);
  power_events_.Listen(false);
}

void DaemonPlugin::StopAll() {
  network_.Reset();
  battery_.Listen(false);
  window_.Listen(false);
  storage_.Listen(false);
  memory_.Listen(false);
  region_.Listen(false);
  cpu_.Listen(false);
  power_events_.Listen(false);
}
}
