#include "daemon/core/task_window.h"

#include <utility>
#include <vector>

namespace daemon_plugin {
namespace {
constexpr wchar_t kWindowClassName[] = L"FiberDaemonTaskWindow";

constexpr UINT kRunTasksMessage = WM_APP + 0x0D;

HINSTANCE ModuleInstance(WNDPROC window_proc) {
  HMODULE module = nullptr;
  if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS |
                              GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                          reinterpret_cast<LPCWSTR>(window_proc), &module)) {
    return GetModuleHandleW(nullptr);
  }
  return module;
}

bool RegisterWindowClass(HINSTANCE instance, WNDPROC window_proc) {
  WNDCLASSEXW window_class{};
  window_class.cbSize = static_cast<UINT>(sizeof(window_class));
  window_class.lpfnWndProc = window_proc;
  window_class.hInstance = instance;
  window_class.lpszClassName = kWindowClassName;
  return RegisterClassExW(&window_class) != 0 ||
         GetLastError() == ERROR_CLASS_ALREADY_EXISTS;
}
}

TaskWindow::TaskWindow() {
  const HINSTANCE instance = ModuleInstance(&TaskWindow::WindowProc);
  if (RegisterWindowClass(instance, &TaskWindow::WindowProc)) {
    window_ = CreateWindowExW(0, kWindowClassName, L"", 0, 0, 0, 0, 0,
                              HWND_MESSAGE, nullptr, instance, this);
  }
  queue_ = std::make_shared<TaskQueue>(window_, kRunTasksMessage);
}

TaskWindow::~TaskWindow() {
  Close();
}

bool TaskWindow::StartTimer(UINT_PTR id,
                            UINT interval_ms,
                            std::function<void()> on_fire) {
  return Schedule(id, interval_ms, Timer{std::move(on_fire), true});
}

bool TaskWindow::StartOneShot(UINT_PTR id,
                              UINT delay_ms,
                              std::function<void()> on_fire) {
  return Schedule(id, delay_ms, Timer{std::move(on_fire), false});
}

void TaskWindow::StopTimer(UINT_PTR id) {
  if (timers_.erase(id) > 0 && window_ != nullptr) {
    KillTimer(window_, id);
  }
}

bool TaskWindow::IsTimerRunning(UINT_PTR id) const {
  return timers_.find(id) != timers_.end();
}

void TaskWindow::Close() {
  queue_->Close();
  if (window_ == nullptr) {
    timers_.clear();
    return;
  }
  for (const auto& timer : timers_) {
    KillTimer(window_, timer.first);
  }
  timers_.clear();
  SetWindowLongPtrW(window_, GWLP_USERDATA, 0);
  DestroyWindow(window_);
  window_ = nullptr;
}

bool TaskWindow::Schedule(UINT_PTR id, UINT delay_ms, Timer timer) {
  if (window_ == nullptr || SetTimer(window_, id, delay_ms, nullptr) == 0) {
    timers_.erase(id);
    return false;
  }
  timers_.insert_or_assign(id, std::move(timer));
  return true;
}

void TaskWindow::Fire(UINT_PTR id) {
  const auto found = timers_.find(id);
  if (found == timers_.end()) {
    KillTimer(window_, id);
    return;
  }
  const std::function<void()> on_fire = found->second.on_fire;
  if (!found->second.repeats) {
    timers_.erase(found);
    KillTimer(window_, id);
  }
  on_fire();
}

LRESULT CALLBACK TaskWindow::WindowProc(HWND window,
                                        UINT message,
                                        WPARAM wparam,
                                        LPARAM lparam) {
  if (message == WM_NCCREATE) {
    const auto* create = reinterpret_cast<const CREATESTRUCTW*>(lparam);
    SetWindowLongPtrW(window, GWLP_USERDATA,
                      reinterpret_cast<LONG_PTR>(create->lpCreateParams));
    return DefWindowProcW(window, message, wparam, lparam);
  }
  auto* self =
      reinterpret_cast<TaskWindow*>(GetWindowLongPtrW(window, GWLP_USERDATA));
  if (self != nullptr) {
    if (message == kRunTasksMessage) {
      self->queue_->RunPending();
      return 0;
    }
    if (message == WM_TIMER) {
      self->Fire(static_cast<UINT_PTR>(wparam));
      return 0;
    }
  }
  return DefWindowProcW(window, message, wparam, lparam);
}
}
