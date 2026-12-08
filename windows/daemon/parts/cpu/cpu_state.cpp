#include "daemon/parts/cpu/cpu_state.h"

#include <cmath>
#include <string>
#include <string_view>

#include "daemon/core/registry.h"
#include "daemon/core/text.h"

namespace daemon_plugin {
namespace {
constexpr wchar_t kProcessorKey[] =
    L"HARDWARE\\DESCRIPTION\\System\\CentralProcessor\\0";

using IsWow64Process2Function = BOOL(WINAPI*)(HANDLE, USHORT*, USHORT*);

USHORT MachineFromProcessorArchitecture(WORD architecture) {
  switch (architecture) {
    case PROCESSOR_ARCHITECTURE_ARM64:
      return IMAGE_FILE_MACHINE_ARM64;
    case PROCESSOR_ARCHITECTURE_AMD64:
      return IMAGE_FILE_MACHINE_AMD64;
    case PROCESSOR_ARCHITECTURE_INTEL:
      return IMAGE_FILE_MACHINE_I386;
    case PROCESSOR_ARCHITECTURE_ARM:
      return IMAGE_FILE_MACHINE_ARMNT;
    default:
      return IMAGE_FILE_MACHINE_UNKNOWN;
  }
}

USHORT ReadNativeMachine() {
  const HMODULE kernel = GetModuleHandleW(L"kernel32.dll");
  if (kernel != nullptr) {
    const auto is_wow64_process2 = reinterpret_cast<IsWow64Process2Function>(
        GetProcAddress(kernel, "IsWow64Process2"));
    USHORT process_machine = IMAGE_FILE_MACHINE_UNKNOWN;
    USHORT native_machine = IMAGE_FILE_MACHINE_UNKNOWN;
    if (is_wow64_process2 != nullptr &&
        is_wow64_process2(GetCurrentProcess(), &process_machine,
                          &native_machine) &&
        native_machine != IMAGE_FILE_MACHINE_UNKNOWN) {
      return native_machine;
    }
  }
  SYSTEM_INFO info{};
  GetNativeSystemInfo(&info);
  return MachineFromProcessorArchitecture(info.wProcessorArchitecture);
}

struct CpuInfo {
  int64_t cores;
  std::string model;
  CpuArchitectureMessage architecture;
};

CpuInfo ReadCpuInfo() {
  const std::optional<std::string> model = ReadRegistryString(
      HKEY_LOCAL_MACHINE, kProcessorKey, L"ProcessorNameString");
  return CpuInfo{
      static_cast<int64_t>(GetActiveProcessorCount(ALL_PROCESSOR_GROUPS)),
      model ? std::string(Trim(*model)) : std::string(),
      CpuArchitectureFromMachine(ReadNativeMachine())};
}

const CpuInfo& Cpu() {
  static const CpuInfo cpu = ReadCpuInfo();
  return cpu;
}

uint64_t TicksFromFileTime(const FILETIME& time) {
  return (static_cast<uint64_t>(time.dwHighDateTime) << 32) |
         time.dwLowDateTime;
}
}

std::optional<CpuTimes> ReadCpuTimes() {
  FILETIME idle{};
  FILETIME kernel{};
  FILETIME user{};
  if (!GetSystemTimes(&idle, &kernel, &user)) {
    return std::nullopt;
  }
  return CpuTimes{TicksFromFileTime(idle), TicksFromFileTime(kernel),
                  TicksFromFileTime(user)};
}

double CpuLoadBetween(const CpuTimes& previous, const CpuTimes& current) {
  if (current.idle < previous.idle || current.kernel < previous.kernel ||
      current.user < previous.user) {
    return 0;
  }
  const uint64_t idle = current.idle - previous.idle;
  const uint64_t total =
      (current.kernel - previous.kernel) + (current.user - previous.user);
  if (total == 0 || idle >= total) {
    return 0;
  }
  const double busy =
      static_cast<double>(total - idle) / static_cast<double>(total);
  return std::round(busy * 100.0) / 100.0;
}

CpuArchitectureMessage CpuArchitectureFromMachine(USHORT machine) {
  switch (machine) {
    case IMAGE_FILE_MACHINE_ARM64:
      return CpuArchitectureMessage::kArm64;
    case IMAGE_FILE_MACHINE_AMD64:
      return CpuArchitectureMessage::kX64;
    case IMAGE_FILE_MACHINE_I386:
      return CpuArchitectureMessage::kX86;
    case IMAGE_FILE_MACHINE_ARM:
    case IMAGE_FILE_MACHINE_THUMB:
    case IMAGE_FILE_MACHINE_ARMNT:
      return CpuArchitectureMessage::kArm;
    default:
      return CpuArchitectureMessage::kOther;
  }
}

CpuMessage ReadCpu(std::optional<double> load) {
  const CpuInfo& cpu = Cpu();
  return CpuMessage(cpu.cores, cpu.model, cpu.architecture,
                    load ? &*load : nullptr);
}
}
