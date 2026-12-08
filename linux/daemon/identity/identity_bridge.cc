#include "daemon/identity/identity_bridge.h"

#include "daemon/identity/device_info.h"

G_DECLARE_FINAL_TYPE(DaemonIdentityBridge,
                     daemon_identity_bridge,
                     DAEMON,
                     IDENTITY_BRIDGE,
                     GObject)

struct _DaemonIdentityBridge {
  GObject parent_instance;

  DaemonIdentityIdentityMessage* identity;
};

G_DEFINE_TYPE(DaemonIdentityBridge,
              daemon_identity_bridge,
              g_object_get_type())

static DaemonIdentityIdentityMessage* identity_bridge_identity(
    DaemonIdentityBridge* self) {
  if (self->identity == nullptr) {
    g_autoptr(DaemonIdentityAppMessage) app =
        daemon_app_message_read();
    g_autoptr(DaemonIdentityHardwareMessage) hardware =
        daemon_hardware_message_read();
    self->identity = daemon_identity_identity_message_new(app, hardware);
  }
  return self->identity;
}

static DaemonIdentityIdentityHostApiReadResponse* host_read(
    gpointer user_data) {
  return daemon_identity_identity_host_api_read_response_new(
      identity_bridge_identity(DAEMON_IDENTITY_BRIDGE(user_data)));
}

static const DaemonIdentityIdentityHostApiVTable kHostApiVTable = {
    host_read,
};

static void daemon_identity_bridge_dispose(GObject* object) {
  DaemonIdentityBridge* self = DAEMON_IDENTITY_BRIDGE(object);
  g_clear_object(&self->identity);
  G_OBJECT_CLASS(daemon_identity_bridge_parent_class)->dispose(object);
}

static void daemon_identity_bridge_class_init(
    DaemonIdentityBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_identity_bridge_dispose;
}

static void daemon_identity_bridge_init(
    DaemonIdentityBridge* self) {}

static GObject* identity_bridge_attach(FlPluginRegistrar* registrar) {
  DaemonIdentityBridge* self = DAEMON_IDENTITY_BRIDGE(
      g_object_new(daemon_identity_bridge_get_type(), nullptr));
  daemon_identity_identity_host_api_set_method_handlers(
      fl_plugin_registrar_get_messenger(registrar), nullptr, &kHostApiVTable,
      g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void identity_bridge_detach(GObject* bridge,
                                   FlBinaryMessenger* messenger) {
  if (messenger != nullptr) {
    daemon_identity_identity_host_api_clear_method_handlers(messenger,
                                                                  nullptr);
  }
}

const DaemonPart daemon_identity_part = {
    identity_bridge_attach,
    identity_bridge_detach,
    nullptr,
};
