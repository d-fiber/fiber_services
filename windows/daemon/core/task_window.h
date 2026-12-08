#ifndef FLUTTER_PLUGIN_DAEMON_TASK_WINDOW_H_
#define FLUTTER_PLUGIN_DAEMON_TASK_WINDOW_H_

#include <winsock2.h>
#include <windows.h>

#include <functional>
#include <map>
#include <memory>

#include "daemon/core/task_queue.h"

namespace daemon_plugin {
class TaskWindow {
 public:
  TaskWindow();

  ~TaskWindow();

  TaskWindow(const TaskWindow&) = delete;
  TaskWindow& operator=(const TaskWindow&) = delete;

  const std::shared_ptr<TaskQueue>& queue() const { return queue_; }

  bool StartTimer(UINT_PTR id, UINT interval_ms, std::function<void()> on_fire);

  bool StartOneShot(UINT_PTR id, UINT delay_ms, std::function<void()> on_fire);

  void StopTimer(UINT_PTR id);

  bool IsTimerRunning(UINT_PTR id) const;

  void Close();

 private:
  struct Timer {
    std::function<void()> on_fire;
    bool repeats;
  };

  static LRESULT CALLBACK WindowProc(HWND window,
                                     UINT message,
                                     WPARAM wparam,
                                     LPARAM lparam);

  bool Schedule(UINT_PTR id, UINT delay_ms, Timer timer);

  void Fire(UINT_PTR id);

  HWND window_ = nullptr;
  std::shared_ptr<TaskQueue> queue_;
  std::map<UINT_PTR, Timer> timers_;
};
}

#endif
