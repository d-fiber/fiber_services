#include "daemon/core/window_message_hub.h"

#include <utility>
#include <vector>

namespace daemon_plugin {
WindowMessageHub::WindowMessageHub(flutter::PluginRegistrarWindows* registrar)
    : registrar_(registrar) {}

WindowMessageHub::~WindowMessageHub() {
  handlers_.clear();
  UnregisterDelegate();
}

HWND WindowMessageHub::Window() const {
  return delegate_ ? window_ : FindTopLevelWindow();
}

int WindowMessageHub::Subscribe(Handler handler) {
  const int subscription = next_subscription_++;
  handlers_.emplace(subscription, std::move(handler));
  RegisterDelegate();
  return subscription;
}

void WindowMessageHub::Unsubscribe(int subscription) {
  handlers_.erase(subscription);
  if (handlers_.empty()) {
    UnregisterDelegate();
  }
}

HWND WindowMessageHub::FindTopLevelWindow() const {
  flutter::FlutterView* view = registrar_->GetView();
  if (view == nullptr) {
    return nullptr;
  }
  const HWND child = view->GetNativeWindow();
  return child == nullptr ? nullptr : GetAncestor(child, GA_ROOT);
}

void WindowMessageHub::RegisterDelegate() {
  if (delegate_) {
    return;
  }
  window_ = FindTopLevelWindow();
  delegate_ = registrar_->RegisterTopLevelWindowProcDelegate(
      [this](HWND, UINT message, WPARAM wparam, LPARAM lparam) {
        return Dispatch(message, wparam, lparam);
      });
}

void WindowMessageHub::UnregisterDelegate() {
  if (delegate_) {
    registrar_->UnregisterTopLevelWindowProcDelegate(*delegate_);
    delegate_.reset();
  }
  window_ = nullptr;
}

std::optional<LRESULT> WindowMessageHub::Dispatch(UINT message,
                                                  WPARAM wparam,
                                                  LPARAM lparam) {
  std::vector<int> subscriptions;
  subscriptions.reserve(handlers_.size());
  for (const auto& entry : handlers_) {
    subscriptions.push_back(entry.first);
  }
  std::optional<LRESULT> result;
  for (const int subscription : subscriptions) {
    const auto found = handlers_.find(subscription);
    if (found == handlers_.end()) {
      continue;
    }
    const std::optional<LRESULT> handled =
        found->second(message, wparam, lparam);
    if (handled && !result) {
      result = handled;
    }
  }
  return result;
}
}
