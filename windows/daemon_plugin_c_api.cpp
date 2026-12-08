#include "daemon_plugin.h"

#include "include/fiber_services/daemon_plugin_c_api.h"

#include <flutter/plugin_registrar_windows.h>

void DaemonPluginCApiRegisterWithRegistrar(
    FlutterDesktopPluginRegistrarRef registrar) {
  daemon_plugin::DaemonPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarManager::GetInstance()
          ->GetRegistrar<flutter::PluginRegistrarWindows>(registrar));
}
