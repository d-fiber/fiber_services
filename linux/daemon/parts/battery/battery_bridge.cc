#include "daemon/parts/battery/battery_bridge.h"

#include <gio/gio.h>

#include <cmath>
#include <cstring>

#include "daemon/core/dbus_service.h"

static const gchar kUPowerName[] = "org.freedesktop.UPower";
static const gchar kUPowerDisplayDevicePath[] =
    "/org/freedesktop/UPower/devices/DisplayDevice";
static const gchar kUPowerDeviceInterface[] = "org.freedesktop.UPower.Device";

static const gchar kPowerProfilesName[] = "org.freedesktop.UPower.PowerProfiles";
static const gchar kPowerProfilesPath[] = "/org/freedesktop/UPower/PowerProfiles";
static const gchar kLegacyPowerProfilesName[] = "net.hadess.PowerProfiles";
static const gchar kLegacyPowerProfilesPath[] = "/net/hadess/PowerProfiles";

static const gchar kPowerSaverProfile[] = "power-saver";

static const gchar* const kBatteryProperties[] = {
    "IsPresent",
    "State",
    "Percentage",
    "ActiveProfile",
    nullptr,
};

enum UPowerState : guint32 {
  kUPowerStateUnknown = 0,
  kUPowerStateCharging = 1,
  kUPowerStateDischarging = 2,
  kUPowerStateEmpty = 3,
  kUPowerStateFullyCharged = 4,
  kUPowerStatePendingCharge = 5,
  kUPowerStatePendingDischarge = 6,
};

G_DECLARE_FINAL_TYPE(DaemonBatteryBridge,
                     daemon_battery_bridge,
                     DAEMON,
                     BATTERY_BRIDGE,
                     GObject)

struct _DaemonBatteryBridge {
  GObject parent_instance;

  DaemonBatteryBatteryFlutterApi* flutter_api;

  gboolean is_listening;

  DaemonBatteryBatteryMessage* last_sent;

  DaemonDBusWatch battery;
  DaemonDBusWatch power_profiles;
};

G_DEFINE_TYPE(DaemonBatteryBridge,
              daemon_battery_bridge,
              g_object_get_type())

DaemonBatteryBatteryStateMessage daemon_battery_state_from_upower(
    gboolean is_present,
    guint32 upower_state) {
  if (!is_present) {
    return DAEMON_BATTERY_STATE_MESSAGE_NO_BATTERY;
  }
  switch (upower_state) {
    case kUPowerStateCharging:
      return DAEMON_BATTERY_STATE_MESSAGE_CHARGING;
    case kUPowerStatePendingCharge:
      return DAEMON_BATTERY_STATE_MESSAGE_NOT_CHARGING;
    case kUPowerStateDischarging:
    case kUPowerStateEmpty:
    case kUPowerStatePendingDischarge:
      return DAEMON_BATTERY_STATE_MESSAGE_DISCHARGING;
    case kUPowerStateFullyCharged:
      return DAEMON_BATTERY_STATE_MESSAGE_FULL;
    default:
      return DAEMON_BATTERY_STATE_MESSAGE_UNKNOWN;
  }
}

int64_t daemon_battery_level_from_percentage(gdouble percentage) {
  if (std::isnan(percentage)) {
    return 0;
  }
  return static_cast<int64_t>(std::lround(CLAMP(percentage, 0.0, 100.0)));
}

static GDBusProxy* battery_proxy_new() {
  return daemon_dbus_system_proxy_new(
      kUPowerName, kUPowerDisplayDevicePath, kUPowerDeviceInterface);
}

static GDBusProxy* power_profiles_proxy_new() {
  GDBusProxy* proxy = daemon_dbus_system_proxy_new(
      kPowerProfilesName, kPowerProfilesPath, kPowerProfilesName);
  if (daemon_dbus_is_running(proxy)) {
    return proxy;
  }
  GDBusProxy* legacy = daemon_dbus_system_proxy_new(
      kLegacyPowerProfilesName, kLegacyPowerProfilesPath,
      kLegacyPowerProfilesName);
  if (daemon_dbus_is_running(legacy)) {
    g_clear_object(&proxy);
    return legacy;
  }
  g_clear_object(&legacy);
  return proxy;
}

static gboolean power_saving_read(GDBusProxy* power_profiles) {
  g_autoptr(GVariant) value = daemon_dbus_cached_property(
      power_profiles, "ActiveProfile", G_VARIANT_TYPE_STRING);
  if (value == nullptr) {
    return FALSE;
  }
  return strcmp(g_variant_get_string(value, nullptr), kPowerSaverProfile) == 0;
}

static DaemonBatteryBatteryMessage* battery_message_read(
    GDBusProxy* battery,
    GDBusProxy* power_profiles) {
  gboolean is_power_saving = power_saving_read(power_profiles);
  g_autoptr(GVariant) is_present = daemon_dbus_cached_property(
      battery, "IsPresent", G_VARIANT_TYPE_BOOLEAN);
  if (is_present == nullptr) {
    return daemon_battery_battery_message_new(
        nullptr, DAEMON_BATTERY_STATE_MESSAGE_UNKNOWN, is_power_saving);
  }
  if (!g_variant_get_boolean(is_present)) {
    return daemon_battery_battery_message_new(
        nullptr, DAEMON_BATTERY_STATE_MESSAGE_NO_BATTERY,
        is_power_saving);
  }
  g_autoptr(GVariant) state = daemon_dbus_cached_property(
      battery, "State", G_VARIANT_TYPE_UINT32);
  DaemonBatteryBatteryStateMessage battery_state =
      daemon_battery_state_from_upower(
          TRUE, state != nullptr ? g_variant_get_uint32(state)
                                 : kUPowerStateUnknown);
  g_autoptr(GVariant) percentage = daemon_dbus_cached_property(
      battery, "Percentage", G_VARIANT_TYPE_DOUBLE);
  if (percentage == nullptr) {
    return daemon_battery_battery_message_new(nullptr, battery_state,
                                                    is_power_saving);
  }
  int64_t level = daemon_battery_level_from_percentage(
      g_variant_get_double(percentage));
  return daemon_battery_battery_message_new(&level, battery_state,
                                                  is_power_saving);
}

static DaemonBatteryBatteryMessage* battery_bridge_read_now(
    DaemonBatteryBridge* self) {
  if (self->is_listening) {
    return battery_message_read(self->battery.proxy,
                                self->power_profiles.proxy);
  }
  g_autoptr(GDBusProxy) battery = battery_proxy_new();
  g_autoptr(GDBusProxy) power_profiles = power_profiles_proxy_new();
  return battery_message_read(battery, power_profiles);
}

static void changed_sent_cb(GObject* object,
                            GAsyncResult* result,
                            gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(DaemonBatteryBatteryFlutterApiChangedResponse) response =
      daemon_battery_battery_flutter_api_changed_finish(
          DAEMON_BATTERY_BATTERY_FLUTTER_API(object), result, &error);
  if (response == nullptr) {
    g_warning("daemon: failed to send a battery change: %s",
              error != nullptr ? error->message : "no response");
    return;
  }
  if (daemon_battery_battery_flutter_api_changed_response_is_error(
          response)) {
    g_warning(
        "daemon: Dart refused a battery change: %s",
        daemon_battery_battery_flutter_api_changed_response_get_error_message(
            response));
  }
}

static void battery_bridge_report_change(DaemonBatteryBridge* self) {
  if (!self->is_listening) {
    return;
  }
  g_autoptr(DaemonBatteryBatteryMessage) current =
      battery_message_read(self->battery.proxy, self->power_profiles.proxy);
  if (daemon_battery_battery_message_equals(current, self->last_sent)) {
    return;
  }
  g_clear_object(&self->last_sent);
  self->last_sent =
      DAEMON_BATTERY_BATTERY_MESSAGE(g_object_ref(current));
  daemon_battery_battery_flutter_api_changed(
      self->flutter_api, current, nullptr, changed_sent_cb, nullptr);
}

static void property_notify_cb(GObject* object,
                               GParamSpec* pspec,
                               gpointer user_data) {
  battery_bridge_report_change(DAEMON_BATTERY_BRIDGE(user_data));
}

static void properties_changed_cb(GDBusProxy* proxy,
                                  GVariant* changed_properties,
                                  GStrv invalidated_properties,
                                  gpointer user_data) {
  if (!daemon_dbus_changes_any(changed_properties, invalidated_properties,
                               kBatteryProperties)) {
    return;
  }
  battery_bridge_report_change(DAEMON_BATTERY_BRIDGE(user_data));
}

static void battery_bridge_start(DaemonBatteryBridge* self) {
  daemon_dbus_watch_start(
      &self->battery, battery_proxy_new(), G_CALLBACK(properties_changed_cb),
      G_CALLBACK(property_notify_cb), self);
  daemon_dbus_watch_start(
      &self->power_profiles, power_profiles_proxy_new(),
      G_CALLBACK(properties_changed_cb), G_CALLBACK(property_notify_cb), self);
  self->is_listening = TRUE;
  self->last_sent =
      battery_message_read(self->battery.proxy, self->power_profiles.proxy);
}

static void battery_bridge_stop(DaemonBatteryBridge* self) {
  self->is_listening = FALSE;
  g_clear_object(&self->last_sent);
  daemon_dbus_watch_stop(&self->battery);
  daemon_dbus_watch_stop(&self->power_profiles);
}

static void battery_bridge_listen(DaemonBatteryBridge* self,
                                  gboolean is_listening) {
  if (is_listening == self->is_listening) {
    return;
  }
  if (is_listening) {
    battery_bridge_start(self);
  } else {
    battery_bridge_stop(self);
  }
}

static DaemonBatteryBatteryHostApiReadResponse* host_read(
    gpointer user_data) {
  g_autoptr(DaemonBatteryBatteryMessage) value =
      battery_bridge_read_now(DAEMON_BATTERY_BRIDGE(user_data));
  return daemon_battery_battery_host_api_read_response_new(value);
}

static DaemonBatteryBatteryHostApiListenResponse* host_listen(
    gboolean is_listening,
    gpointer user_data) {
  DaemonBatteryBridge* self = DAEMON_BATTERY_BRIDGE(user_data);
  battery_bridge_listen(self, is_listening);
  return daemon_battery_battery_host_api_listen_response_new(
      self->is_listening ? self->last_sent : nullptr);
}

static const DaemonBatteryBatteryHostApiVTable kHostApiVTable = {
    host_read,
    host_listen,
};

static void daemon_battery_bridge_dispose(GObject* object) {
  DaemonBatteryBridge* self = DAEMON_BATTERY_BRIDGE(object);
  battery_bridge_listen(self, FALSE);
  g_clear_object(&self->flutter_api);
  G_OBJECT_CLASS(daemon_battery_bridge_parent_class)->dispose(object);
}

static void daemon_battery_bridge_class_init(
    DaemonBatteryBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_battery_bridge_dispose;
}

static void daemon_battery_bridge_init(DaemonBatteryBridge* self) {}

static GObject* battery_bridge_attach(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  DaemonBatteryBridge* self = DAEMON_BATTERY_BRIDGE(
      g_object_new(daemon_battery_bridge_get_type(), nullptr));
  self->flutter_api =
      daemon_battery_battery_flutter_api_new(messenger, nullptr);
  daemon_battery_battery_host_api_set_method_handlers(
      messenger, nullptr, &kHostApiVTable, g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void battery_bridge_detach(GObject* bridge,
                                  FlBinaryMessenger* messenger) {
  battery_bridge_listen(DAEMON_BATTERY_BRIDGE(bridge), FALSE);
  if (messenger != nullptr) {
    daemon_battery_battery_host_api_clear_method_handlers(messenger,
                                                                nullptr);
  }
}

static void battery_bridge_reset(GObject* bridge) {
  battery_bridge_listen(DAEMON_BATTERY_BRIDGE(bridge), FALSE);
}

const DaemonPart daemon_battery_part = {
    battery_bridge_attach,
    battery_bridge_detach,
    battery_bridge_reset,
};
