#include "daemon/parts/network/network_bridge.h"

#include <gio/gio.h>
#include <gtk/gtk.h>

#include "daemon/core/dbus_service.h"
#include "daemon/parts/network/internet_probe.h"
#include "daemon/parts/network/network_reachability.h"
#include "daemon/parts/network/probe_rules.h"

static const gchar kNetworkManagerName[] = "org.freedesktop.NetworkManager";
static const gchar kNetworkManagerPath[] = "/org/freedesktop/NetworkManager";

static const gchar kConnectivityProperty[] = "Connectivity";
static const gchar kCheckAvailableProperty[] = "ConnectivityCheckAvailable";
static const gchar kCheckEnabledProperty[] = "ConnectivityCheckEnabled";
static const gchar kPrimaryConnectionTypeProperty[] = "PrimaryConnectionType";

static const gchar* const kNetworkManagerProperties[] = {
    kConnectivityProperty,
    kCheckAvailableProperty,
    kCheckEnabledProperty,
    kPrimaryConnectionTypeProperty,
    nullptr,
};

static const gchar kCheckConnectivityMethod[] = "CheckConnectivity";
static const gint kCheckConnectivityTimeoutMilliseconds = 8000;

static const guint kProbeDebounceMilliseconds = 1000;
static const gint64 kForegroundProbeAfterMicroseconds = 30 * G_USEC_PER_SEC;

G_DECLARE_FINAL_TYPE(DaemonNetworkBridge,
                     daemon_network_bridge,
                     DAEMON,
                     NETWORK_BRIDGE,
                     GObject)

struct _DaemonNetworkBridge {
  GObject parent_instance;

  DaemonNetworkNetworkFlutterApi* flutter_api;

  FlView* view;

  GtkWindow* window;

  gulong window_active_handler;

  gint64 inactive_since;

  gboolean is_listening;

  DaemonNetworkNetworkMessage* last_sent;

  GNetworkMonitor* network_monitor;

  gulong network_changed_handler;
  gulong connectivity_handler;
  gulong metered_handler;

  GCancellable* network_manager_pending;

  DaemonDBusWatch network_manager;

  gboolean is_check_available;
  gboolean is_check_enabled;
  guint32 network_manager_connectivity;
  gchar* primary_connection_type;

  gboolean path_available;
  int64_t path_transports;

  gchar* probe_url;

  DaemonProbeVerdict probe_verdict;
  gboolean is_confirmed;
  gint64 last_probe_time;
  guint backoff_attempt;
  gboolean is_probe_due_on_focus;

  guint debounce_source;
  guint backoff_source;

  GCancellable* probe;
  GCancellable* check;

  GPtrArray* revalidations;
};

G_DEFINE_TYPE(DaemonNetworkBridge,
              daemon_network_bridge,
              g_object_get_type())

static gboolean network_bridge_is_trusted(DaemonNetworkBridge* self) {
  return daemon_network_manager_is_trusted(self->is_check_available,
                                           self->is_check_enabled,
                                           self->network_manager_connectivity);
}

static int64_t network_bridge_transports(DaemonNetworkBridge* self) {
  return daemon_network_transports_from_connection_type(
      self->primary_connection_type);
}

static DaemonNetworkNetworkMessage* network_message_new(
    DaemonNetworkBridge* self) {
  GNetworkMonitor* monitor = g_network_monitor_get_default();
  DaemonNetworkEvidence evidence;
  evidence.is_available = g_network_monitor_get_network_available(monitor);
  evidence.system_connectivity = g_network_monitor_get_connectivity(monitor);
  evidence.is_checked_by_network_manager = network_bridge_is_trusted(self);
  evidence.network_manager_connectivity = self->network_manager_connectivity;
  evidence.probe_verdict = self->probe_verdict;
  evidence.is_confirmed = self->is_confirmed;
  DaemonNetworkNetworkReachabilityMessage reachability =
      daemon_network_reachability(&evidence);
  int64_t transports =
      reachability == DAEMON_NETWORK_REACHABILITY_MESSAGE_OFFLINE
          ? 0
          : network_bridge_transports(self);
  gboolean is_metered = evidence.is_available &&
                        g_network_monitor_get_network_metered(monitor);
  return daemon_network_network_message_new(nullptr, reachability, transports,
                                            is_metered, FALSE, nullptr);
}

static void changed_sent_cb(GObject* object,
                            GAsyncResult* result,
                            gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(DaemonNetworkNetworkFlutterApiChangedResponse) response =
      daemon_network_network_flutter_api_changed_finish(
          DAEMON_NETWORK_NETWORK_FLUTTER_API(object), result, &error);
  if (response == nullptr) {
    g_warning("daemon: failed to send a network change: %s",
              error != nullptr ? error->message : "no response");
    return;
  }
  if (daemon_network_network_flutter_api_changed_response_is_error(
          response)) {
    g_warning(
        "daemon: Dart refused a network change: %s",
        daemon_network_network_flutter_api_changed_response_get_error_message(
            response));
  }
}

static void network_bridge_report_change(DaemonNetworkBridge* self) {
  if (!self->is_listening) {
    return;
  }
  g_autoptr(DaemonNetworkNetworkMessage) current = network_message_new(self);
  if (daemon_network_network_message_equals(current, self->last_sent)) {
    return;
  }
  g_clear_object(&self->last_sent);
  self->last_sent = DAEMON_NETWORK_NETWORK_MESSAGE(g_object_ref(current));
  daemon_network_network_flutter_api_changed(
      self->flutter_api, current, nullptr, changed_sent_cb, nullptr);
}

static void network_bridge_answer_revalidations(DaemonNetworkBridge* self) {
  if (self->revalidations->len == 0) {
    return;
  }
  g_autoptr(DaemonNetworkNetworkMessage) value = network_message_new(self);
  g_autoptr(GPtrArray) handles = self->revalidations;
  self->revalidations = g_ptr_array_new_with_free_func(g_object_unref);
  for (guint index = 0; index < handles->len; index++) {
    daemon_network_network_host_api_respond_revalidate(
        DAEMON_NETWORK_NETWORK_HOST_API_RESPONSE_HANDLE(
            g_ptr_array_index(handles, index)),
        value);
  }
}

static gboolean network_bridge_is_foreground(DaemonNetworkBridge* self) {
  return self->window == nullptr || gtk_window_is_active(self->window);
}

static gboolean network_bridge_is_probe_needed(DaemonNetworkBridge* self) {
  return self->is_listening && !network_bridge_is_trusted(self) &&
         g_network_monitor_get_network_available(
             g_network_monitor_get_default());
}

static void network_bridge_probe_timers_stop(DaemonNetworkBridge* self) {
  g_clear_handle_id(&self->debounce_source, g_source_remove);
  g_clear_handle_id(&self->backoff_source, g_source_remove);
}

static void network_bridge_probe_cancel(DaemonNetworkBridge* self) {
  if (self->probe == nullptr) {
    return;
  }
  g_cancellable_cancel(self->probe);
  g_clear_object(&self->probe);
}

static void network_bridge_check_cancel(DaemonNetworkBridge* self) {
  if (self->check == nullptr) {
    return;
  }
  g_cancellable_cancel(self->check);
  g_clear_object(&self->check);
}

static void network_bridge_probe_state_forget(DaemonNetworkBridge* self) {
  self->probe_verdict = DAEMON_PROBE_VERDICT_NONE;
  self->is_confirmed = FALSE;
  self->last_probe_time = 0;
  self->backoff_attempt = 0;
  self->is_probe_due_on_focus = FALSE;
}

static void network_bridge_probe_start(DaemonNetworkBridge* self);

static gboolean backoff_cb(gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  self->backoff_source = 0;
  if (!network_bridge_is_probe_needed(self) || self->probe != nullptr) {
    return G_SOURCE_REMOVE;
  }
  if (!network_bridge_is_foreground(self)) {
    self->is_probe_due_on_focus = TRUE;
    return G_SOURCE_REMOVE;
  }
  network_bridge_probe_start(self);
  return G_SOURCE_REMOVE;
}

static void network_bridge_backoff_schedule(DaemonNetworkBridge* self) {
  g_clear_handle_id(&self->backoff_source, g_source_remove);
  if (!network_bridge_is_probe_needed(self)) {
    return;
  }
  guint delay = daemon_probe_backoff_seconds(self->backoff_attempt);
  self->backoff_attempt++;
  self->backoff_source = g_timeout_add_seconds(delay, backoff_cb, self);
}

static void probe_done_cb(DaemonProbeVerdict verdict, gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  g_clear_object(&self->probe);
  self->last_probe_time = g_get_monotonic_time();
  self->probe_verdict = verdict;
  self->is_confirmed = FALSE;
  if (verdict == DAEMON_PROBE_VERDICT_CAPTIVE ||
      verdict == DAEMON_PROBE_VERDICT_FAILED) {
    network_bridge_backoff_schedule(self);
  } else {
    self->backoff_attempt = 0;
    g_clear_handle_id(&self->backoff_source, g_source_remove);
  }
  network_bridge_report_change(self);
  network_bridge_answer_revalidations(self);
}

static void network_bridge_probe_start(DaemonNetworkBridge* self) {
  network_bridge_probe_timers_stop(self);
  network_bridge_probe_cancel(self);
  g_autoptr(DaemonProbeTarget) target = daemon_probe_target_new(
      self->probe_url, g_get_monotonic_time() / 1000);
  if (target == nullptr) {
    target = daemon_probe_target_new(nullptr, 0);
  }
  self->probe = daemon_internet_probe_start(target, probe_done_cb, self);
}

static gboolean debounce_cb(gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  self->debounce_source = 0;
  if (network_bridge_is_probe_needed(self) && self->probe == nullptr) {
    network_bridge_probe_start(self);
  }
  return G_SOURCE_REMOVE;
}

static void network_bridge_probe_schedule(DaemonNetworkBridge* self) {
  if (!network_bridge_is_probe_needed(self)) {
    return;
  }
  g_clear_handle_id(&self->debounce_source, g_source_remove);
  self->debounce_source =
      g_timeout_add(kProbeDebounceMilliseconds, debounce_cb, self);
}

static void network_bridge_observe_path(DaemonNetworkBridge* self) {
  gboolean is_available =
      g_network_monitor_get_network_available(g_network_monitor_get_default());
  int64_t transports = network_bridge_transports(self);
  gboolean is_new_path = is_available != self->path_available ||
                         transports != self->path_transports;
  self->path_available = is_available;
  self->path_transports = transports;
  if (is_new_path) {
    if (self->revalidations->len == 0) {
      network_bridge_probe_cancel(self);
    }
    network_bridge_probe_state_forget(self);
  }
  if (!network_bridge_is_probe_needed(self)) {
    network_bridge_probe_timers_stop(self);
    return;
  }
  if (is_new_path) {
    g_clear_handle_id(&self->backoff_source, g_source_remove);
    network_bridge_probe_schedule(self);
    return;
  }
  if (self->probe_verdict == DAEMON_PROBE_VERDICT_CAPTIVE ||
      self->probe_verdict == DAEMON_PROBE_VERDICT_FAILED) {
    self->backoff_attempt = 0;
    g_clear_handle_id(&self->backoff_source, g_source_remove);
    network_bridge_probe_schedule(self);
  }
}

static gboolean cached_boolean(GDBusProxy* proxy, const gchar* property) {
  g_autoptr(GVariant) value =
      daemon_dbus_cached_property(proxy, property, G_VARIANT_TYPE_BOOLEAN);
  return value != nullptr && g_variant_get_boolean(value);
}

static void network_bridge_network_manager_read(DaemonNetworkBridge* self) {
  GDBusProxy* proxy = self->network_manager.proxy;
  self->is_check_available = FALSE;
  self->is_check_enabled = FALSE;
  self->network_manager_connectivity =
      DAEMON_NETWORK_MANAGER_CONNECTIVITY_UNKNOWN;
  g_clear_pointer(&self->primary_connection_type, g_free);
  if (!daemon_dbus_is_running(proxy)) {
    return;
  }
  self->is_check_available = cached_boolean(proxy, kCheckAvailableProperty);
  self->is_check_enabled = cached_boolean(proxy, kCheckEnabledProperty);
  g_autoptr(GVariant) connectivity = daemon_dbus_cached_property(
      proxy, kConnectivityProperty, G_VARIANT_TYPE_UINT32);
  if (connectivity != nullptr) {
    self->network_manager_connectivity = g_variant_get_uint32(connectivity);
  }
  g_autoptr(GVariant) connection_type = daemon_dbus_cached_property(
      proxy, kPrimaryConnectionTypeProperty, G_VARIANT_TYPE_STRING);
  if (connection_type != nullptr) {
    self->primary_connection_type =
        g_strdup(g_variant_get_string(connection_type, nullptr));
  }
}

static void network_bridge_network_manager_changed(DaemonNetworkBridge* self) {
  gboolean was_trusted = network_bridge_is_trusted(self);
  guint32 previous_connectivity = self->network_manager_connectivity;
  network_bridge_network_manager_read(self);
  if (self->network_manager_connectivity != previous_connectivity) {
    self->is_confirmed = FALSE;
  }
  gboolean is_trusted = network_bridge_is_trusted(self);
  if (is_trusted && self->revalidations->len == 0) {
    network_bridge_probe_cancel(self);
  }
  network_bridge_observe_path(self);
  if (was_trusted && !is_trusted) {
    network_bridge_probe_schedule(self);
  }
  network_bridge_report_change(self);
}

static void check_done_cb(GObject* object,
                          GAsyncResult* result,
                          gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  g_autoptr(GError) error = nullptr;
  g_autoptr(GVariant) reply =
      g_dbus_proxy_call_finish(G_DBUS_PROXY(object), result, &error);
  if (reply == nullptr &&
      g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) {
    g_object_unref(self);
    return;
  }
  g_clear_object(&self->check);
  if (reply != nullptr && g_variant_is_of_type(reply, G_VARIANT_TYPE("(u)"))) {
    guint32 connectivity = DAEMON_NETWORK_MANAGER_CONNECTIVITY_UNKNOWN;
    g_variant_get(reply, "(u)", &connectivity);
    if (connectivity != self->network_manager_connectivity) {
      self->is_confirmed = FALSE;
    }
    self->network_manager_connectivity = connectivity;
    network_bridge_report_change(self);
    network_bridge_answer_revalidations(self);
  } else if (g_error_matches(error, G_IO_ERROR, G_IO_ERROR_TIMED_OUT) ||
             !g_network_monitor_get_network_available(
                 g_network_monitor_get_default())) {
    network_bridge_answer_revalidations(self);
  } else {
    network_bridge_probe_start(self);
  }
  g_object_unref(self);
}

static void network_bridge_check_start(DaemonNetworkBridge* self) {
  self->check = g_cancellable_new();
  g_dbus_proxy_call(self->network_manager.proxy, kCheckConnectivityMethod,
                    nullptr, G_DBUS_CALL_FLAGS_NONE,
                    kCheckConnectivityTimeoutMilliseconds, self->check,
                    check_done_cb, g_object_ref(self));
}

static void network_changed_cb(GNetworkMonitor* monitor,
                               gboolean is_available,
                               gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  network_bridge_observe_path(self);
  network_bridge_report_change(self);
}

static void monitor_notify_cb(GObject* object,
                              GParamSpec* pspec,
                              gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  network_bridge_observe_path(self);
  network_bridge_report_change(self);
}

static void network_manager_properties_changed_cb(
    GDBusProxy* proxy,
    GVariant* changed_properties,
    GStrv invalidated_properties,
    gpointer user_data) {
  if (!daemon_dbus_changes_any(changed_properties, invalidated_properties,
                               kNetworkManagerProperties)) {
    return;
  }
  network_bridge_network_manager_changed(DAEMON_NETWORK_BRIDGE(user_data));
}

static void network_manager_owner_cb(GObject* object,
                                     GParamSpec* pspec,
                                     gpointer user_data) {
  network_bridge_network_manager_changed(DAEMON_NETWORK_BRIDGE(user_data));
}

static void network_manager_ready_cb(GObject* object,
                                     GAsyncResult* result,
                                     gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  gboolean is_cancelled = FALSE;
  GDBusProxy* proxy = daemon_dbus_system_proxy_new_finish(result, &is_cancelled);
  if (is_cancelled || !self->is_listening) {
    g_clear_object(&proxy);
    g_object_unref(self);
    return;
  }
  g_clear_object(&self->network_manager_pending);
  if (proxy != nullptr) {
    daemon_dbus_watch_start(
        &self->network_manager, proxy,
        G_CALLBACK(network_manager_properties_changed_cb),
        G_CALLBACK(network_manager_owner_cb), self);
    network_bridge_network_manager_changed(self);
  }
  g_object_unref(self);
}

static void window_active_cb(GObject* object,
                             GParamSpec* pspec,
                             gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  gint64 now = g_get_monotonic_time();
  if (!gtk_window_is_active(GTK_WINDOW(object))) {
    if (self->inactive_since == 0) {
      self->inactive_since = now;
    }
    return;
  }
  gboolean was_away_long =
      self->inactive_since != 0 &&
      now - self->inactive_since >= kForegroundProbeAfterMicroseconds;
  gboolean is_probe_stale =
      now - self->last_probe_time >= kForegroundProbeAfterMicroseconds;
  gboolean is_due = self->is_probe_due_on_focus ||
                    (was_away_long && is_probe_stale);
  self->inactive_since = 0;
  self->is_probe_due_on_focus = FALSE;
  if (is_due) {
    network_bridge_probe_schedule(self);
  }
}

static GtkWindow* host_window(DaemonNetworkBridge* self) {
  if (self->view == nullptr) {
    return nullptr;
  }
  GtkWidget* toplevel = gtk_widget_get_toplevel(GTK_WIDGET(self->view));
  if (toplevel == nullptr || !gtk_widget_is_toplevel(toplevel) ||
      !GTK_IS_WINDOW(toplevel)) {
    return nullptr;
  }
  return GTK_WINDOW(toplevel);
}

static void network_bridge_window_watch_start(DaemonNetworkBridge* self) {
  GtkWindow* window = host_window(self);
  if (window == nullptr) {
    return;
  }
  self->window = window;
  g_object_add_weak_pointer(G_OBJECT(window),
                            reinterpret_cast<gpointer*>(&self->window));
  self->window_active_handler = g_signal_connect(
      window, "notify::is-active", G_CALLBACK(window_active_cb), self);
  self->inactive_since =
      gtk_window_is_active(window) ? 0 : g_get_monotonic_time();
}

static void network_bridge_window_watch_stop(DaemonNetworkBridge* self) {
  self->inactive_since = 0;
  if (self->window == nullptr) {
    self->window_active_handler = 0;
    return;
  }
  g_clear_signal_handler(&self->window_active_handler, self->window);
  g_object_remove_weak_pointer(G_OBJECT(self->window),
                               reinterpret_cast<gpointer*>(&self->window));
  self->window = nullptr;
}

static void network_bridge_network_manager_forget(DaemonNetworkBridge* self) {
  if (self->network_manager_pending != nullptr) {
    g_cancellable_cancel(self->network_manager_pending);
    g_clear_object(&self->network_manager_pending);
  }
  network_bridge_check_cancel(self);
  daemon_dbus_watch_stop(&self->network_manager);
  self->is_check_available = FALSE;
  self->is_check_enabled = FALSE;
  self->network_manager_connectivity =
      DAEMON_NETWORK_MANAGER_CONNECTIVITY_UNKNOWN;
  g_clear_pointer(&self->primary_connection_type, g_free);
}

static void network_bridge_start(DaemonNetworkBridge* self) {
  self->is_listening = TRUE;
  network_bridge_probe_state_forget(self);
  self->network_monitor =
      G_NETWORK_MONITOR(g_object_ref(g_network_monitor_get_default()));
  self->network_changed_handler =
      g_signal_connect(self->network_monitor, "network-changed",
                       G_CALLBACK(network_changed_cb), self);
  self->connectivity_handler =
      g_signal_connect(self->network_monitor, "notify::connectivity",
                       G_CALLBACK(monitor_notify_cb), self);
  self->metered_handler =
      g_signal_connect(self->network_monitor, "notify::network-metered",
                       G_CALLBACK(monitor_notify_cb), self);
  self->network_manager_pending = g_cancellable_new();
  daemon_dbus_system_proxy_new_async(
      kNetworkManagerName, kNetworkManagerPath, kNetworkManagerName,
      self->network_manager_pending, network_manager_ready_cb,
      g_object_ref(self));
  network_bridge_window_watch_start(self);
  self->path_available =
      g_network_monitor_get_network_available(self->network_monitor);
  self->path_transports = network_bridge_transports(self);
  network_bridge_probe_schedule(self);
  self->last_sent = network_message_new(self);
}

static void network_bridge_quiet(DaemonNetworkBridge* self) {
  network_bridge_probe_timers_stop(self);
  network_bridge_probe_cancel(self);
  network_bridge_network_manager_forget(self);
  network_bridge_probe_state_forget(self);
  network_bridge_answer_revalidations(self);
}

static void network_bridge_stop(DaemonNetworkBridge* self) {
  self->is_listening = FALSE;
  network_bridge_window_watch_stop(self);
  g_clear_object(&self->last_sent);
  if (self->network_monitor != nullptr) {
    g_clear_signal_handler(&self->network_changed_handler,
                           self->network_monitor);
    g_clear_signal_handler(&self->connectivity_handler,
                           self->network_monitor);
    g_clear_signal_handler(&self->metered_handler, self->network_monitor);
    g_clear_object(&self->network_monitor);
  }
  network_bridge_quiet(self);
}

static void network_bridge_listen(DaemonNetworkBridge* self,
                                  gboolean is_listening) {
  if (is_listening == self->is_listening) {
    return;
  }
  if (is_listening) {
    network_bridge_start(self);
  } else {
    network_bridge_stop(self);
  }
}

static void network_bridge_reset_now(DaemonNetworkBridge* self) {
  network_bridge_listen(self, FALSE);
  network_bridge_quiet(self);
}

static DaemonNetworkNetworkHostApiReadResponse* host_read(
    gpointer user_data) {
  g_autoptr(DaemonNetworkNetworkMessage) value =
      network_message_new(DAEMON_NETWORK_BRIDGE(user_data));
  return daemon_network_network_host_api_read_response_new(value);
}

static DaemonNetworkNetworkHostApiListenResponse* host_listen(
    gboolean is_listening,
    gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  network_bridge_listen(self, is_listening);
  return daemon_network_network_host_api_listen_response_new(
      self->is_listening ? self->last_sent : nullptr);
}

static DaemonNetworkNetworkHostApiSetProbeUrlResponse* host_set_probe_url(
    const gchar* url,
    gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  g_free(self->probe_url);
  self->probe_url = g_strdup(url);
  return daemon_network_network_host_api_set_probe_url_response_new();
}

static void host_revalidate(
    DaemonNetworkNetworkHostApiResponseHandle* response_handle,
    gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  g_ptr_array_add(self->revalidations, g_object_ref(response_handle));
  if (self->probe != nullptr || self->check != nullptr) {
    return;
  }
  if (self->is_listening && network_bridge_is_trusted(self) &&
      daemon_dbus_is_running(self->network_manager.proxy)) {
    network_bridge_check_start(self);
    return;
  }
  if (!g_network_monitor_get_network_available(
          g_network_monitor_get_default())) {
    network_bridge_answer_revalidations(self);
    return;
  }
  network_bridge_probe_start(self);
}

static DaemonNetworkNetworkHostApiConfirmResponse* host_confirm(
    gpointer user_data) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(user_data);
  self->is_confirmed = TRUE;
  self->backoff_attempt = 0;
  self->is_probe_due_on_focus = FALSE;
  network_bridge_probe_timers_stop(self);
  if (self->revalidations->len == 0) {
    network_bridge_probe_cancel(self);
  }
  network_bridge_report_change(self);
  return daemon_network_network_host_api_confirm_response_new();
}

static const DaemonNetworkNetworkHostApiVTable kHostApiVTable = {
    host_read,
    host_listen,
    host_set_probe_url,
    host_revalidate,
    host_confirm,
};

static void daemon_network_bridge_dispose(GObject* object) {
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(object);
  if (self->revalidations != nullptr) {
    network_bridge_reset_now(self);
    g_clear_pointer(&self->revalidations, g_ptr_array_unref);
  }
  g_clear_pointer(&self->probe_url, g_free);
  if (self->view != nullptr) {
    g_object_remove_weak_pointer(G_OBJECT(self->view),
                                 reinterpret_cast<gpointer*>(&self->view));
    self->view = nullptr;
  }
  g_clear_object(&self->flutter_api);
  G_OBJECT_CLASS(daemon_network_bridge_parent_class)->dispose(object);
}

static void daemon_network_bridge_class_init(
    DaemonNetworkBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_network_bridge_dispose;
}

static void daemon_network_bridge_init(DaemonNetworkBridge* self) {
  self->revalidations = g_ptr_array_new_with_free_func(g_object_unref);
}

static GObject* network_bridge_attach(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  DaemonNetworkBridge* self = DAEMON_NETWORK_BRIDGE(
      g_object_new(daemon_network_bridge_get_type(), nullptr));
  self->flutter_api =
      daemon_network_network_flutter_api_new(messenger, nullptr);
  self->view = fl_plugin_registrar_get_view(registrar);
  if (self->view != nullptr) {
    g_object_add_weak_pointer(G_OBJECT(self->view),
                              reinterpret_cast<gpointer*>(&self->view));
  }
  daemon_network_network_host_api_set_method_handlers(
      messenger, nullptr, &kHostApiVTable, g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void network_bridge_detach(GObject* bridge,
                                  FlBinaryMessenger* messenger) {
  network_bridge_reset_now(DAEMON_NETWORK_BRIDGE(bridge));
  if (messenger != nullptr) {
    daemon_network_network_host_api_clear_method_handlers(messenger,
                                                          nullptr);
  }
}

static void network_bridge_reset(GObject* bridge) {
  network_bridge_reset_now(DAEMON_NETWORK_BRIDGE(bridge));
}

const DaemonPart daemon_network_part = {
    network_bridge_attach,
    network_bridge_detach,
    network_bridge_reset,
};
