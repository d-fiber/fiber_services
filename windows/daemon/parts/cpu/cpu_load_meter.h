#ifndef FLUTTER_PLUGIN_DAEMON_CPU_LOAD_METER_H_
#define FLUTTER_PLUGIN_DAEMON_CPU_LOAD_METER_H_

#include <winsock2.h>
#include <windows.h>

#include <optional>

#include "daemon/parts/cpu/cpu_state.h"

namespace daemon_plugin {
class CpuLoadMeter {
 public:
  CpuLoadMeter() = default;

  std::optional<double> Sample();

  std::optional<double> SampleAt(const std::optional<CpuTimes>& times,
                                 ULONGLONG now_ms);

  void Forget();

 private:
  std::optional<CpuTimes> baseline_;
  ULONGLONG baseline_ms_ = 0;
  std::optional<double> last_load_;
};
}

#endif
