#ifndef FLUTTER_PLUGIN_DAEMON_MEMORY_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_MEMORY_STATE_H_

#include <winsock2.h>
#include <windows.h>

#include <optional>

#include "daemon/bridge/memory.g.h"

namespace daemon_plugin {
using daemon_memory::MemoryMessage;
using daemon_memory::MemoryPressureMessage;

std::optional<MemoryMessage> ReadMemory(
    std::optional<MemoryPressureMessage> pressure);
}

#endif
