#include "daemon/parts/cpu/cpu_load_meter.h"

namespace daemon_plugin {
namespace {
constexpr ULONGLONG kMinimumWindowMs = 1000;
}

std::optional<double> CpuLoadMeter::Sample() {
  return SampleAt(ReadCpuTimes(), GetTickCount64());
}

std::optional<double> CpuLoadMeter::SampleAt(
    const std::optional<CpuTimes>& times,
    ULONGLONG now_ms) {
  if (!times) {
    return std::nullopt;
  }
  if (!baseline_) {
    baseline_ = times;
    baseline_ms_ = now_ms;
    return std::nullopt;
  }
  if (now_ms - baseline_ms_ < kMinimumWindowMs) {
    return last_load_;
  }
  last_load_ = CpuLoadBetween(*baseline_, *times);
  baseline_ = times;
  baseline_ms_ = now_ms;
  return last_load_;
}

void CpuLoadMeter::Forget() {
  baseline_.reset();
  baseline_ms_ = 0;
  last_load_.reset();
}
}
