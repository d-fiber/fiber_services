#ifndef FLUTTER_PLUGIN_DAEMON_NETWORK_CHANGE_WATCHER_H_
#define FLUTTER_PLUGIN_DAEMON_NETWORK_CHANGE_WATCHER_H_

#include <winsock2.h>
#include <windows.h>

#include <atomic>
#include <functional>
#include <memory>

#include "daemon/core/task_queue.h"

namespace daemon_plugin {
class NetworkChangeWatcher {
 public:
  NetworkChangeWatcher() = default;

  ~NetworkChangeWatcher();

  NetworkChangeWatcher(const NetworkChangeWatcher&) = delete;
  NetworkChangeWatcher& operator=(const NetworkChangeWatcher&) = delete;

  void Watch(std::shared_ptr<TaskQueue> queue, std::function<void()> on_change);

  void Unwatch();

  struct Target : std::enable_shared_from_this<Target> {
    std::shared_ptr<TaskQueue> queue;
    std::function<void()> on_change;
    std::atomic<bool> is_change_pending{false};
    bool is_watching = false;
  };

 private:
  std::shared_ptr<Target> target_;
  HANDLE interface_notification_ = nullptr;
  HANDLE connectivity_notification_ = nullptr;
};
}

#endif
