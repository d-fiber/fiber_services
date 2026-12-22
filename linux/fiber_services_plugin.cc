#include "include/fiber_services/fiber_services_plugin.h"

#include "blackbox/blackbox_plugin.h"
#include "daemon/daemon_plugin.h"

void fiber_services_plugin_register_with_registrar(
    FlPluginRegistrar* registrar) {
  blackbox_plugin_register_with_registrar(registrar);
  daemon_plugin_register_with_registrar(registrar);
}
