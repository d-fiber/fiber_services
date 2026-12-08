#include "daemon/core/background_work.h"

#include <winsock2.h>
#include <windows.h>

#include <memory>
#include <utility>

namespace daemon_plugin {
namespace {
void CALLBACK RunWork(PTP_CALLBACK_INSTANCE, PVOID context) {
  const std::unique_ptr<std::function<void()>> work(
      static_cast<std::function<void()>*>(context));
  try {
    (*work)();
  } catch (...) {
  }
}
}

bool RunInBackground(std::function<void()> work) {
  auto* context = new std::function<void()>(std::move(work));
  if (TrySubmitThreadpoolCallback(&RunWork, context, nullptr)) {
    return true;
  }
  delete context;
  return false;
}
}
