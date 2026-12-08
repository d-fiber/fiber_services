#ifndef FLUTTER_PLUGIN_DAEMON_CPU_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_CPU_STATE_H_

#include <winsock2.h>
#include <windows.h>

#include <cstdint>
#include <optional>

#include "daemon/bridge/cpu.g.h"

namespace daemon_plugin {
using daemon_cpu::CpuArchitectureMessage;
using daemon_cpu::CpuMessage;

struct CpuTimes {
  uint64_t idle;
  uint64_t kernel;
  uint64_t user;
};

std::optional<CpuTimes> ReadCpuTimes();

double CpuLoadBetween(const CpuTimes& previous, const CpuTimes& current);

CpuArchitectureMessage CpuArchitectureFromMachine(USHORT machine);

CpuMessage ReadCpu(std::optional<double> load);
}

#endif
