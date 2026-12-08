#include "daemon/core/task_queue.h"

#include <utility>

namespace daemon_plugin {
TaskQueue::TaskQueue(HWND window, UINT message)
    : window_(window), message_(message) {}

bool TaskQueue::Post(std::function<void()> task) {
  std::lock_guard<std::mutex> lock(mutex_);
  if (window_ == nullptr) {
    return false;
  }
  tasks_.push_back(std::move(task));
  if (!is_signaled_) {
    is_signaled_ = PostMessageW(window_, message_, 0, 0) != FALSE;
  }
  return true;
}

void TaskQueue::RunPending() {
  std::deque<std::function<void()>> tasks;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    is_signaled_ = false;
    tasks.swap(tasks_);
  }
  for (std::function<void()>& task : tasks) {
    task();
  }
}

void TaskQueue::Close() {
  std::deque<std::function<void()>> dropped;
  {
    std::lock_guard<std::mutex> lock(mutex_);
    window_ = nullptr;
    dropped.swap(tasks_);
  }
}
}
