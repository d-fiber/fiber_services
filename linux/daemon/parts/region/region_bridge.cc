#include "daemon/parts/region/region_bridge.h"

#include <gio/gio.h>

#include <cstring>

#include "daemon/core/file_text.h"

static const gchar kLocalTimePath[] = "/etc/localtime";
static const gchar kTimeZonePath[] = "/etc/timezone";
static const gchar kZoneInfoPath[] = "/usr/share/zoneinfo";

static const gchar kZoneInfoMarker[] = "zoneinfo/";

static const gchar* const kZoneInfoVariants[] = {"posix/", "right/"};

static const gchar kTimeZoneVariable[] = "TZ";

G_DECLARE_FINAL_TYPE(DaemonRegionBridge,
                     daemon_region_bridge,
                     DAEMON,
                     REGION_BRIDGE,
                     GObject)

struct _DaemonRegionBridge {
  GObject parent_instance;

  DaemonRegionRegionFlutterApi* flutter_api;

  gboolean is_listening;

  DaemonRegionRegionMessage* last_sent;

  GFileMonitor* local_time_monitor;
  gulong local_time_handler;

  GFileMonitor* time_zone_monitor;
  gulong time_zone_handler;
};

G_DEFINE_TYPE(DaemonRegionBridge,
              daemon_region_bridge,
              g_object_get_type())

gchar* daemon_time_zone_from_path(const gchar* path) {
  if (path == nullptr) {
    return nullptr;
  }
  const gchar* marker = g_strrstr(path, kZoneInfoMarker);
  if (marker == nullptr) {
    return nullptr;
  }
  const gchar* identifier = marker + strlen(kZoneInfoMarker);
  for (gsize index = 0; index < G_N_ELEMENTS(kZoneInfoVariants); index++) {
    if (g_str_has_prefix(identifier, kZoneInfoVariants[index])) {
      identifier += strlen(kZoneInfoVariants[index]);
      break;
    }
  }
  if (*identifier == '\0') {
    return nullptr;
  }
  return g_strdup(identifier);
}

static gchar* time_zone_from_variable() {
  const gchar* value = g_getenv(kTimeZoneVariable);
  if (value == nullptr) {
    return nullptr;
  }
  if (*value == ':') {
    value++;
  }
  if (*value == '\0') {
    return nullptr;
  }
  if (g_path_is_absolute(value)) {
    return daemon_time_zone_from_path(value);
  }
  if (strstr(value, "..") != nullptr) {
    return nullptr;
  }
  g_autofree gchar* path = g_build_filename(kZoneInfoPath, value, nullptr);
  if (!g_file_test(path, G_FILE_TEST_IS_REGULAR)) {
    return nullptr;
  }
  return g_strdup(value);
}

static gchar* time_zone_from_local_time() {
  g_autofree gchar* target = g_file_read_link(kLocalTimePath, nullptr);
  return daemon_time_zone_from_path(target);
}

static gchar* time_zone_read() {
  gchar* identifier = time_zone_from_variable();
  if (identifier != nullptr) {
    return identifier;
  }
  identifier = time_zone_from_local_time();
  if (identifier != nullptr) {
    return identifier;
  }
  return daemon_file_text(kTimeZonePath);
}

static DaemonRegionRegionMessage* region_message_read() {
  g_autofree gchar* time_zone = time_zone_read();
  return daemon_region_region_message_new(
      time_zone != nullptr ? time_zone : "");
}

static void changed_sent_cb(GObject* object,
                            GAsyncResult* result,
                            gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(DaemonRegionRegionFlutterApiChangedResponse) response =
      daemon_region_region_flutter_api_changed_finish(
          DAEMON_REGION_REGION_FLUTTER_API(object), result, &error);
  if (response == nullptr) {
    g_warning("daemon: failed to send a region change: %s",
              error != nullptr ? error->message : "no response");
    return;
  }
  if (daemon_region_region_flutter_api_changed_response_is_error(
          response)) {
    g_warning(
        "daemon: Dart refused a region change: %s",
        daemon_region_region_flutter_api_changed_response_get_error_message(
            response));
  }
}

static void region_bridge_report_change(DaemonRegionBridge* self) {
  if (!self->is_listening) {
    return;
  }
  g_autoptr(DaemonRegionRegionMessage) current = region_message_read();
  if (daemon_region_region_message_equals(current, self->last_sent)) {
    return;
  }
  g_clear_object(&self->last_sent);
  self->last_sent = DAEMON_REGION_REGION_MESSAGE(g_object_ref(current));
  daemon_region_region_flutter_api_changed(
      self->flutter_api, current, nullptr, changed_sent_cb, nullptr);
}

static void file_changed_cb(GFileMonitor* monitor,
                            GFile* file,
                            GFile* other_file,
                            GFileMonitorEvent event_type,
                            gpointer user_data) {
  region_bridge_report_change(DAEMON_REGION_BRIDGE(user_data));
}

static GFileMonitor* file_monitor_new(const gchar* path) {
  g_autoptr(GFile) file = g_file_new_for_path(path);
  g_autoptr(GError) error = nullptr;
  GFileMonitor* monitor =
      g_file_monitor_file(file, G_FILE_MONITOR_NONE, nullptr, &error);
  if (monitor == nullptr) {
    g_debug("daemon: cannot watch %s: %s", path, error->message);
  }
  return monitor;
}

static void file_monitor_start(DaemonRegionBridge* self,
                               const gchar* path,
                               GFileMonitor** monitor,
                               gulong* handler) {
  *monitor = file_monitor_new(path);
  if (*monitor == nullptr) {
    return;
  }
  *handler = g_signal_connect(*monitor, "changed",
                              G_CALLBACK(file_changed_cb), self);
}

static void file_monitor_stop(GFileMonitor** monitor, gulong* handler) {
  if (*monitor == nullptr) {
    *handler = 0;
    return;
  }
  g_clear_signal_handler(handler, *monitor);
  g_file_monitor_cancel(*monitor);
  g_clear_object(monitor);
}

static void region_bridge_start(DaemonRegionBridge* self) {
  file_monitor_start(self, kLocalTimePath, &self->local_time_monitor,
                     &self->local_time_handler);
  file_monitor_start(self, kTimeZonePath, &self->time_zone_monitor,
                     &self->time_zone_handler);
  self->is_listening = TRUE;
  self->last_sent = region_message_read();
}

static void region_bridge_stop(DaemonRegionBridge* self) {
  self->is_listening = FALSE;
  g_clear_object(&self->last_sent);
  file_monitor_stop(&self->local_time_monitor, &self->local_time_handler);
  file_monitor_stop(&self->time_zone_monitor, &self->time_zone_handler);
}

static void region_bridge_listen(DaemonRegionBridge* self,
                                 gboolean is_listening) {
  if (is_listening == self->is_listening) {
    return;
  }
  if (is_listening) {
    region_bridge_start(self);
  } else {
    region_bridge_stop(self);
  }
}

static DaemonRegionRegionHostApiReadResponse* host_read(
    gpointer user_data) {
  g_autoptr(DaemonRegionRegionMessage) value = region_message_read();
  return daemon_region_region_host_api_read_response_new(value);
}

static DaemonRegionRegionHostApiListenResponse* host_listen(
    gboolean is_listening,
    gpointer user_data) {
  DaemonRegionBridge* self = DAEMON_REGION_BRIDGE(user_data);
  region_bridge_listen(self, is_listening);
  return daemon_region_region_host_api_listen_response_new(
      self->is_listening ? self->last_sent : nullptr);
}

static const DaemonRegionRegionHostApiVTable kHostApiVTable = {
    host_read,
    host_listen,
};

static void daemon_region_bridge_dispose(GObject* object) {
  DaemonRegionBridge* self = DAEMON_REGION_BRIDGE(object);
  region_bridge_listen(self, FALSE);
  g_clear_object(&self->flutter_api);
  G_OBJECT_CLASS(daemon_region_bridge_parent_class)->dispose(object);
}

static void daemon_region_bridge_class_init(
    DaemonRegionBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_region_bridge_dispose;
}

static void daemon_region_bridge_init(DaemonRegionBridge* self) {}

static GObject* region_bridge_attach(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  DaemonRegionBridge* self = DAEMON_REGION_BRIDGE(
      g_object_new(daemon_region_bridge_get_type(), nullptr));
  self->flutter_api =
      daemon_region_region_flutter_api_new(messenger, nullptr);
  daemon_region_region_host_api_set_method_handlers(
      messenger, nullptr, &kHostApiVTable, g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void region_bridge_detach(GObject* bridge,
                                 FlBinaryMessenger* messenger) {
  region_bridge_listen(DAEMON_REGION_BRIDGE(bridge), FALSE);
  if (messenger != nullptr) {
    daemon_region_region_host_api_clear_method_handlers(messenger,
                                                              nullptr);
  }
}

static void region_bridge_reset(GObject* bridge) {
  region_bridge_listen(DAEMON_REGION_BRIDGE(bridge), FALSE);
}

const DaemonPart daemon_region_part = {
    region_bridge_attach,
    region_bridge_detach,
    region_bridge_reset,
};
