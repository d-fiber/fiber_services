#include "daemon/parts/memory/memory_bridge.h"

namespace daemon_plugin {
namespace {
constexpr UINT_PTR kMemoryTimerId = 0xCA1EB5E7;

constexpr UINT kMemoryCheckIntervalMs = 30000;
}

MemoryBridge::MemoryBridge(flutter::BinaryMessenger* messenger,
                           TaskWindow& tasks)
    : tasks_(tasks), notifier_(messenger) {}

MemoryBridge::~MemoryBridge() {
  Listen(false);
}

daemon_memory::ErrorOr<std::optional<MemoryMessage>>
MemoryBridge::Read() {
  return ReadMemory(notifier_.is_active() ? pressure_watcher_.pressure()
                                          : ReadMemoryPressure());
}

daemon_memory::ErrorOr<std::optional<MemoryMessage>> MemoryBridge::Listen(
    bool is_listening) {
  if (is_listening == notifier_.is_active()) {
    return notifier_.snapshot();
  }
  if (is_listening) {
    Start();
  } else {
    Stop();
  }
  return notifier_.snapshot();
}

void MemoryBridge::Start() {
  const std::optional<MemoryPressureMessage> pressure =
      pressure_watcher_.Watch(tasks_.queue(),
                              [this](MemoryPressureMessage) { Refresh(); });
  tasks_.StartTimer(kMemoryTimerId, kMemoryCheckIntervalMs,
                    [this] { Refresh(); });
  notifier_.Start(ReadMemory(pressure));
}

void MemoryBridge::Stop() {
  tasks_.StopTimer(kMemoryTimerId);
  pressure_watcher_.Unwatch();
  notifier_.Stop();
}

void MemoryBridge::Refresh() {
  if (const std::optional<MemoryMessage> memory =
          ReadMemory(pressure_watcher_.pressure())) {
    notifier_.Send(*memory);
  }
}
}
