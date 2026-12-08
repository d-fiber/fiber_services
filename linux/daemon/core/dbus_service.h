#ifndef FLUTTER_PLUGIN_DAEMON_DBUS_SERVICE_H_
#define FLUTTER_PLUGIN_DAEMON_DBUS_SERVICE_H_

#include <gio/gio.h>

typedef struct {
  GDBusProxy* proxy;
  gulong properties_handler;
  gulong owner_handler;
} DaemonDBusWatch;

GDBusProxy* daemon_dbus_system_proxy_new(const gchar* name,
                                               const gchar* path,
                                               const gchar* interface);

void daemon_dbus_system_proxy_new_async(const gchar* name,
                                        const gchar* path,
                                        const gchar* interface,
                                        GCancellable* cancellable,
                                        GAsyncReadyCallback callback,
                                        gpointer user_data);

GDBusProxy* daemon_dbus_system_proxy_new_finish(GAsyncResult* result,
                                                gboolean* is_cancelled);

gboolean daemon_dbus_is_running(GDBusProxy* proxy);

gboolean daemon_dbus_changes_any(GVariant* changed_properties,
                                 const gchar* const* invalidated_properties,
                                 const gchar* const* keys);

GVariant* daemon_dbus_cached_property(GDBusProxy* proxy,
                                            const gchar* property,
                                            const GVariantType* type);

void daemon_dbus_watch_start(DaemonDBusWatch* watch,
                                   GDBusProxy* proxy,
                                   GCallback properties_changed,
                                   GCallback owner_changed,
                                   gpointer user_data);

void daemon_dbus_watch_stop(DaemonDBusWatch* watch);

#endif
