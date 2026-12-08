#include "daemon/daemon_plugin.h"

#include <flutter_linux/flutter_linux.h>

#include "daemon/bridge/lifecycle.g.h"
#include "daemon/core/part.h"
#include "daemon/events/power_events/power_events_bridge.h"
#include "daemon/identity/identity_bridge.h"
#include "daemon/parts/battery/battery_bridge.h"
#include "daemon/parts/cpu/cpu_bridge.h"
#include "daemon/parts/memory/memory_bridge.h"
#include "daemon/parts/network/network_bridge.h"
#include "daemon/parts/region/region_bridge.h"
#include "daemon/parts/storage/storage_bridge.h"
#include "daemon/parts/window/window_bridge.h"

#define DAEMON_PLUGIN(obj)                                     \
  (G_TYPE_CHECK_INSTANCE_CAST((obj), daemon_plugin_get_type(), \
                              DaemonPlugin))

static const gchar kPluginDataKey[] = "daemon_plugin";

static const DaemonPart* const kParts[] = {
    &daemon_network_part, &daemon_battery_part, &daemon_window_part,
    &daemon_storage_part, &daemon_identity_part, &daemon_memory_part,
    &daemon_region_part,  &daemon_cpu_part,     &daemon_power_events_part,
};

struct _DaemonPlugin {
  GObject parent_instance;

  FlBinaryMessenger* messenger;

  GObject* bridges[G_N_ELEMENTS(kParts)];
};

G_DEFINE_TYPE(DaemonPlugin, daemon_plugin, g_object_get_type())

static DaemonLifecycleLifecycleHostApiResetResponse* host_reset(
    gpointer user_data) {
  DaemonPlugin* self = DAEMON_PLUGIN(user_data);
  for (gsize index = 0; index < G_N_ELEMENTS(kParts); index++) {
    if (self->bridges[index] == nullptr || kParts[index]->reset == nullptr) {
      continue;
    }
    kParts[index]->reset(self->bridges[index]);
  }
  return daemon_lifecycle_lifecycle_host_api_reset_response_new();
}

static const DaemonLifecycleLifecycleHostApiVTable kLifecycleHostApiVTable = {
    host_reset,
};

static void daemon_plugin_dispose(GObject* object) {
  DaemonPlugin* self = DAEMON_PLUGIN(object);
  if (self->messenger != nullptr) {
    daemon_lifecycle_lifecycle_host_api_clear_method_handlers(self->messenger,
                                                              nullptr);
  }
  for (gsize index = 0; index < G_N_ELEMENTS(kParts); index++) {
    if (self->bridges[index] == nullptr) {
      continue;
    }
    kParts[index]->detach(self->bridges[index], self->messenger);
    g_clear_object(&self->bridges[index]);
  }
  if (self->messenger != nullptr) {
    g_object_remove_weak_pointer(G_OBJECT(self->messenger),
                                 reinterpret_cast<gpointer*>(&self->messenger));
    self->messenger = nullptr;
  }
  G_OBJECT_CLASS(daemon_plugin_parent_class)->dispose(object);
}

static void daemon_plugin_class_init(DaemonPluginClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_plugin_dispose;
}

static void daemon_plugin_init(DaemonPlugin* self) {}

static DaemonPlugin* daemon_plugin_new(
    FlPluginRegistrar* registrar) {
  DaemonPlugin* self = DAEMON_PLUGIN(
      g_object_new(daemon_plugin_get_type(), nullptr));
  self->messenger = fl_plugin_registrar_get_messenger(registrar);
  g_object_add_weak_pointer(G_OBJECT(self->messenger),
                            reinterpret_cast<gpointer*>(&self->messenger));
  for (gsize index = 0; index < G_N_ELEMENTS(kParts); index++) {
    self->bridges[index] = kParts[index]->attach(registrar);
  }
  daemon_lifecycle_lifecycle_host_api_set_method_handlers(
      self->messenger, nullptr, &kLifecycleHostApiVTable, g_object_ref(self),
      g_object_unref);
  return self;
}

void daemon_plugin_register_with_registrar(FlPluginRegistrar* registrar) {
  GObject* messenger = G_OBJECT(fl_plugin_registrar_get_messenger(registrar));
  if (g_object_get_data(messenger, kPluginDataKey) != nullptr) {
    return;
  }
  g_object_set_data_full(messenger, kPluginDataKey,
                         daemon_plugin_new(registrar), g_object_unref);
}
