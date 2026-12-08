#ifndef FLUTTER_PLUGIN_DAEMON_STORAGE_BRIDGE_H_
#define FLUTTER_PLUGIN_DAEMON_STORAGE_BRIDGE_H_

#include "daemon/parts/storage/storage_state.h"
#include "daemon/core/task_window.h"

#include "daemon/core/change_notifier.h"

#include <optional>

namespace daemon_plugin {
class StorageBridge : public daemon_storage::StorageHostApi {
 public:
  StorageBridge(flutter::BinaryMessenger* messenger, TaskWindow& tasks);

  ~StorageBridge() override;

  StorageBridge(const StorageBridge&) = delete;
  StorageBridge& operator=(const StorageBridge&) = delete;

  daemon_storage::ErrorOr<std::optional<StorageMessage>> Read()
      override;
  daemon_storage::ErrorOr<std::optional<StorageMessage>> Listen(
      bool is_listening) override;

 private:
  void Start();
  void Stop();

  void Refresh();

  TaskWindow& tasks_;
  ChangeNotifier<daemon_storage::StorageFlutterApi, StorageMessage>
      notifier_;
};
}

#endif
