#ifndef FLUTTER_PLUGIN_DAEMON_BYTE_ROUNDING_H_
#define FLUTTER_PLUGIN_DAEMON_BYTE_ROUNDING_H_

#include <cstdint>

namespace daemon_plugin {
constexpr int64_t kByteGranularity = int64_t{100} * 1024 * 1024;

constexpr int64_t RoundDownBytes(int64_t bytes) {
  return bytes <= 0 ? 0 : bytes - bytes % kByteGranularity;
}
}

#endif
