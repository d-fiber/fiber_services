#include "daemon/core/dbus_service.h"

static GDBusProxy* bus_service_proxy_new(GBusType bus,
                                         GDBusProxyFlags flags,
                                         const gchar* name,
                                         const gchar* path,
                                         const gchar* interface) {
  g_autoptr(GError) error = nullptr;
  GDBusProxy* proxy = g_dbus_proxy_new_for_bus_sync(
      bus,
      static_cast<GDBusProxyFlags>(flags |
                                   G_DBUS_PROXY_FLAGS_DO_NOT_AUTO_START),
      nullptr, name, path, interface, nullptr, &error);
  if (proxy == nullptr) {
    g_debug("daemon: cannot reach %s: %s", name, error->message);
  }
  return proxy;
}

GDBusProxy* daemon_dbus_system_proxy_new(const gchar* name,
                                               const gchar* path,
                                               const gchar* interface) {
  return bus_service_proxy_new(G_BUS_TYPE_SYSTEM, G_DBUS_PROXY_FLAGS_NONE,
                               name, path, interface);
}

void daemon_dbus_system_proxy_new_async(const gchar* name,
                                        const gchar* path,
                                        const gchar* interface,
                                        GCancellable* cancellable,
                                        GAsyncReadyCallback callback,
                                        gpointer user_data) {
  g_dbus_proxy_new_for_bus(G_BUS_TYPE_SYSTEM,
                           G_DBUS_PROXY_FLAGS_DO_NOT_AUTO_START, nullptr,
                           name, path, interface, cancellable, callback,
                           user_data);
}

GDBusProxy* daemon_dbus_system_proxy_new_finish(GAsyncResult* result,
                                                gboolean* is_cancelled) {
  g_autoptr(GError) error = nullptr;
  GDBusProxy* proxy = g_dbus_proxy_new_for_bus_finish(result, &error);
  *is_cancelled =
      proxy == nullptr &&
      g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED);
  if (proxy == nullptr && !*is_cancelled) {
    g_debug("daemon: cannot reach a system service: %s", error->message);
  }
  return proxy;
}

gboolean daemon_dbus_changes_any(GVariant* changed_properties,
                                 const gchar* const* invalidated_properties,
                                 const gchar* const* keys) {
  for (const gchar* const* key = keys; *key != nullptr; key++) {
    if (invalidated_properties != nullptr &&
        g_strv_contains(invalidated_properties, *key)) {
      return TRUE;
    }
    if (changed_properties == nullptr) {
      continue;
    }
    g_autoptr(GVariant) value =
        g_variant_lookup_value(changed_properties, *key, nullptr);
    if (value != nullptr) {
      return TRUE;
    }
  }
  return FALSE;
}

gboolean daemon_dbus_is_running(GDBusProxy* proxy) {
  if (proxy == nullptr) {
    return FALSE;
  }
  g_autofree gchar* owner = g_dbus_proxy_get_name_owner(proxy);
  return owner != nullptr;
}

GVariant* daemon_dbus_cached_property(GDBusProxy* proxy,
                                            const gchar* property,
                                            const GVariantType* type) {
  if (proxy == nullptr) {
    return nullptr;
  }
  GVariant* value = g_dbus_proxy_get_cached_property(proxy, property);
  if (value != nullptr && !g_variant_is_of_type(value, type)) {
    g_variant_unref(value);
    return nullptr;
  }
  return value;
}

void daemon_dbus_watch_start(DaemonDBusWatch* watch,
                                   GDBusProxy* proxy,
                                   GCallback properties_changed,
                                   GCallback owner_changed,
                                   gpointer user_data) {
  watch->proxy = proxy;
  watch->properties_handler = 0;
  watch->owner_handler = 0;
  if (proxy == nullptr) {
    return;
  }
  watch->properties_handler = g_signal_connect(proxy, "g-properties-changed",
                                               properties_changed, user_data);
  watch->owner_handler =
      g_signal_connect(proxy, "notify::g-name-owner", owner_changed, user_data);
}

void daemon_dbus_watch_stop(DaemonDBusWatch* watch) {
  if (watch->proxy == nullptr) {
    watch->properties_handler = 0;
    watch->owner_handler = 0;
    return;
  }
  g_clear_signal_handler(&watch->properties_handler, watch->proxy);
  g_clear_signal_handler(&watch->owner_handler, watch->proxy);
  g_clear_object(&watch->proxy);
}
