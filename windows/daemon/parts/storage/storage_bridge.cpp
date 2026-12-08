#include "daemon/parts/storage/storage_bridge.h"

namespace daemon_plugin {
namespace {
constexpr UINT_PTR kStorageTimerId = 0xCA1EB5E6;

constexpr UINT kStorageCheckIntervalMs = 60000;
}

StorageBridge::StorageBridge(flutter::BinaryMessenger* messenger,
                             TaskWindow& tasks)
    : tasks_(tasks), notifier_(messenger) {}

StorageBridge::~StorageBridge() {
  Listen(false);
}

daemon_storage::ErrorOr<std::optional<StorageMessage>>
StorageBridge::Read() {
  return ReadStorage();
}

daemon_storage::ErrorOr<std::optional<StorageMessage>> StorageBridge::Listen(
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

void StorageBridge::Start() {
  tasks_.StartTimer(kStorageTimerId, kStorageCheckIntervalMs,
                    [this] { Refresh(); });
  notifier_.Start(ReadStorage());
}

void StorageBridge::Stop() {
  tasks_.StopTimer(kStorageTimerId);
  notifier_.Stop();
}

void StorageBridge::Refresh() {
  if (const std::optional<StorageMessage> storage = ReadStorage()) {
    notifier_.Send(*storage);
  }
}
}
