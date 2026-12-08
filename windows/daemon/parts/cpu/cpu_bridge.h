#ifndef FLUTTER_PLUGIN_DAEMON_CPU_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_CPU_BRIDGE_H_

#include "daemon/parts/cpu/cpu_load_meter.h"
#include "daemon/parts/cpu/cpu_state.h"
#include "daemon/core/task_window.h"

#include "daemon/core/change_notifier.h"

#include <optional>

namespace daemon_plugin {
class CpuBridge : public daemon_cpu::CpuHostApi {
 public:
  CpuBridge(flutter::BinaryMessenger* messenger, TaskWindow& tasks);

  ~CpuBridge() override;

  CpuBridge(const CpuBridge&) = delete;
  CpuBridge& operator=(const CpuBridge&) = delete;

  daemon_cpu::ErrorOr<std::optional<CpuMessage>> Read() override;
  daemon_cpu::ErrorOr<std::optional<CpuMessage>> Listen(
      bool is_listening) override;

 private:
  void Start();
  void Stop();

  TaskWindow& tasks_;
  ChangeNotifier<daemon_cpu::CpuFlutterApi, CpuMessage> notifier_;
  CpuLoadMeter read_meter_;
  CpuLoadMeter listen_meter_;
};
}

#endif
