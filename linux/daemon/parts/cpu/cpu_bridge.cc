#include "daemon/parts/cpu/cpu_bridge.h"

#include <sys/utsname.h>
#include <unistd.h>

#include <cmath>
#include <cstring>

static const guint kCpuPollIntervalSeconds = 5;
static const guint kCpuFirstWindowMilliseconds = 1000;
static const gint64 kCpuShortestWindowMicroseconds = G_USEC_PER_SEC;

static const gchar kCpuInfoPath[] = "/proc/cpuinfo";
static const gchar kStatPath[] = "/proc/stat";

static const gchar* const kCpuModelKeys[] = {"model name", "Processor",
                                             "cpu model"};

static const gchar kStatCpuPrefix[] = "cpu ";

static const gsize kStatIdleField = 3;
static const gsize kStatIoWaitField = 4;
static const gsize kStatCountedFields = 8;

static const double kLoadPrecision = 100;

G_DECLARE_FINAL_TYPE(DaemonCpuBridge,
                     daemon_cpu_bridge,
                     DAEMON,
                     CPU_BRIDGE,
                     GObject)

struct _DaemonCpuBridge {
  GObject parent_instance;

  DaemonCpuCpuFlutterApi* flutter_api;

  gboolean is_listening;

  DaemonCpuCpuMessage* last_sent;

  DaemonCpuWindow read_window;

  DaemonCpuWindow poll_window;

  gboolean has_hardware;

  int64_t cores;

  gchar* model;

  DaemonCpuCpuArchitectureMessage architecture;

  guint poll_timer;
};

G_DEFINE_TYPE(DaemonCpuBridge, daemon_cpu_bridge, g_object_get_type())

DaemonCpuCpuArchitectureMessage daemon_cpu_architecture_from_machine(
    const gchar* machine) {
  if (machine == nullptr) {
    return DAEMON_CPU_ARCHITECTURE_MESSAGE_OTHER;
  }
  if (strcmp(machine, "x86_64") == 0 || strcmp(machine, "amd64") == 0) {
    return DAEMON_CPU_ARCHITECTURE_MESSAGE_X64;
  }
  if (strcmp(machine, "aarch64") == 0 || strcmp(machine, "arm64") == 0 ||
      strcmp(machine, "aarch64_be") == 0 || strcmp(machine, "armv8b") == 0 ||
      strcmp(machine, "armv8l") == 0) {
    return DAEMON_CPU_ARCHITECTURE_MESSAGE_ARM64;
  }
  if (strcmp(machine, "i386") == 0 || strcmp(machine, "i486") == 0 ||
      strcmp(machine, "i586") == 0 || strcmp(machine, "i686") == 0 ||
      strcmp(machine, "x86") == 0) {
    return DAEMON_CPU_ARCHITECTURE_MESSAGE_X86;
  }
  if (g_str_has_prefix(machine, "arm")) {
    return DAEMON_CPU_ARCHITECTURE_MESSAGE_ARM;
  }
  return DAEMON_CPU_ARCHITECTURE_MESSAGE_OTHER;
}

static DaemonCpuCpuArchitectureMessage app_architecture() {
#if defined(__x86_64__)
  return DAEMON_CPU_ARCHITECTURE_MESSAGE_X64;
#elif defined(__i386__)
  return DAEMON_CPU_ARCHITECTURE_MESSAGE_X86;
#elif defined(__aarch64__)
  return DAEMON_CPU_ARCHITECTURE_MESSAGE_ARM64;
#elif defined(__arm__)
  return DAEMON_CPU_ARCHITECTURE_MESSAGE_ARM;
#else
  return DAEMON_CPU_ARCHITECTURE_MESSAGE_OTHER;
#endif
}

static gchar* cpuinfo_value(const gchar* contents, const gchar* key) {
  if (contents == nullptr) {
    return nullptr;
  }
  gsize key_length = strlen(key);
  g_auto(GStrv) lines = g_strsplit(contents, "\n", -1);
  for (gchar** line = lines; *line != nullptr; line++) {
    if (strncmp(*line, key, key_length) != 0) {
      continue;
    }
    const gchar* rest = *line + key_length;
    while (*rest == ' ' || *rest == '\t') {
      rest++;
    }
    if (*rest != ':') {
      continue;
    }
    gchar* value = g_strdup(rest + 1);
    g_strstrip(value);
    if (value[0] == '\0') {
      g_free(value);
      continue;
    }
    return value;
  }
  return nullptr;
}

gchar* daemon_cpu_model_from_cpuinfo(const gchar* contents) {
  for (gsize index = 0; index < G_N_ELEMENTS(kCpuModelKeys); index++) {
    gchar* model = cpuinfo_value(contents, kCpuModelKeys[index]);
    if (model != nullptr) {
      return model;
    }
  }
  return g_strdup("");
}

gboolean daemon_cpu_times_from_stat(const gchar* contents,
                                          DaemonCpuTimes* times) {
  if (contents == nullptr || !g_str_has_prefix(contents, kStatCpuPrefix)) {
    return FALSE;
  }
  const gchar* at = contents + strlen(kStatCpuPrefix);
  guint64 total = 0;
  guint64 idle = 0;
  for (gsize field = 0; field < kStatCountedFields; field++) {
    while (*at == ' ') {
      at++;
    }
    gchar* end = nullptr;
    guint64 value = g_ascii_strtoull(at, &end, 10);
    if (end == at) {
      if (field <= kStatIoWaitField) {
        return FALSE;
      }
      break;
    }
    at = end;
    total += value;
    if (field == kStatIdleField || field == kStatIoWaitField) {
      idle += value;
    }
  }
  times->busy = total - idle;
  times->total = total;
  return TRUE;
}

gboolean daemon_cpu_load_between(const DaemonCpuTimes* previous,
                                 const DaemonCpuTimes* current,
                                 double* load) {
  if (previous == nullptr || current->total <= previous->total ||
      current->busy < previous->busy) {
    return FALSE;
  }
  double ratio = static_cast<double>(current->busy - previous->busy) /
                 static_cast<double>(current->total - previous->total);
  ratio = CLAMP(ratio, 0.0, 1.0);
  *load = std::round(ratio * kLoadPrecision) / kLoadPrecision;
  return TRUE;
}

void daemon_cpu_window_advance(DaemonCpuWindow* window,
                               const DaemonCpuTimes* current,
                               gint64 now) {
  if (current == nullptr) {
    window->has_load = FALSE;
    return;
  }
  if (window->has_times &&
      now - window->sampled_at < kCpuShortestWindowMicroseconds) {
    return;
  }
  double load = 0;
  window->has_load =
      window->has_times &&
      daemon_cpu_load_between(&window->times, current, &load);
  window->load = window->has_load ? load : 0;
  window->times = *current;
  window->sampled_at = now;
  window->has_times = TRUE;
}

static void cpu_bridge_read_hardware(DaemonCpuBridge* self) {
  if (self->has_hardware) {
    return;
  }
  long cores = sysconf(_SC_NPROCESSORS_ONLN);
  self->cores = cores > 0 ? cores : 1;
  g_autofree gchar* cpuinfo = nullptr;
  if (!g_file_get_contents(kCpuInfoPath, &cpuinfo, nullptr, nullptr)) {
    cpuinfo = nullptr;
  }
  self->model = daemon_cpu_model_from_cpuinfo(cpuinfo);
  struct utsname system_name;
  self->architecture =
      uname(&system_name) == 0
          ? daemon_cpu_architecture_from_machine(system_name.machine)
          : app_architecture();
  self->has_hardware = TRUE;
}

static void cpu_window_sample(DaemonCpuWindow* window) {
  g_autofree gchar* stat = nullptr;
  DaemonCpuTimes current = {0, 0};
  gboolean has_current =
      g_file_get_contents(kStatPath, &stat, nullptr, nullptr) &&
      daemon_cpu_times_from_stat(stat, &current);
  daemon_cpu_window_advance(window, has_current ? &current : nullptr,
                            g_get_monotonic_time());
}

static DaemonCpuCpuMessage* cpu_bridge_read_now(DaemonCpuBridge* self,
                                                DaemonCpuWindow* window) {
  cpu_bridge_read_hardware(self);
  cpu_window_sample(window);
  double load = window->load;
  return daemon_cpu_cpu_message_new(self->cores, self->model,
                                    self->architecture,
                                    window->has_load ? &load : nullptr);
}

static void changed_sent_cb(GObject* object,
                            GAsyncResult* result,
                            gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(DaemonCpuCpuFlutterApiChangedResponse) response =
      daemon_cpu_cpu_flutter_api_changed_finish(
          DAEMON_CPU_CPU_FLUTTER_API(object), result, &error);
  if (response == nullptr) {
    g_warning("daemon: failed to send a cpu change: %s",
              error != nullptr ? error->message : "no response");
    return;
  }
  if (daemon_cpu_cpu_flutter_api_changed_response_is_error(response)) {
    g_warning(
        "daemon: Dart refused a cpu change: %s",
        daemon_cpu_cpu_flutter_api_changed_response_get_error_message(
            response));
  }
}

static void cpu_bridge_report_change(DaemonCpuBridge* self) {
  if (!self->is_listening) {
    return;
  }
  g_autoptr(DaemonCpuCpuMessage) current =
      cpu_bridge_read_now(self, &self->poll_window);
  if (daemon_cpu_cpu_message_equals(current, self->last_sent)) {
    return;
  }
  g_clear_object(&self->last_sent);
  self->last_sent = DAEMON_CPU_CPU_MESSAGE(g_object_ref(current));
  daemon_cpu_cpu_flutter_api_changed(self->flutter_api, current, nullptr,
                                           changed_sent_cb, nullptr);
}

static gboolean cpu_poll_cb(gpointer user_data) {
  cpu_bridge_report_change(DAEMON_CPU_BRIDGE(user_data));
  return G_SOURCE_CONTINUE;
}

static gboolean cpu_first_poll_cb(gpointer user_data) {
  DaemonCpuBridge* self = DAEMON_CPU_BRIDGE(user_data);
  self->poll_timer =
      g_timeout_add_seconds(kCpuPollIntervalSeconds, cpu_poll_cb, self);
  cpu_bridge_report_change(self);
  return G_SOURCE_REMOVE;
}

static void cpu_bridge_start(DaemonCpuBridge* self) {
  self->is_listening = TRUE;
  self->poll_window = DaemonCpuWindow{};
  self->last_sent = cpu_bridge_read_now(self, &self->poll_window);
  self->poll_timer =
      g_timeout_add(kCpuFirstWindowMilliseconds, cpu_first_poll_cb, self);
}

static void cpu_bridge_stop(DaemonCpuBridge* self) {
  self->is_listening = FALSE;
  g_clear_handle_id(&self->poll_timer, g_source_remove);
  g_clear_object(&self->last_sent);
}

static void cpu_bridge_listen(DaemonCpuBridge* self,
                              gboolean is_listening) {
  if (is_listening == self->is_listening) {
    return;
  }
  if (is_listening) {
    cpu_bridge_start(self);
  } else {
    cpu_bridge_stop(self);
  }
}

static DaemonCpuCpuHostApiReadResponse* host_read(gpointer user_data) {
  DaemonCpuBridge* self = DAEMON_CPU_BRIDGE(user_data);
  if (self->is_listening && self->last_sent != nullptr) {
    return daemon_cpu_cpu_host_api_read_response_new(self->last_sent);
  }
  g_autoptr(DaemonCpuCpuMessage) value =
      cpu_bridge_read_now(self, &self->read_window);
  return daemon_cpu_cpu_host_api_read_response_new(value);
}

static DaemonCpuCpuHostApiListenResponse* host_listen(
    gboolean is_listening,
    gpointer user_data) {
  DaemonCpuBridge* self = DAEMON_CPU_BRIDGE(user_data);
  cpu_bridge_listen(self, is_listening);
  return daemon_cpu_cpu_host_api_listen_response_new(
      self->is_listening ? self->last_sent : nullptr);
}

static const DaemonCpuCpuHostApiVTable kHostApiVTable = {
    host_read,
    host_listen,
};

static void daemon_cpu_bridge_dispose(GObject* object) {
  DaemonCpuBridge* self = DAEMON_CPU_BRIDGE(object);
  cpu_bridge_listen(self, FALSE);
  g_clear_object(&self->flutter_api);
  g_clear_pointer(&self->model, g_free);
  G_OBJECT_CLASS(daemon_cpu_bridge_parent_class)->dispose(object);
}

static void daemon_cpu_bridge_class_init(
    DaemonCpuBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_cpu_bridge_dispose;
}

static void daemon_cpu_bridge_init(DaemonCpuBridge* self) {}

static GObject* cpu_bridge_attach(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  DaemonCpuBridge* self = DAEMON_CPU_BRIDGE(
      g_object_new(daemon_cpu_bridge_get_type(), nullptr));
  self->flutter_api = daemon_cpu_cpu_flutter_api_new(messenger, nullptr);
  daemon_cpu_cpu_host_api_set_method_handlers(
      messenger, nullptr, &kHostApiVTable, g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void cpu_bridge_detach(GObject* bridge, FlBinaryMessenger* messenger) {
  cpu_bridge_listen(DAEMON_CPU_BRIDGE(bridge), FALSE);
  if (messenger != nullptr) {
    daemon_cpu_cpu_host_api_clear_method_handlers(messenger, nullptr);
  }
}

static void cpu_bridge_reset(GObject* bridge) {
  DaemonCpuBridge* self = DAEMON_CPU_BRIDGE(bridge);
  cpu_bridge_listen(self, FALSE);
  self->read_window = DaemonCpuWindow{};
  self->poll_window = DaemonCpuWindow{};
}

const DaemonPart daemon_cpu_part = {
    cpu_bridge_attach,
    cpu_bridge_detach,
    cpu_bridge_reset,
};
