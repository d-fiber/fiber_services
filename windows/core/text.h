#ifndef FLUTTER_PLUGIN_DAEMON_TEXT_H_
#define FLUTTER_PLUGIN_DAEMON_TEXT_H_

#include <winsock2.h>
#include <windows.h>

#include <string>
#include <string_view>

namespace daemon_plugin {
std::string Utf8FromWide(std::wstring_view text);

std::wstring WideFromUtf8(std::string_view text);

std::string_view Trim(std::string_view value);
}

#endif
