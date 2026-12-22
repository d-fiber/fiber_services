#ifndef FLUTTER_PLUGIN_BLACKBOX_PLUGIN_H_
#define FLUTTER_PLUGIN_BLACKBOX_PLUGIN_H_

#include <winsock2.h>
#include <windows.h>

#include <flutter/plugin_registrar_windows.h>

#include "blackbox/bridge/crash.g.h"

namespace blackbox_plugin {

class BlackboxPlugin : public flutter::Plugin, public blackbox_crash::CrashHostApi {
 public:
  static void RegisterWithRegistrar(flutter::PluginRegistrarWindows* registrar);

  explicit BlackboxPlugin(flutter::PluginRegistrarWindows* registrar);

  ~BlackboxPlugin() override;

  BlackboxPlugin(const BlackboxPlugin&) = delete;
  BlackboxPlugin& operator=(const BlackboxPlugin&) = delete;

  blackbox_crash::ErrorOr<std::optional<std::string>> TakePending() override;

  std::optional<blackbox_crash::FlutterError> KeepContext(const std::string& context) override;

 private:
  flutter::BinaryMessenger* messenger_;
};

}

#endif
