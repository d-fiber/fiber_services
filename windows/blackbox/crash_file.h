#ifndef FLUTTER_PLUGIN_BLACKBOX_CRASH_FILE_H_
#define FLUTTER_PLUGIN_BLACKBOX_CRASH_FILE_H_

#include <optional>
#include <string>

namespace blackbox_plugin {

void InstallCrashFile();

void KeepCrashContext(const std::string& context);

std::optional<std::string> TakePendingCrashes();

}

#endif
