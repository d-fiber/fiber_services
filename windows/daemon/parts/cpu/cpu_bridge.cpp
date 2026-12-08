#include "daemon/parts/cpu/cpu_bridge.h"

namespace daemon_plugin {
namespace {
constexpr UINT_PTR kCpuTimerId = 0xCA1EB5E9;

constexpr UINT kCpuCheckIntervalMs = 5000;
}

CpuBridge::CpuBridge(flutter::BinaryMessenger* messenger, TaskWindow& tasks)
    : tasks_(tasks), notifier_(messenger) {}

CpuBridge::~CpuBridge() {
  Listen(false);
}

daemon_cpu::ErrorOr<std::optional<CpuMessage>> CpuBridge::Read() {
  return std::optional<CpuMessage>(ReadCpu(read_meter_.Sample()));
}

daemon_cpu::ErrorOr<std::optional<CpuMessage>> CpuBridge::Listen(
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

void CpuBridge::Start() {
  listen_meter_.Forget();
  tasks_.StartTimer(kCpuTimerId, kCpuCheckIntervalMs, [this] {
    notifier_.Send(ReadCpu(listen_meter_.Sample()));
  });
  notifier_.Start(ReadCpu(listen_meter_.Sample()));
}

void CpuBridge::Stop() {
  tasks_.StopTimer(kCpuTimerId);
  listen_meter_.Forget();
  notifier_.Stop();
}
}
