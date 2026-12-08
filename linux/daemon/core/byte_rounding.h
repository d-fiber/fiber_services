#ifndef FLUTTER_PLUGIN_DAEMON_BYTE_ROUNDING_H_
#define FLUTTER_PLUGIN_DAEMON_BYTE_ROUNDING_H_

#include <cstdint>

constexpr int64_t kDaemonByteGranularity = INT64_C(100) * 1024 * 1024;

constexpr int64_t daemon_round_down_bytes(int64_t bytes) {
  return bytes <= 0 ? 0 : bytes - bytes % kDaemonByteGranularity;
}

#endif
