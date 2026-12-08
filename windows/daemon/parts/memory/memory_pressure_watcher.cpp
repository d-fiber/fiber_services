#include "daemon/parts/memory/memory_pressure_watcher.h"

#include <utility>

namespace daemon_plugin {
namespace {
std::optional<bool> IsSignaled(HANDLE notification) {
  BOOL state = FALSE;
  if (notification == nullptr ||
      !QueryMemoryResourceNotification(notification, &state)) {
    return std::nullopt;
  }
  return state != FALSE;
}

void CALLBACK OnWaitSignaled(PTP_CALLBACK_INSTANCE,
                             PVOID context,
                             PTP_WAIT,
                             TP_WAIT_RESULT) {
  auto* target = static_cast<MemoryPressureWatcher::Target*>(context);
  std::shared_ptr<MemoryPressureWatcher::Target> owner =
      target->shared_from_this();
  target->queue->Post([owner] {
    if (owner->on_signaled) {
      owner->on_signaled();
    }
  });
}
}

MemoryPressureWatcher::~MemoryPressureWatcher() {
  Unwatch();
}

std::optional<MemoryPressureMessage> MemoryPressureWatcher::Watch(
    std::shared_ptr<TaskQueue> queue,
    std::function<void(MemoryPressureMessage)> on_change) {
  Unwatch();
  low_memory_ =
      CreateMemoryResourceNotification(LowMemoryResourceNotification);
  high_memory_ =
      CreateMemoryResourceNotification(HighMemoryResourceNotification);
  const std::optional<bool> is_low = IsSignaled(low_memory_);
  if (!is_low) {
    Unwatch();
    return std::nullopt;
  }
  pressure_ = *is_low ? MemoryPressureMessage::kWarning
                      : MemoryPressureMessage::kNormal;
  on_change_ = std::move(on_change);
  if (queue && high_memory_ != nullptr) {
    target_ = std::make_shared<Target>();
    target_->queue = std::move(queue);
    target_->on_signaled = [this] { OnSignaled(); };
    wait_ = CreateThreadpoolWait(&OnWaitSignaled, target_.get(), nullptr);
    Arm();
  }
  return pressure_;
}

void MemoryPressureWatcher::Unwatch() {
  if (wait_ != nullptr) {
    SetThreadpoolWait(wait_, nullptr, nullptr);
    WaitForThreadpoolWaitCallbacks(wait_, TRUE);
    CloseThreadpoolWait(wait_);
    wait_ = nullptr;
  }
  if (target_) {
    target_->on_signaled = nullptr;
    target_.reset();
  }
  if (low_memory_ != nullptr) {
    CloseHandle(low_memory_);
    low_memory_ = nullptr;
  }
  if (high_memory_ != nullptr) {
    CloseHandle(high_memory_);
    high_memory_ = nullptr;
  }
  on_change_ = nullptr;
  pressure_.reset();
}

std::optional<MemoryPressureMessage> MemoryPressureWatcher::pressure() const {
  return pressure_;
}

void MemoryPressureWatcher::Arm() {
  if (wait_ == nullptr || !pressure_) {
    return;
  }
  SetThreadpoolWait(wait_,
                    *pressure_ == MemoryPressureMessage::kNormal ? low_memory_
                                                                 : high_memory_,
                    nullptr);
}

void MemoryPressureWatcher::OnSignaled() {
  if (!pressure_) {
    return;
  }
  const HANDLE awaited = *pressure_ == MemoryPressureMessage::kNormal
                             ? low_memory_
                             : high_memory_;
  if (IsSignaled(awaited).value_or(false)) {
    pressure_ = *pressure_ == MemoryPressureMessage::kNormal
                    ? MemoryPressureMessage::kWarning
                    : MemoryPressureMessage::kNormal;
  }
  Arm();
  if (on_change_) {
    on_change_(*pressure_);
  }
}

std::optional<MemoryPressureMessage> ReadMemoryPressure() {
  const HANDLE low_memory =
      CreateMemoryResourceNotification(LowMemoryResourceNotification);
  const std::optional<bool> is_low = IsSignaled(low_memory);
  if (low_memory != nullptr) {
    CloseHandle(low_memory);
  }
  if (!is_low) {
    return std::nullopt;
  }
  return *is_low ? MemoryPressureMessage::kWarning
                 : MemoryPressureMessage::kNormal;
}
}
