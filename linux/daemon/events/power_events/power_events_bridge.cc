#include "daemon/events/power_events/power_events_bridge.h"

#include <gio/gio.h>

static const gchar kLoginName[] = "org.freedesktop.login1";
static const gchar kLoginManagerPath[] = "/org/freedesktop/login1";
static const gchar kLoginManagerInterface[] = "org.freedesktop.login1.Manager";

static const gchar kPrepareForSleepSignal[] = "PrepareForSleep";

G_DECLARE_FINAL_TYPE(DaemonPowerEventsBridge,
                     daemon_power_events_bridge,
                     DAEMON,
                     POWER_EVENTS_BRIDGE,
                     GObject)

struct _DaemonPowerEventsBridge {
  GObject parent_instance;

  DaemonPowerEventsPowerEventsFlutterApi* flutter_api;

  gboolean is_listening;

  GCancellable* bus_pending;

  GDBusConnection* bus;

  guint sleep_subscription;
};

G_DEFINE_TYPE(DaemonPowerEventsBridge,
              daemon_power_events_bridge,
              g_object_get_type())

static void woke_sent_cb(GObject* object,
                         GAsyncResult* result,
                         gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(DaemonPowerEventsPowerEventsFlutterApiWokeResponse) response =
      daemon_power_events_power_events_flutter_api_woke_finish(
          DAEMON_POWER_EVENTS_POWER_EVENTS_FLUTTER_API(object), result,
          &error);
  if (response == nullptr) {
    g_warning("daemon: failed to send a wake event: %s",
              error != nullptr ? error->message : "no response");
    return;
  }
  if (daemon_power_events_power_events_flutter_api_woke_response_is_error(
          response)) {
    g_warning(
        "daemon: Dart refused a wake event: %s",
        daemon_power_events_power_events_flutter_api_woke_response_get_error_message(
            response));
  }
}

static void prepare_for_sleep_cb(GDBusConnection* connection,
                                 const gchar* sender_name,
                                 const gchar* object_path,
                                 const gchar* interface_name,
                                 const gchar* signal_name,
                                 GVariant* parameters,
                                 gpointer user_data) {
  DaemonPowerEventsBridge* self = DAEMON_POWER_EVENTS_BRIDGE(user_data);
  if (!self->is_listening ||
      !g_variant_is_of_type(parameters, G_VARIANT_TYPE("(b)"))) {
    return;
  }
  gboolean is_starting = FALSE;
  g_variant_get(parameters, "(b)", &is_starting);
  if (!is_starting) {
    daemon_power_events_power_events_flutter_api_woke(
        self->flutter_api, nullptr, woke_sent_cb, nullptr);
  }
}

static void bus_ready_cb(GObject* object,
                         GAsyncResult* result,
                         gpointer user_data) {
  DaemonPowerEventsBridge* self = DAEMON_POWER_EVENTS_BRIDGE(user_data);
  g_autoptr(GError) error = nullptr;
  GDBusConnection* bus = g_bus_get_finish(result, &error);
  if (bus == nullptr) {
    if (!g_error_matches(error, G_IO_ERROR, G_IO_ERROR_CANCELLED)) {
      g_clear_object(&self->bus_pending);
      g_debug("daemon: cannot reach the system bus: %s", error->message);
    }
    g_object_unref(self);
    return;
  }
  if (!self->is_listening || self->bus != nullptr) {
    g_object_unref(bus);
    g_object_unref(self);
    return;
  }
  g_clear_object(&self->bus_pending);
  self->bus = bus;
  self->sleep_subscription = g_dbus_connection_signal_subscribe(
      bus, kLoginName, kLoginManagerInterface, kPrepareForSleepSignal,
      kLoginManagerPath, nullptr, G_DBUS_SIGNAL_FLAGS_NONE,
      prepare_for_sleep_cb, g_object_ref(self), g_object_unref);
  g_object_unref(self);
}

static void power_events_bridge_start(DaemonPowerEventsBridge* self) {
  self->is_listening = TRUE;
  self->bus_pending = g_cancellable_new();
  g_bus_get(G_BUS_TYPE_SYSTEM, self->bus_pending, bus_ready_cb,
            g_object_ref(self));
}

static void power_events_bridge_stop(DaemonPowerEventsBridge* self) {
  self->is_listening = FALSE;
  if (self->bus_pending != nullptr) {
    g_cancellable_cancel(self->bus_pending);
    g_clear_object(&self->bus_pending);
  }
  if (self->bus == nullptr) {
    self->sleep_subscription = 0;
    return;
  }
  if (self->sleep_subscription != 0) {
    g_dbus_connection_signal_unsubscribe(self->bus, self->sleep_subscription);
    self->sleep_subscription = 0;
  }
  g_clear_object(&self->bus);
}

static void power_events_bridge_listen(DaemonPowerEventsBridge* self,
                                       gboolean is_listening) {
  if (is_listening == self->is_listening) {
    return;
  }
  if (is_listening) {
    power_events_bridge_start(self);
  } else {
    power_events_bridge_stop(self);
  }
}

static DaemonPowerEventsPowerEventsHostApiListenResponse* host_listen(
    gboolean is_listening,
    gpointer user_data) {
  power_events_bridge_listen(DAEMON_POWER_EVENTS_BRIDGE(user_data),
                             is_listening);
  return daemon_power_events_power_events_host_api_listen_response_new();
}

static const DaemonPowerEventsPowerEventsHostApiVTable kHostApiVTable = {
    host_listen,
};

static void daemon_power_events_bridge_dispose(GObject* object) {
  DaemonPowerEventsBridge* self = DAEMON_POWER_EVENTS_BRIDGE(object);
  power_events_bridge_listen(self, FALSE);
  g_clear_object(&self->flutter_api);
  G_OBJECT_CLASS(daemon_power_events_bridge_parent_class)
      ->dispose(object);
}

static void daemon_power_events_bridge_class_init(
    DaemonPowerEventsBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_power_events_bridge_dispose;
}

static void daemon_power_events_bridge_init(
    DaemonPowerEventsBridge* self) {}

static GObject* power_events_bridge_attach(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  DaemonPowerEventsBridge* self = DAEMON_POWER_EVENTS_BRIDGE(
      g_object_new(daemon_power_events_bridge_get_type(), nullptr));
  self->flutter_api =
      daemon_power_events_power_events_flutter_api_new(messenger,
                                                             nullptr);
  daemon_power_events_power_events_host_api_set_method_handlers(
      messenger, nullptr, &kHostApiVTable, g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void power_events_bridge_detach(GObject* bridge,
                                       FlBinaryMessenger* messenger) {
  power_events_bridge_listen(DAEMON_POWER_EVENTS_BRIDGE(bridge), FALSE);
  if (messenger != nullptr) {
    daemon_power_events_power_events_host_api_clear_method_handlers(
        messenger, nullptr);
  }
}

static void power_events_bridge_reset(GObject* bridge) {
  power_events_bridge_listen(DAEMON_POWER_EVENTS_BRIDGE(bridge), FALSE);
}

const DaemonPart daemon_power_events_part = {
    power_events_bridge_attach,
    power_events_bridge_detach,
    power_events_bridge_reset,
};
