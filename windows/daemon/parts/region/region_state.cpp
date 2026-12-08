#include "daemon/parts/region/region_state.h"

#include <cstdint>
#include <optional>
#include <string>
#include <string_view>

#include "daemon/core/text.h"

namespace daemon_plugin {
namespace {
using GetTimeZoneIdForWindowsIdFunction = int32_t(__cdecl*)(const wchar_t*,
                                                            int32_t,
                                                            const char*,
                                                            wchar_t*,
                                                            int32_t,
                                                            int*);

using GetDefaultTimeZoneFunction = int32_t(__cdecl*)(wchar_t*, int32_t, int*);

constexpr int32_t kTimeZoneCapacity = 128;

constexpr char kUnknownTimeZone[] = "Etc/Unknown";

HMODULE IcuModule() {
  static const HMODULE module = [] {
    const HMODULE icu =
        LoadLibraryExW(L"icu.dll", nullptr, LOAD_LIBRARY_SEARCH_SYSTEM32);
    return icu != nullptr ? icu
                          : LoadLibraryExW(L"icuin.dll", nullptr,
                                           LOAD_LIBRARY_SEARCH_SYSTEM32);
  }();
  return module;
}

std::optional<std::string> TimeZoneFromBuffer(const wchar_t* buffer,
                                              int32_t length,
                                              int status) {
  if (status > 0 || length <= 0 || length >= kTimeZoneCapacity) {
    return std::nullopt;
  }
  return Utf8FromWide(
      std::wstring_view(buffer, static_cast<size_t>(length)));
}

std::optional<std::string> TimeZoneFromWindowsId(HMODULE icu) {
  const auto get_time_zone_id_for_windows_id =
      reinterpret_cast<GetTimeZoneIdForWindowsIdFunction>(
          GetProcAddress(icu, "ucal_getTimeZoneIDForWindowsID"));
  if (get_time_zone_id_for_windows_id == nullptr) {
    return std::nullopt;
  }
  DYNAMIC_TIME_ZONE_INFORMATION information{};
  if (GetDynamicTimeZoneInformation(&information) == TIME_ZONE_ID_INVALID ||
      information.TimeZoneKeyName[0] == L'\0') {
    return std::nullopt;
  }
  wchar_t buffer[kTimeZoneCapacity] = {};
  int status = 0;
  const int32_t length = get_time_zone_id_for_windows_id(
      information.TimeZoneKeyName, -1, nullptr, buffer, kTimeZoneCapacity,
      &status);
  return TimeZoneFromBuffer(buffer, length, status);
}

std::optional<std::string> DefaultTimeZone(HMODULE icu) {
  const auto get_default_time_zone = reinterpret_cast<GetDefaultTimeZoneFunction>(
      GetProcAddress(icu, "ucal_getDefaultTimeZone"));
  if (get_default_time_zone == nullptr) {
    return std::nullopt;
  }
  wchar_t buffer[kTimeZoneCapacity] = {};
  int status = 0;
  const int32_t length =
      get_default_time_zone(buffer, kTimeZoneCapacity, &status);
  return TimeZoneFromBuffer(buffer, length, status);
}

std::string ReadTimeZoneId() {
  const HMODULE icu = IcuModule();
  if (icu == nullptr) {
    return kUnknownTimeZone;
  }
  if (std::optional<std::string> time_zone = TimeZoneFromWindowsId(icu)) {
    return *time_zone;
  }
  if (std::optional<std::string> time_zone = DefaultTimeZone(icu)) {
    return *time_zone;
  }
  return kUnknownTimeZone;
}
}

RegionMessage ReadRegion() {
  return RegionMessage(ReadTimeZoneId());
}
}
