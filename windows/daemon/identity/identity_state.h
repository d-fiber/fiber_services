#ifndef FLUTTER_PLUGIN_DAEMON_IDENTITY_STATE_H_
#define FLUTTER_PLUGIN_DAEMON_IDENTITY_STATE_H_

#include <winsock2.h>
#include <windows.h>

#include <optional>
#include <string>
#include <string_view>

#include "daemon/bridge/identity.g.h"

namespace daemon_plugin {
using daemon_identity::AppMessage;
using daemon_identity::HardwareMessage;
using daemon_identity::IdentityMessage;

struct VersionParts {
  std::string version;
  std::string build_number;
};

std::optional<VersionParts> SplitVersionAtBuild(
    std::string_view product_version);

VersionParts VersionFromFixedInfo(DWORD version_ms, DWORD version_ls);

std::wstring StringFileInfoKey(WORD language,
                               WORD code_page,
                               const wchar_t* name);

std::wstring FileStem(std::wstring_view path);

std::optional<std::string> BiosValueOrNull(std::string_view value);

const AppMessage& App();

const HardwareMessage& Hardware();
}

#endif
