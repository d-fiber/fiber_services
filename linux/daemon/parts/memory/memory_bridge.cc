#include "daemon/parts/memory/memory_bridge.h"

#include <cstring>

#include "daemon/core/byte_rounding.h"

static const guint kMemoryPollIntervalSeconds = 30;
static const guint kPressurePollIntervalSeconds = 10;

static const gchar kMemInfoPath[] = "/proc/meminfo";
static const gchar kPressurePath[] = "/proc/pressure/memory";

static const gchar kPressureSomeLine[] = "some";
static const gchar kPressureFullLine[] = "full";
static const gchar kPressureAverageField[] = " avg10=";

static const gdouble kPressureWarningSomePercent = 10;
static const gdouble kPressureCriticalFullPercent = 5;

static const gchar kMemTotalKey[] = "MemTotal";
static const gchar kMemAvailableKey[] = "MemAvailable";
static const gchar kMemFreeKey[] = "MemFree";

static const gint64 kBytesPerKilobyte = 1024;

G_DECLARE_FINAL_TYPE(DaemonMemoryBridge,
                     daemon_memory_bridge,
                     DAEMON,
                     MEMORY_BRIDGE,
                     GObject)

struct _DaemonMemoryBridge {
  GObject parent_instance;

  DaemonMemoryMemoryFlutterApi* flutter_api;

  gboolean is_listening;

  DaemonMemoryMemoryMessage* last_sent;

  guint poll_timer;
};

G_DEFINE_TYPE(DaemonMemoryBridge,
              daemon_memory_bridge,
              g_object_get_type())

gboolean daemon_meminfo_kilobytes(const gchar* contents,
                                        const gchar* key,
                                        gint64* kilobytes) {
  if (contents == nullptr) {
    return FALSE;
  }
  gsize key_length = strlen(key);
  g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
  for (gchar** line = lines; *line != nullptr; line++) {
    if (strncmp(*line, key, key_length) != 0 || (*line)[key_length] != ':') {
      continue;
    }
    const gchar* value = *line + key_length + 1;
    while (*value == ' ' || *value == '\t') {
      value++;
    }
    gchar* end = nullptr;
    gint64 parsed = g_ascii_strtoll(value, &end, 10);
    if (end == value || parsed < 0 ||
        parsed > G_MAXINT64 / kBytesPerKilobyte) {
      return FALSE;
    }
    *kilobytes = parsed;
    return TRUE;
  }
  return FALSE;
}

static gboolean pressure_average(const gchar* contents,
                                 const gchar* line_kind,
                                 gdouble* average) {
  gsize kind_length = strlen(line_kind);
  g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
  for (gchar** line = lines; *line != nullptr; line++) {
    if (strncmp(*line, line_kind, kind_length) != 0 ||
        (*line)[kind_length] != ' ') {
      continue;
    }
    const gchar* field = strstr(*line, kPressureAverageField);
    if (field == nullptr) {
      return FALSE;
    }
    const gchar* value = field + strlen(kPressureAverageField);
    gchar* end = nullptr;
    gdouble parsed = g_ascii_strtod(value, &end);
    if (end == value) {
      return FALSE;
    }
    *average = parsed;
    return TRUE;
  }
  return FALSE;
}

gboolean daemon_memory_pressure_from_psi(
    const gchar* contents,
    DaemonMemoryMemoryPressureMessage* pressure) {
  if (contents == nullptr) {
    return FALSE;
  }
  gdouble some = 0;
  gdouble full = 0;
  gboolean has_some = pressure_average(contents, kPressureSomeLine, &some);
  gboolean has_full = pressure_average(contents, kPressureFullLine, &full);
  if (!has_some && !has_full) {
    return FALSE;
  }
  if (has_full && full > kPressureCriticalFullPercent) {
    *pressure = DAEMON_MEMORY_PRESSURE_MESSAGE_CRITICAL;
  } else if (has_some && some > kPressureWarningSomePercent) {
    *pressure = DAEMON_MEMORY_PRESSURE_MESSAGE_WARNING;
  } else {
    *pressure = DAEMON_MEMORY_PRESSURE_MESSAGE_NORMAL;
  }
  return TRUE;
}

DaemonMemoryMemoryMessage* daemon_memory_message_from_proc(
    const gchar* meminfo,
    const gchar* psi) {
  gint64 total = 0;
  gint64 available = 0;
  if (!daemon_meminfo_kilobytes(meminfo, kMemTotalKey, &total)) {
    return nullptr;
  }
  if (!daemon_meminfo_kilobytes(meminfo, kMemAvailableKey, &available) &&
      !daemon_meminfo_kilobytes(meminfo, kMemFreeKey, &available)) {
    return nullptr;
  }
  int64_t available_bytes =
      daemon_round_down_bytes(MIN(available, total) * kBytesPerKilobyte);
  DaemonMemoryMemoryPressureMessage pressure =
      DAEMON_MEMORY_PRESSURE_MESSAGE_NORMAL;
  gboolean has_pressure = daemon_memory_pressure_from_psi(psi, &pressure);
  return daemon_memory_memory_message_new(total * kBytesPerKilobyte,
                                          &available_bytes,
                                          has_pressure ? &pressure : nullptr);
}

static gchar* file_contents(const gchar* path) {
  gchar* contents = nullptr;
  if (!g_file_get_contents(path, &contents, nullptr, nullptr)) {
    return nullptr;
  }
  return contents;
}

static DaemonMemoryMemoryMessage* memory_message_read() {
  g_autofree gchar* meminfo = file_contents(kMemInfoPath);
  if (meminfo == nullptr) {
    return nullptr;
  }
  g_autofree gchar* psi = file_contents(kPressurePath);
  return daemon_memory_message_from_proc(meminfo, psi);
}

static void changed_sent_cb(GObject* object,
                            GAsyncResult* result,
                            gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(DaemonMemoryMemoryFlutterApiChangedResponse) response =
      daemon_memory_memory_flutter_api_changed_finish(
          DAEMON_MEMORY_MEMORY_FLUTTER_API(object), result, &error);
  if (response == nullptr) {
    g_warning("daemon: failed to send a memory change: %s",
              error != nullptr ? error->message : "no response");
    return;
  }
  if (daemon_memory_memory_flutter_api_changed_response_is_error(
          response)) {
    g_warning(
        "daemon: Dart refused a memory change: %s",
        daemon_memory_memory_flutter_api_changed_response_get_error_message(
            response));
  }
}

static void memory_bridge_report_change(DaemonMemoryBridge* self) {
  if (!self->is_listening) {
    return;
  }
  g_autoptr(DaemonMemoryMemoryMessage) current = memory_message_read();
  if (current == nullptr ||
      daemon_memory_memory_message_equals(current, self->last_sent)) {
    return;
  }
  g_clear_object(&self->last_sent);
  self->last_sent = DAEMON_MEMORY_MEMORY_MESSAGE(g_object_ref(current));
  daemon_memory_memory_flutter_api_changed(
      self->flutter_api, current, nullptr, changed_sent_cb, nullptr);
}

static gboolean memory_poll_cb(gpointer user_data) {
  memory_bridge_report_change(DAEMON_MEMORY_BRIDGE(user_data));
  return G_SOURCE_CONTINUE;
}

static void memory_bridge_start(DaemonMemoryBridge* self) {
  self->is_listening = TRUE;
  self->last_sent = memory_message_read();
  gboolean has_pressure =
      self->last_sent != nullptr &&
      daemon_memory_memory_message_get_pressure(self->last_sent) != nullptr;
  self->poll_timer = g_timeout_add_seconds(
      has_pressure ? kPressurePollIntervalSeconds : kMemoryPollIntervalSeconds,
      memory_poll_cb, self);
}

static void memory_bridge_stop(DaemonMemoryBridge* self) {
  self->is_listening = FALSE;
  g_clear_handle_id(&self->poll_timer, g_source_remove);
  g_clear_object(&self->last_sent);
}

static void memory_bridge_listen(DaemonMemoryBridge* self,
                                 gboolean is_listening) {
  if (is_listening == self->is_listening) {
    return;
  }
  if (is_listening) {
    memory_bridge_start(self);
  } else {
    memory_bridge_stop(self);
  }
}

static DaemonMemoryMemoryHostApiReadResponse* host_read(
    gpointer user_data) {
  g_autoptr(DaemonMemoryMemoryMessage) value = memory_message_read();
  return daemon_memory_memory_host_api_read_response_new(value);
}

static DaemonMemoryMemoryHostApiListenResponse* host_listen(
    gboolean is_listening,
    gpointer user_data) {
  DaemonMemoryBridge* self = DAEMON_MEMORY_BRIDGE(user_data);
  memory_bridge_listen(self, is_listening);
  return daemon_memory_memory_host_api_listen_response_new(
      self->is_listening ? self->last_sent : nullptr);
}

static const DaemonMemoryMemoryHostApiVTable kHostApiVTable = {
    host_read,
    host_listen,
};

static void daemon_memory_bridge_dispose(GObject* object) {
  DaemonMemoryBridge* self = DAEMON_MEMORY_BRIDGE(object);
  memory_bridge_listen(self, FALSE);
  g_clear_object(&self->flutter_api);
  G_OBJECT_CLASS(daemon_memory_bridge_parent_class)->dispose(object);
}

static void daemon_memory_bridge_class_init(
    DaemonMemoryBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_memory_bridge_dispose;
}

static void daemon_memory_bridge_init(DaemonMemoryBridge* self) {}

static GObject* memory_bridge_attach(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  DaemonMemoryBridge* self = DAEMON_MEMORY_BRIDGE(
      g_object_new(daemon_memory_bridge_get_type(), nullptr));
  self->flutter_api =
      daemon_memory_memory_flutter_api_new(messenger, nullptr);
  daemon_memory_memory_host_api_set_method_handlers(
      messenger, nullptr, &kHostApiVTable, g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void memory_bridge_detach(GObject* bridge,
                                 FlBinaryMessenger* messenger) {
  memory_bridge_listen(DAEMON_MEMORY_BRIDGE(bridge), FALSE);
  if (messenger != nullptr) {
    daemon_memory_memory_host_api_clear_method_handlers(messenger,
                                                              nullptr);
  }
}

static void memory_bridge_reset(GObject* bridge) {
  memory_bridge_listen(DAEMON_MEMORY_BRIDGE(bridge), FALSE);
}

const DaemonPart daemon_memory_part = {
    memory_bridge_attach,
    memory_bridge_detach,
    memory_bridge_reset,
};
