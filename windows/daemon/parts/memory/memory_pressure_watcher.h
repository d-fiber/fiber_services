#ifndef FLUTTER_PLUGIN_DAEMON_MEMORY_PRESSURE_WATCHER_H_
#define FLUTTER_PLUGIN_DAEMON_MEMORY_PRESSURE_WATCHER_H_

#include <winsock2.h>
#include <windows.h>

#include <functional>
#include <memory>
#include <optional>

#include "daemon/bridge/memory.g.h"
#include "daemon/core/task_queue.h"

namespace daemon_plugin {
using daemon_memory::MemoryPressureMessage;

class MemoryPressureWatcher {
 public:
  MemoryPressureWatcher() = default;

  ~MemoryPressureWatcher();

  MemoryPressureWatcher(const MemoryPressureWatcher&) = delete;
  MemoryPressureWatcher& operator=(const MemoryPressureWatcher&) = delete;

  std::optional<MemoryPressureMessage> Watch(
      std::shared_ptr<TaskQueue> queue,
      std::function<void(MemoryPressureMessage)> on_change);

  void Unwatch();

  std::optional<MemoryPressureMessage> pressure() const;

  struct Target : std::enable_shared_from_this<Target> {
    std::shared_ptr<TaskQueue> queue;
    std::function<void()> on_signaled;
  };

 private:
  void Arm();

  void OnSignaled();

  std::shared_ptr<Target> target_;
  HANDLE low_memory_ = nullptr;
  HANDLE high_memory_ = nullptr;
  PTP_WAIT wait_ = nullptr;
  std::function<void(MemoryPressureMessage)> on_change_;
  std::optional<MemoryPressureMessage> pressure_;
};

std::optional<MemoryPressureMessage> ReadMemoryPressure();
}

#endif
