#include "daemon/parts/window/window_bridge.h"

#include <gtk/gtk.h>

G_DECLARE_FINAL_TYPE(DaemonWindowBridge,
                     daemon_window_bridge,
                     DAEMON,
                     WINDOW_BRIDGE,
                     GObject)

struct _DaemonWindowBridge {
  GObject parent_instance;

  DaemonWindowWindowFlutterApi* flutter_api;

  FlView* view;

  gboolean is_listening;

  DaemonWindowWindowMessage* last_sent;

  GtkWindow* window;

  gulong window_state_handler;
};

G_DEFINE_TYPE(DaemonWindowBridge,
              daemon_window_bridge,
              g_object_get_type())

static GtkWindow* host_window(DaemonWindowBridge* self) {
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

static DaemonWindowWindowMessage* window_message_read(GtkWindow* window) {
  if (window == nullptr) {
    return nullptr;
  }
  GdkWindow* gdk_window = gtk_widget_get_window(GTK_WIDGET(window));
  GdkWindowState state =
      gdk_window != nullptr ? gdk_window_get_state(gdk_window)
                            : static_cast<GdkWindowState>(0);
  return daemon_window_window_message_new(
      (state & GDK_WINDOW_STATE_MAXIMIZED) != 0,
      (state & GDK_WINDOW_STATE_FULLSCREEN) != 0,
      (state & GDK_WINDOW_STATE_ICONIFIED) != 0);
}

static void changed_sent_cb(GObject* object,
                            GAsyncResult* result,
                            gpointer user_data) {
  g_autoptr(GError) error = nullptr;
  g_autoptr(DaemonWindowWindowFlutterApiChangedResponse) response =
      daemon_window_window_flutter_api_changed_finish(
          DAEMON_WINDOW_WINDOW_FLUTTER_API(object), result, &error);
  if (response == nullptr) {
    g_warning("daemon: failed to send a window change: %s",
              error != nullptr ? error->message : "no response");
    return;
  }
  if (daemon_window_window_flutter_api_changed_response_is_error(
          response)) {
    g_warning(
        "daemon: Dart refused a window change: %s",
        daemon_window_window_flutter_api_changed_response_get_error_message(
            response));
  }
}

static void window_bridge_report_change(DaemonWindowBridge* self) {
  if (!self->is_listening) {
    return;
  }
  g_autoptr(DaemonWindowWindowMessage) current =
      window_message_read(self->window);
  if (current == nullptr ||
      daemon_window_window_message_equals(current, self->last_sent)) {
    return;
  }
  g_clear_object(&self->last_sent);
  self->last_sent = DAEMON_WINDOW_WINDOW_MESSAGE(g_object_ref(current));
  daemon_window_window_flutter_api_changed(
      self->flutter_api, current, nullptr, changed_sent_cb, nullptr);
}

static gboolean window_state_event_cb(GtkWidget* widget,
                                      GdkEventWindowState* event,
                                      gpointer user_data) {
  window_bridge_report_change(DAEMON_WINDOW_BRIDGE(user_data));
  return GDK_EVENT_PROPAGATE;
}

static void window_bridge_start(DaemonWindowBridge* self) {
  self->is_listening = TRUE;
  GtkWindow* window = host_window(self);
  if (window == nullptr) {
    return;
  }
  self->window = window;
  g_object_add_weak_pointer(G_OBJECT(window),
                            reinterpret_cast<gpointer*>(&self->window));
  self->window_state_handler =
      g_signal_connect(window, "window-state-event",
                       G_CALLBACK(window_state_event_cb), self);
  self->last_sent = window_message_read(window);
}

static void window_bridge_stop(DaemonWindowBridge* self) {
  self->is_listening = FALSE;
  g_clear_object(&self->last_sent);
  if (self->window == nullptr) {
    self->window_state_handler = 0;
    return;
  }
  g_clear_signal_handler(&self->window_state_handler, self->window);
  g_object_remove_weak_pointer(G_OBJECT(self->window),
                               reinterpret_cast<gpointer*>(&self->window));
  self->window = nullptr;
}

static void window_bridge_listen(DaemonWindowBridge* self,
                                 gboolean is_listening) {
  if (is_listening == self->is_listening) {
    return;
  }
  if (is_listening) {
    window_bridge_start(self);
  } else {
    window_bridge_stop(self);
  }
}

static DaemonWindowWindowHostApiReadResponse* host_read(
    gpointer user_data) {
  g_autoptr(DaemonWindowWindowMessage) value =
      window_message_read(host_window(DAEMON_WINDOW_BRIDGE(user_data)));
  return daemon_window_window_host_api_read_response_new(value);
}

static DaemonWindowWindowHostApiListenResponse* host_listen(
    gboolean is_listening,
    gpointer user_data) {
  DaemonWindowBridge* self = DAEMON_WINDOW_BRIDGE(user_data);
  window_bridge_listen(self, is_listening);
  return daemon_window_window_host_api_listen_response_new(
      self->is_listening ? self->last_sent : nullptr);
}

static const DaemonWindowWindowHostApiVTable kHostApiVTable = {
    host_read,
    host_listen,
};

static void daemon_window_bridge_dispose(GObject* object) {
  DaemonWindowBridge* self = DAEMON_WINDOW_BRIDGE(object);
  window_bridge_listen(self, FALSE);
  if (self->view != nullptr) {
    g_object_remove_weak_pointer(G_OBJECT(self->view),
                                 reinterpret_cast<gpointer*>(&self->view));
    self->view = nullptr;
  }
  g_clear_object(&self->flutter_api);
  G_OBJECT_CLASS(daemon_window_bridge_parent_class)->dispose(object);
}

static void daemon_window_bridge_class_init(
    DaemonWindowBridgeClass* klass) {
  G_OBJECT_CLASS(klass)->dispose = daemon_window_bridge_dispose;
}

static void daemon_window_bridge_init(DaemonWindowBridge* self) {}

static GObject* window_bridge_attach(FlPluginRegistrar* registrar) {
  FlBinaryMessenger* messenger = fl_plugin_registrar_get_messenger(registrar);
  DaemonWindowBridge* self = DAEMON_WINDOW_BRIDGE(
      g_object_new(daemon_window_bridge_get_type(), nullptr));
  self->flutter_api =
      daemon_window_window_flutter_api_new(messenger, nullptr);
  self->view = fl_plugin_registrar_get_view(registrar);
  if (self->view != nullptr) {
    g_object_add_weak_pointer(G_OBJECT(self->view),
                              reinterpret_cast<gpointer*>(&self->view));
  }
  daemon_window_window_host_api_set_method_handlers(
      messenger, nullptr, &kHostApiVTable, g_object_ref(self), g_object_unref);
  return G_OBJECT(self);
}

static void window_bridge_detach(GObject* bridge,
                                 FlBinaryMessenger* messenger) {
  window_bridge_listen(DAEMON_WINDOW_BRIDGE(bridge), FALSE);
  if (messenger != nullptr) {
    daemon_window_window_host_api_clear_method_handlers(messenger,
                                                              nullptr);
  }
}

static void window_bridge_reset(GObject* bridge) {
  window_bridge_listen(DAEMON_WINDOW_BRIDGE(bridge), FALSE);
}

const DaemonPart daemon_window_part = {
    window_bridge_attach,
    window_bridge_detach,
    window_bridge_reset,
};
