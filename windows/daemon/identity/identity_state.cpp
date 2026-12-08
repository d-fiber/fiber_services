#include "daemon/identity/identity_state.h"

#include <winver.h>

#include <algorithm>
#include <cctype>
#include <cstdio>
#include <cwchar>
#include <string>
#include <vector>

#include "daemon/core/registry.h"
#include "daemon/core/text.h"

namespace daemon_plugin {
namespace {
constexpr DWORD kFixedFileInfoSignature = 0xFEEF04BD;

constexpr WORD kRunnerLanguage = 0x0409;
constexpr WORD kRunnerCodePage = 1252;

constexpr wchar_t kBiosKey[] = L"HARDWARE\\DESCRIPTION\\System\\BIOS";

using RtlGetVersionFunction = LONG(WINAPI*)(RTL_OSVERSIONINFOW*);

struct LanguageCodePage {
  WORD language;
  WORD code_page;
};

std::wstring ExecutablePath() {
  std::wstring path(MAX_PATH, L'\0');
  while (path.size() <= 32768) {
    const DWORD size = static_cast<DWORD>(path.size());
    const DWORD length = GetModuleFileNameW(nullptr, path.data(), size);
    if (length == 0) {
      return {};
    }
    if (length < size) {
      path.resize(length);
      return path;
    }
    path.resize(path.size() * 2);
  }
  return {};
}

std::vector<BYTE> ReadVersionResource(const std::wstring& path) {
  if (path.empty()) {
    return {};
  }
  DWORD ignored = 0;
  const DWORD size = GetFileVersionInfoSizeW(path.c_str(), &ignored);
  if (size == 0) {
    return {};
  }
  std::vector<BYTE> resource(size);
  if (!GetFileVersionInfoW(path.c_str(), 0, size, resource.data())) {
    return {};
  }
  return resource;
}

LanguageCodePage FirstTranslation(const std::vector<BYTE>& resource) {
  void* table = nullptr;
  UINT size = 0;
  if (VerQueryValueW(resource.data(), L"\\VarFileInfo\\Translation", &table,
                     &size) &&
      table != nullptr && size >= sizeof(LanguageCodePage)) {
    return *static_cast<const LanguageCodePage*>(table);
  }
  return LanguageCodePage{kRunnerLanguage, kRunnerCodePage};
}

std::string QueryVersionString(const std::vector<BYTE>& resource,
                               const LanguageCodePage& language,
                               const wchar_t* name) {
  const std::wstring key =
      StringFileInfoKey(language.language, language.code_page, name);
  void* value = nullptr;
  UINT length = 0;
  if (!VerQueryValueW(resource.data(), key.c_str(), &value, &length) ||
      value == nullptr || length == 0) {
    return {};
  }
  const auto* text = static_cast<const wchar_t*>(value);
  return Utf8FromWide(std::wstring_view(text, wcsnlen(text, length)));
}

VersionParts ReadVersionParts(const std::vector<BYTE>& resource,
                              const LanguageCodePage& language) {
  const std::string product_version =
      QueryVersionString(resource, language, L"ProductVersion");
  if (std::optional<VersionParts> parts =
          SplitVersionAtBuild(product_version)) {
    return *parts;
  }
  void* value = nullptr;
  UINT length = 0;
  if (VerQueryValueW(resource.data(), L"\\", &value, &length) &&
      value != nullptr && length >= sizeof(VS_FIXEDFILEINFO)) {
    const auto* fixed = static_cast<const VS_FIXEDFILEINFO*>(value);
    if (fixed->dwSignature == kFixedFileInfoSignature) {
      return VersionFromFixedInfo(fixed->dwProductVersionMS,
                                  fixed->dwProductVersionLS);
    }
  }
  return VersionParts{product_version, std::string()};
}

std::optional<std::string> ReadBiosValue(const wchar_t* name) {
  const std::optional<std::string> value =
      ReadRegistryString(HKEY_LOCAL_MACHINE, kBiosKey, name);
  if (!value) {
    return std::nullopt;
  }
  return BiosValueOrNull(*value);
}

struct TokenFlags {
  std::optional<bool> is_sandboxed;
  std::optional<bool> is_elevated;
};

TokenFlags ReadTokenFlags() {
  HANDLE token = nullptr;
  if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) {
    return TokenFlags{};
  }
  TokenFlags flags;
  DWORD size = 0;
  DWORD is_app_container = 0;
  if (GetTokenInformation(token, TokenIsAppContainer, &is_app_container,
                          static_cast<DWORD>(sizeof(is_app_container)),
                          &size)) {
    flags.is_sandboxed = is_app_container != 0;
  }
  TOKEN_ELEVATION elevation{};
  if (GetTokenInformation(token, TokenElevation, &elevation,
                          static_cast<DWORD>(sizeof(elevation)), &size)) {
    flags.is_elevated = elevation.TokenIsElevated != 0;
  }
  CloseHandle(token);
  return flags;
}

AppMessage AppWithEnvironment(const std::string& name,
                              const std::string& package_name,
                              const std::string& version,
                              const std::string& build_number) {
  const TokenFlags flags = ReadTokenFlags();
  return AppMessage(name, package_name, version, build_number,
                    flags.is_sandboxed ? &*flags.is_sandboxed : nullptr,
                    flags.is_elevated ? &*flags.is_elevated : nullptr);
}

AppMessage ReadApp() {
  const std::wstring path = ExecutablePath();
  const std::string package_name = Utf8FromWide(FileStem(path));
  const std::vector<BYTE> resource = ReadVersionResource(path);
  if (resource.empty()) {
    return AppWithEnvironment(std::string(), package_name, std::string(),
                              std::string());
  }
  const LanguageCodePage language = FirstTranslation(resource);
  std::string name = QueryVersionString(resource, language, L"ProductName");
  if (name.empty()) {
    name = QueryVersionString(resource, language, L"FileDescription");
  }
  const VersionParts version = ReadVersionParts(resource, language);
  return AppWithEnvironment(name, package_name, version.version,
                            version.build_number);
}

std::string ReadOsVersion() {
  const HMODULE ntdll = GetModuleHandleW(L"ntdll.dll");
  if (ntdll == nullptr) {
    return {};
  }
  const auto rtl_get_version = reinterpret_cast<RtlGetVersionFunction>(
      GetProcAddress(ntdll, "RtlGetVersion"));
  if (rtl_get_version == nullptr) {
    return {};
  }
  RTL_OSVERSIONINFOW info{};
  info.dwOSVersionInfoSize = sizeof(info);
  if (rtl_get_version(&info) != 0) {
    return {};
  }
  return std::to_string(info.dwMajorVersion) + "." +
         std::to_string(info.dwMinorVersion) + "." +
         std::to_string(info.dwBuildNumber);
}

HardwareMessage ReadHardware() {
  const std::optional<std::string> manufacturer =
      ReadBiosValue(L"SystemManufacturer");
  const std::optional<std::string> model = ReadBiosValue(L"SystemProductName");
  return HardwareMessage(manufacturer ? &*manufacturer : nullptr,
                         model ? &*model : nullptr, "Windows",
                         ReadOsVersion(), nullptr);
}

bool EqualsIgnoringCase(std::string_view value, std::string_view placeholder) {
  return value.size() == placeholder.size() &&
         std::equal(value.begin(), value.end(), placeholder.begin(),
                    [](char a, char b) {
                      return std::tolower(static_cast<unsigned char>(a)) ==
                             std::tolower(static_cast<unsigned char>(b));
                    });
}

constexpr std::string_view kBiosPlaceholders[] = {
    "To Be Filled By O.E.M.", "System manufacturer", "System Product Name",
    "Default string", "Not Applicable", "None"};
}

std::optional<VersionParts> SplitVersionAtBuild(
    std::string_view product_version) {
  const size_t plus = product_version.find('+');
  if (plus == std::string_view::npos) {
    return std::nullopt;
  }
  return VersionParts{std::string(product_version.substr(0, plus)),
                      std::string(product_version.substr(plus + 1))};
}

VersionParts VersionFromFixedInfo(DWORD version_ms, DWORD version_ls) {
  return VersionParts{std::to_string(HIWORD(version_ms)) + "." +
                          std::to_string(LOWORD(version_ms)) + "." +
                          std::to_string(HIWORD(version_ls)),
                      std::to_string(LOWORD(version_ls))};
}

std::wstring StringFileInfoKey(WORD language,
                               WORD code_page,
                               const wchar_t* name) {
  wchar_t table[9] = {};
  swprintf_s(table, _countof(table), L"%04x%04x",
             static_cast<unsigned int>(language),
             static_cast<unsigned int>(code_page));
  return std::wstring(L"\\StringFileInfo\\") + table + L"\\" + name;
}

std::wstring FileStem(std::wstring_view path) {
  const size_t separator = path.find_last_of(L"\\/");
  std::wstring_view name =
      separator == std::wstring_view::npos ? path : path.substr(separator + 1);
  const size_t dot = name.rfind(L'.');
  if (dot != std::wstring_view::npos && dot > 0) {
    name = name.substr(0, dot);
  }
  return std::wstring(name);
}

std::optional<std::string> BiosValueOrNull(std::string_view value) {
  value = Trim(value);
  if (value.empty()) {
    return std::nullopt;
  }
  for (const std::string_view placeholder : kBiosPlaceholders) {
    if (EqualsIgnoringCase(value, placeholder)) {
      return std::nullopt;
    }
  }
  return std::string(value);
}

const AppMessage& App() {
  static const AppMessage app = ReadApp();
  return app;
}

const HardwareMessage& Hardware() {
  static const HardwareMessage hardware = ReadHardware();
  return hardware;
}
}
