#include "blackbox/blackbox_plugin.h"
#include "daemon/daemon_plugin.h"

#include "include/fiber_services/fiber_services_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

void FiberServicesPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  flutter::PluginRegistrarWindows* windows_registrar =
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar);
  blackbox_plugin::BlackboxPlugin::RegisterWithRegistrar(windows_registrar);
  daemon_plugin::DaemonPlugin::RegisterWithRegistrar(windows_registrar);
}
