#ifndef FLUTTER_PLUGIN_DAEMON_REGISTRY_H_
#define FLUTTER_PLUGIN_DAEMON_REGISTRY_H_

#include <winsock2.h>
#include <windows.h>

#include <optional>
#include <string>

namespace daemon_plugin {
std::optional<std::string> ReadRegistryString(HKEY root,
                                              const wchar_t* key,
                                              const wchar_t* name);
}

#endif
