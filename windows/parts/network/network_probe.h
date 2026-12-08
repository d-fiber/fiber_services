#ifndef FLUTTER_PLUGIN_DAEMON_NETWORK_PROBE_H_
#define FLUTTER_PLUGIN_DAEMON_NETWORK_PROBE_H_

#include <winsock2.h>
#include <windows.h>

#include <optional>
#include <string>
#include <string_view>

namespace daemon_plugin {
enum class ProbeVerdict { kOnline, kCaptive, kFailed, kInconclusive };

constexpr DWORD kProbeTimeoutMs = 5000;

std::wstring ProbeAddress(const std::optional<std::wstring>& custom_url,
                          ULONGLONG unique_value);

ProbeVerdict VerdictOfResponse(DWORD status,
                               std::string_view body,
                               bool is_custom);

ProbeVerdict VerdictOfError(DWORD error);

ProbeVerdict RunProbe(const std::wstring& address, bool is_custom);
}

#endif
