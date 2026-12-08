#include "daemon/core/network_change_watcher.h"

#include <ws2tcpip.h>
#include <iphlpapi.h>

#include <utility>

#include "daemon/core/connectivity_hint.h"

namespace daemon_plugin {
namespace {
void PostChanged(PVOID context) {
  auto* target = static_cast<NetworkChangeWatcher::Target*>(context);
  if (target->is_change_pending.exchange(true)) {
    return;
  }
  std::shared_ptr<NetworkChangeWatcher::Target> owner =
      target->shared_from_this();
  if (!target->queue->Post([owner] {
        owner->is_change_pending.store(false);
        if (owner->is_watching) {
          owner->on_change();
        }
      })) {
    target->is_change_pending.store(false);
  }
}

void WINAPI OnInterfaceChanged(PVOID context,
                               PMIB_IPINTERFACE_ROW,
                               MIB_NOTIFICATION_TYPE) {
  PostChanged(context);
}

void WINAPI OnConnectivityHintChanged(PVOID context, ConnectivityHint) {
  PostChanged(context);
}
}

NetworkChangeWatcher::~NetworkChangeWatcher() {
  Unwatch();
}

void NetworkChangeWatcher::Watch(std::shared_ptr<TaskQueue> queue,
                                 std::function<void()> on_change) {
  Unwatch();
  if (!queue) {
    return;
  }
  target_ = std::make_shared<Target>();
  target_->queue = std::move(queue);
  target_->on_change = std::move(on_change);
  target_->is_watching = true;
  if (NotifyIpInterfaceChange(AF_UNSPEC, &OnInterfaceChanged, target_.get(),
                              FALSE, &interface_notification_) != NO_ERROR) {
    interface_notification_ = nullptr;
  }
  const NotifyConnectivityHintChangeFunction notify_connectivity_hint_change =
      FindNotifyConnectivityHintChange();
  if (notify_connectivity_hint_change != nullptr &&
      notify_connectivity_hint_change(&OnConnectivityHintChanged,
                                      target_.get(), FALSE,
                                      &connectivity_notification_) !=
          NO_ERROR) {
    connectivity_notification_ = nullptr;
  }
}

void NetworkChangeWatcher::Unwatch() {
  if (interface_notification_ != nullptr) {
    CancelMibChangeNotify2(interface_notification_);
    interface_notification_ = nullptr;
  }
  if (connectivity_notification_ != nullptr) {
    CancelMibChangeNotify2(connectivity_notification_);
    connectivity_notification_ = nullptr;
  }
  if (target_) {
    target_->is_watching = false;
    target_.reset();
  }
}
}
