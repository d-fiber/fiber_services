#ifndef FLUTTER_PLUGIN_DAEMON_TASK_QUEUE_H_
#define FLUTTER_PLUGIN_DAEMON_TASK_QUEUE_H_

#include <winsock2.h>
#include <windows.h>

#include <deque>
#include <functional>
#include <mutex>

namespace daemon_plugin {
class TaskQueue {
 public:
  TaskQueue(HWND window, UINT message);

  TaskQueue(const TaskQueue&) = delete;
  TaskQueue& operator=(const TaskQueue&) = delete;

  bool Post(std::function<void()> task);

  void RunPending();

  void Close();

 private:
  std::mutex mutex_;
  HWND window_;
  UINT message_;
  bool is_signaled_ = false;
  std::deque<std::function<void()>> tasks_;
};
}

#endif
