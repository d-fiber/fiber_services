#include "blackbox/blackbox_plugin.h"

#include <memory>

#include "blackbox/crash_file.h"

namespace blackbox_plugin {

void BlackboxPlugin::RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar) {
  registrar->AddPlugin(std::make_unique<BlackboxPlugin>(registrar));
}

BlackboxPlugin::BlackboxPlugin(flutter::PluginRegistrarWindows* registrar) : messenger_(registrar->messenger()) {
  InstallCrashFile();
  blackbox_crash::CrashHostApi::SetUp(messenger_, this);
}

BlackboxPlugin::~BlackboxPlugin() {
  blackbox_crash::CrashHostApi::SetUp(messenger_, nullptr);
}

blackbox_crash::ErrorOr<std::optional<std::string>> BlackboxPlugin::TakePending() {
  return TakePendingCrashes();
}

std::optional<blackbox_crash::FlutterError> BlackboxPlugin::KeepContext(const std::string& context) {
  KeepCrashContext(context);
  return std::nullopt;
}

}
