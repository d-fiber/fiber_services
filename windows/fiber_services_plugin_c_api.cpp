#include "daemon/daemon_plugin.h"

#include "include/fiber_services/fiber_services_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

void FiberServicesPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  daemon_plugin::DaemonPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
