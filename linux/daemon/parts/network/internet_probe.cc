#include "daemon/parts/network/internet_probe.h"

#include <cstring>

static const guint kProbeTimeoutSeconds = 5;
static constexpr gsize kProbeResponseLimit = 4096;

typedef struct {
  GCancellable* cancellable;
  GCancellable* operation;
  gulong cancelled_handler;
  GSocketClient* client;
  GSocketConnection* connection;
  guint timeout_source;
  gchar* request;
  gchar* expected_body;
  gchar response[kProbeResponseLimit + 1];
  gsize response_length;
  DaemonInternetProbeDone done;
  gpointer user_data;
} InternetProbe;

static void internet_probe_finish(InternetProbe* probe,
                                  DaemonProbeVerdict verdict) {
  gboolean is_reported = !g_cancellable_is_cancelled(probe->cancellable);
  DaemonInternetProbeDone done = probe->done;
  gpointer user_data = probe->user_data;
  g_clear_handle_id(&probe->timeout_source, g_source_remove);
  g_clear_object(&probe->connection);
  g_clear_object(&probe->client);
  g_cancellable_disconnect(probe->cancellable, probe->cancelled_handler);
  g_clear_object(&probe->operation);
  g_clear_object(&probe->cancellable);
  g_clear_pointer(&probe->request, g_free);
  g_clear_pointer(&probe->expected_body, g_free);
  g_free(probe);
  if (is_reported) {
    done(verdict, user_data);
  }
}

static void internet_probe_read_next(InternetProbe* probe);

static void response_read_cb(GObject* object,
                             GAsyncResult* result,
                             gpointer user_data) {
  InternetProbe* probe = static_cast<InternetProbe*>(user_data);
  g_autoptr(GError) error = nullptr;
  gssize count =
      g_input_stream_read_finish(G_INPUT_STREAM(object), result, &error);
  if (count < 0) {
    internet_probe_finish(probe, daemon_probe_verdict_from_error(error));
    return;
  }
  probe->response_length += static_cast<gsize>(count);
  if (count == 0 || probe->response_length >= kProbeResponseLimit) {
    probe->response[probe->response_length] = '\0';
    internet_probe_finish(probe, daemon_probe_verdict_from_response(
                                     probe->response, probe->expected_body));
    return;
  }
  internet_probe_read_next(probe);
}

static void internet_probe_read_next(InternetProbe* probe) {
  GInputStream* input =
      g_io_stream_get_input_stream(G_IO_STREAM(probe->connection));
  g_input_stream_read_async(input, probe->response + probe->response_length,
                            kProbeResponseLimit - probe->response_length,
                            G_PRIORITY_DEFAULT, probe->operation,
                            response_read_cb, probe);
}

static void request_written_cb(GObject* object,
                               GAsyncResult* result,
                               gpointer user_data) {
  InternetProbe* probe = static_cast<InternetProbe*>(user_data);
  g_autoptr(GError) error = nullptr;
  if (!g_output_stream_write_all_finish(G_OUTPUT_STREAM(object), result,
                                        nullptr, &error)) {
    internet_probe_finish(probe, daemon_probe_verdict_from_error(error));
    return;
  }
  internet_probe_read_next(probe);
}

static void connected_cb(GObject* object,
                         GAsyncResult* result,
                         gpointer user_data) {
  InternetProbe* probe = static_cast<InternetProbe*>(user_data);
  g_autoptr(GError) error = nullptr;
  probe->connection = g_socket_client_connect_to_host_finish(
      G_SOCKET_CLIENT(object), result, &error);
  if (probe->connection == nullptr) {
    internet_probe_finish(probe, daemon_probe_verdict_from_error(error));
    return;
  }
  GOutputStream* output =
      g_io_stream_get_output_stream(G_IO_STREAM(probe->connection));
  g_output_stream_write_all_async(output, probe->request,
                                  strlen(probe->request), G_PRIORITY_DEFAULT,
                                  probe->operation, request_written_cb, probe);
}

static gboolean probe_timeout_cb(gpointer user_data) {
  InternetProbe* probe = static_cast<InternetProbe*>(user_data);
  probe->timeout_source = 0;
  g_cancellable_cancel(probe->operation);
  return G_SOURCE_REMOVE;
}

static void probe_cancelled_cb(GCancellable* cancellable, gpointer user_data) {
  g_cancellable_cancel(G_CANCELLABLE(user_data));
}

GCancellable* daemon_internet_probe_start(const DaemonProbeTarget* target,
                                          DaemonInternetProbeDone done,
                                          gpointer user_data) {
  InternetProbe* probe = g_new0(InternetProbe, 1);
  probe->cancellable = g_cancellable_new();
  probe->operation = g_cancellable_new();
  probe->cancelled_handler =
      g_cancellable_connect(probe->cancellable, G_CALLBACK(probe_cancelled_cb),
                            probe->operation, nullptr);
  probe->client = g_socket_client_new();
  probe->request = daemon_probe_request(target);
  probe->expected_body = g_strdup(target->expected_body);
  probe->done = done;
  probe->user_data = user_data;
  g_socket_client_set_timeout(probe->client, kProbeTimeoutSeconds);
  g_socket_client_set_tls(probe->client, target->is_secure);
  probe->timeout_source =
      g_timeout_add_seconds(kProbeTimeoutSeconds, probe_timeout_cb, probe);
  g_socket_client_connect_to_host_async(
      probe->client, target->authority, target->default_port,
      probe->operation, connected_cb, probe);
  return G_CANCELLABLE(g_object_ref(probe->cancellable));
}
