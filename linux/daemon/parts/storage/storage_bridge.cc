#include "daemon/parts/storage/storage_bridge.h"

#include "daemon/parts/storage/storage_state.h"

static const guint kStoragePollIntervalSeconds = 60;

G_DECLARE_FINAL_TYPE(DaemonStorageBridge,
                     daemon_storage_bridge,
                     DAEMON,
                     STORAGE_BRIDGE,
                     GObject)

struct _DaemonStorageBridge {
  GObject parent_instance;

  DaemonStorageStorageFlutterApi* flutter_api;

  gboolean is_listening;

  DaemonStorageStorageMessage* last_sent;

  guint poll_timer;
};

G_DEFINE_TYPE(DaemonStorageBridge,
              daemon_storage_bridge,
              g_object_get_type())

static void changed_sent_cb(GObject* object,
                            GAsyncResult* result,
                            gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(DaemonStorageStorageFlutterApiChangedResponse) response =
      daemon_storage_storage_flutter_api_changed_finish(
          DAEMON_STORAGE_STORAGE_FLUTTER_API(object), result, &error);
  if (response == nullptr) {
    g_warning("daemon: failed to send a storage change: %s",
              error != nullptr ? error->message : "no response");
    return;
  }
  if (daemon_storage_storage_flutter_api_changed_response_is_error(
          response)) {
    g_warning(
        "daemon: Dart refused a storage change: %s",
        daemon_storage_storage_flutter_api_changed_response_get_error_message(
            response));
  }
}

static void storage_bridge_report_change(DaemonStorageBridge* self) {
  if (!self->is_listening) {
    return;
  }
  g_autoptr(DaemonStorageStorageMessage) current =
      daemon_storage_message_read();
  if (current == nullptr ||
      daemon_storage_storage_message_equals(current, self->last_sent)) {
    return;
  }
  g_clear_object(&self->last_sent);
  self->last_sent =
      DAEMON_STORAGE_STORAGE_MESSAGE(g_object_ref(current));
  daemon_storage_storage_flutter_api_changed(
      self->flutter_api, current, nullptr, changed_sent_cb, nullptr);
}

static gboolean storage_poll_cb(gpointer user_data) {
  storage_bridge_report_change(DAEMON_STORAGE_BRIDGE(user_data));
  return G_SOURCE_CONTINUE;
}

static void storage_bridge_start(DaemonStorageBridge* self) {
  self->is_listening = TRUE;
  self->last_sent = daemon_storage_message_read();
  self->poll_timer = g_timeout_add_seconds(kStoragePollIntervalSeconds,
                                           storage_poll_cb, self);
}

static void storage_bridge_stop(DaemonStorageBridge* self) {
  self->is_listening = FALSE;
  g_clear_handle_id(&self->poll_timer, g_source_remove);
  g_clear_object(&self->last_sent);
}

static void storage_bridge_listen(DaemonStorageBridge* self,
                                  gboolean is_listening) {
  if (is_listening == self->is_listening) {
    return;
  }
  if (is_listening) {
    storage_bridge_start(self);
  } else {
    storage_bridge_stop(self);
  }
}

static DaemonStorageStorageHostApiReadResponse* host_read(
    gpointer user_data) {
  g_autoptr(DaemonStorageStorageMessage) value =
      daemon_storage_message_read();
  return daemon_storage_storage_host_api_read_response_new(value);
}

static DaemonStorageStorageHostApiListenResponse* host_listen(
    gboolean is_listening,
    gpointer user_data) {
  DaemonStorageBridge* self = DAEMON_STORAGE_BRIDGE(user_data);
  storage_bridge_listen(self, is_listening);
  return daemon_storage_storage_host_api_listen_response_new(
      self->is_listening ? self->last_sent : nullptr);
}

static const DaemonStorageStorageHostApiVTable kHostApiVTable = {
    host_read,
    host_listen,
};

static void daemon_storage_bridge_dispose(GObject* object) {
  DaemonStorageBridge* self = DAEMON_STORAGE_BRIDGE(object);
  storage_bridge_listen(self, FALSE);
  g_clear_object(&self->flutter_api);
  G_OBJECT_CLASS(daemon_storage_bridge_parent_class)->dispose(object);
}

static void daemon_storage_bridge_class_init(
    DaemonStorageBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_storage_bridge_dispose;
}

static void daemon_storage_bridge_init(DaemonStorageBridge* self) {}

static GObject* storage_bridge_attach(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  DaemonStorageBridge* self = DAEMON_STORAGE_BRIDGE(
      g_object_new(daemon_storage_bridge_get_type(), nullptr));
  self->flutter_api =
      daemon_storage_storage_flutter_api_new(messenger, nullptr);
  daemon_storage_storage_host_api_set_method_handlers(
      messenger, nullptr, &kHostApiVTable, g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void storage_bridge_detach(GObject* bridge,
                                  FlBinaryMessenger* messenger) {
  storage_bridge_listen(DAEMON_STORAGE_BRIDGE(bridge), FALSE);
  if (messenger != nullptr) {
    daemon_storage_storage_host_api_clear_method_handlers(messenger,
                                                                nullptr);
  }
}

static void storage_bridge_reset(GObject* bridge) {
  storage_bridge_listen(DAEMON_STORAGE_BRIDGE(bridge), FALSE);
}

const DaemonPart daemon_storage_part = {
    storage_bridge_attach,
    storage_bridge_detach,
    storage_bridge_reset,
};
