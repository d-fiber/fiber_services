#include "daemon/parts/memory/memory_state.h"

#include <cstdint>

#include "daemon/core/byte_rounding.h"

namespace daemon_plugin {
std::optional<MemoryMessage> ReadMemory(
    std::optional<MemoryPressureMessage> pressure) {
  MEMORYSTATUSEX status{};
  status.dwLength = static_cast<DWORD>(sizeof(status));
  if (!GlobalMemoryStatusEx(&status)) {
    return std::nullopt;
  }
  const int64_t available_bytes =
      RoundDownBytes(static_cast<int64_t>(status.ullAvailPhys));
  return MemoryMessage(static_cast<int64_t>(status.ullTotalPhys),
                       &available_bytes, pressure ? &*pressure : nullptr);
}
}
