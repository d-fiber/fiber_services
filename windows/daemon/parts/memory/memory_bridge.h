#ifndef FLUTTER_PLUGIN_DAEMON_MEMORY_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_MEMORY_BRIDGE_H_

#include "daemon/parts/memory/memory_pressure_watcher.h"
#include "daemon/parts/memory/memory_state.h"
#include "daemon/core/task_window.h"

#include "daemon/core/change_notifier.h"

#include <optional>

namespace daemon_plugin {
class MemoryBridge : public daemon_memory::MemoryHostApi {
 public:
  MemoryBridge(flutter::BinaryMessenger* messenger, TaskWindow& tasks);

  ~MemoryBridge() override;

  MemoryBridge(const MemoryBridge&) = delete;
  MemoryBridge& operator=(const MemoryBridge&) = delete;

  daemon_memory::ErrorOr<std::optional<MemoryMessage>> Read() override;
  daemon_memory::ErrorOr<std::optional<MemoryMessage>> Listen(
      bool is_listening) override;

 private:
  void Start();
  void Stop();

  void Refresh();

  TaskWindow& tasks_;
  ChangeNotifier<daemon_memory::MemoryFlutterApi, MemoryMessage>
      notifier_;
  MemoryPressureWatcher pressure_watcher_;
};
}

#endif
